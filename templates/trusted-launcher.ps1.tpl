#requires -Version 7.4
<#
.SYNOPSIS
  Out-of-Worktree Trusted Bootstrap Launcher for Dual-AI Stage-Gate Governance (Root of Trust).
.DESCRIPTION
  Installed outside the Git working tree at %LOCALAPPDATA%\__RUNNER_DIR_NAME__\bin\invoke-gate.ps1
  (canonical source tracked at scripts/trusted-launcher.ps1).
  Enforces Root-of-Trust guarantees (G00-006 / G00-007):
  - Across ALL gates (Review, OpenPR, ReviewAndOpenPR, SyncMerge, Status), NEVER parses or executes
    any script from the candidate working tree ($RepoDir).
  - Once Gate 00 is merged into origin/__BASE_BRANCH__, verifies its own SHA256 matches
    origin/__BASE_BRANCH__:scripts/trusted-launcher.ps1, blocks any candidate branch modifying locked
    governance files, and extracts all 6 governance files directly from origin/__BASE_BRANCH__ into
    an isolated temp directory before execution.
#>
[CmdletBinding()]
param(
  [ValidateSet('Review', 'OpenPR', 'ReviewAndOpenPR', 'SyncMerge', 'Status')]
  [string]$Action = 'Review',

  [ValidatePattern('^[0-9]{2}$')]
  [string]$Gate = '00',

  [string]$RepoDir = '__DEFAULT_REPO_DIR__',

  [string]$RunnerDataDir = (Join-Path $env:LOCALAPPDATA '__RUNNER_DIR_NAME__'),

  [int]$TimeoutSeconds = 480,

  [string[]]$ExternalEvidencePaths = @(),

  [string]$PRTitle = '',

  [string]$PRExtraNotes = '',

  [string]$NextGate = '',

  [string]$NextBranchName = '',

  [ValidateSet('None', 'ValidBlock', 'ValidPass', 'InvalidJson', 'SimulateTimeout', 'WrongSha')]
  [string]$StubMode = 'None'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$BASE_BRANCH = '__BASE_BRANCH__'
$PROJECT_SLUG = '__PROJECT_SLUG__'

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[Console]::InputEncoding = $utf8NoBom
[Console]::OutputEncoding = $utf8NoBom
$OutputEncoding = $utf8NoBom

$GOVERNANCE_REL_PATHS = @(
  'AGENTS.md',
  'schemas/review-verdict.schema.json',
  'scripts/gate-rules.json',
  'scripts/review-prompt-template.md',
  'scripts/review-gate.ps1',
  'scripts/trusted-launcher.ps1'
)

function Get-StringSha256([string]$Text) {
  $bytes = $utf8NoBom.GetBytes($Text)
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    return ([System.BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '').ToUpperInvariant()
  } finally {
    $sha.Dispose()
  }
}

function Read-Utf8File([string]$Path) {
  return [System.IO.File]::ReadAllText($Path, $utf8NoBom)
}

function Write-Utf8File([string]$Path, [string]$Content) {
  $parent = Split-Path -Parent $Path
  if ($parent -and -not (Test-Path -LiteralPath $parent)) {
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
  }
  [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Invoke-GitRepo([string]$WorkDir, [string[]]$GitArgs, [switch]$AllowFail) {
  $psi = [System.Diagnostics.ProcessStartInfo]::new()
  $psi.FileName = 'git'
  $psi.WorkingDirectory = $WorkDir
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false
  $psi.CreateNoWindow = $true
  $psi.StandardOutputEncoding = $utf8NoBom
  $psi.StandardErrorEncoding = $utf8NoBom
  $psi.ArgumentList.Add('-c')
  $psi.ArgumentList.Add('core.quotepath=false')
  foreach ($a in $GitArgs) { $psi.ArgumentList.Add($a) }

  $proc = [System.Diagnostics.Process]::Start($psi)
  $outTask = $proc.StandardOutput.ReadToEndAsync()
  $errTask = $proc.StandardError.ReadToEndAsync()
  $proc.WaitForExit()
  $outStr = $outTask.GetAwaiter().GetResult()
  $errStr = $errTask.GetAwaiter().GetResult()
  if (-not $AllowFail -and $proc.ExitCode -ne 0) {
    throw "git $($GitArgs -join ' ') failed (exit $($proc.ExitCode)): $errStr"
  }
  return [PSCustomObject]@{
    ExitCode = $proc.ExitCode
    StdOut   = $outStr.TrimEnd("`r", "`n")
    StdErr   = $errStr.TrimEnd("`r", "`n")
  }
}

function Invoke-GitRawShowRepo([string]$WorkDir, [string]$Spec) {
  $psi = [System.Diagnostics.ProcessStartInfo]::new()
  $psi.FileName = 'git'
  $psi.WorkingDirectory = $WorkDir
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.UseShellExecute = $false
  $psi.CreateNoWindow = $true
  $psi.StandardOutputEncoding = $utf8NoBom
  $psi.StandardErrorEncoding = $utf8NoBom
  $psi.ArgumentList.Add('show')
  $psi.ArgumentList.Add($Spec)

  $proc = [System.Diagnostics.Process]::Start($psi)
  $outTask = $proc.StandardOutput.ReadToEndAsync()
  $errTask = $proc.StandardError.ReadToEndAsync()
  $proc.WaitForExit()
  if ($proc.ExitCode -ne 0) {
    throw "git show $Spec failed: $($errTask.GetAwaiter().GetResult())"
  }
  return $outTask.GetAwaiter().GetResult()
}

$resolvedRepo = (Resolve-Path -LiteralPath $RepoDir).Path.TrimEnd('\')
New-Item -ItemType Directory -Force -Path $RunnerDataDir | Out-Null
$resolvedRunner = (Resolve-Path -LiteralPath $RunnerDataDir).Path.TrimEnd('\')
$thisScriptPath = (Resolve-Path -LiteralPath $PSCommandPath).Path
$launcherBinRoot = (Resolve-Path -LiteralPath $PSScriptRoot).Path.TrimEnd('\')

if ($resolvedRunner.StartsWith($resolvedRepo, [System.StringComparison]::OrdinalIgnoreCase)) {
  throw "TRUSTED LAUNCHER VIOLATION: RunnerDataDir ($resolvedRunner) must reside OUTSIDE RepoDir ($resolvedRepo)."
}
if ($thisScriptPath.StartsWith($resolvedRepo, [System.StringComparison]::OrdinalIgnoreCase)) {
  [Console]::Error.WriteLine("TRUSTED LAUNCHER VIOLATION: Do NOT execute trusted-launcher.ps1 from inside RepoDir ($thisScriptPath). Execute the out-of-worktree installed copy at %LOCALAPPDATA%\__RUNNER_DIR_NAME__\bin\invoke-gate.ps1.")
  exit 2
}

$selfNormHash = Get-StringSha256 ((Read-Utf8File $thisScriptPath) -replace "`r`n", "`n")

function Build-ForwardArgs([string]$TargetGateScript) {
  $fwd = @(
    '-NoProfile',
    '-File', $TargetGateScript,
    '-Action', $Action,
    '-Gate', $Gate,
    '-RepoDir', $resolvedRepo,
    '-RunnerDataDir', $resolvedRunner,
    '-TimeoutSeconds', $TimeoutSeconds,
    '-StubMode', $StubMode
  )
  if ($ExternalEvidencePaths.Count -gt 0) {
    $fwd += '-ExternalEvidencePaths'
    $fwd += ($ExternalEvidencePaths -join ',')
  }
  if (-not [string]::IsNullOrWhiteSpace($PRTitle)) {
    $fwd += @('-PRTitle', $PRTitle)
  }
  if (-not [string]::IsNullOrWhiteSpace($PRExtraNotes)) {
    $fwd += @('-PRExtraNotes', $PRExtraNotes)
  }
  if (-not [string]::IsNullOrWhiteSpace($NextGate)) {
    $fwd += @('-NextGate', $NextGate)
  }
  if (-not [string]::IsNullOrWhiteSpace($NextBranchName)) {
    $fwd += @('-NextBranchName', $NextBranchName)
  }
  return ,$fwd
}

$pwshExe = (Get-Process -Id $PID).Path

# ============================================================================
# CASE 1: Gate 00 Bootstrap (before Gate 00 merges into origin/$BASE_BRANCH, or SyncMerge after Gate 00 merges)
# ============================================================================
if ($Gate -eq '00') {
  if ($Action -eq 'Status') {
    $outOfTreeStatusScript = Join-Path $launcherBinRoot 'scripts\review-gate.ps1'
    if (Test-Path -LiteralPath $outOfTreeStatusScript) {
      $fwdArgs = Build-ForwardArgs $outOfTreeStatusScript
      & $pwshExe @fwdArgs
      exit $LASTEXITCODE
    }
  }

  $fetch0 = Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs @('fetch', 'origin', $BASE_BRANCH) -AllowFail
  if ($fetch0.ExitCode -ne 0) {
    [Console]::Error.WriteLine("CLI_EXECUTION_ERROR: Failed to fetch origin/${BASE_BRANCH}: $($fetch0.StdErr)")
    exit 3
  }
  $remoteMain0 = (Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs @('rev-parse', "origin/$BASE_BRANCH")).StdOut
  $hasMergedGov = (Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs @('cat-file', '-e', "${remoteMain0}:scripts/trusted-launcher.ps1") -AllowFail).ExitCode -eq 0

  if ($hasMergedGov) {
    $expectedLauncherNorm = (Invoke-GitRawShowRepo -WorkDir $resolvedRepo -Spec "${remoteMain0}:scripts/trusted-launcher.ps1") -replace "`r`n", "`n"
    if ($selfNormHash -ne (Get-StringSha256 $expectedLauncherNorm)) {
      [Console]::Error.WriteLine("TRUSTED LAUNCHER INTEGRITY ERROR: Out-of-worktree launcher hash does not match origin/${BASE_BRANCH}:scripts/trusted-launcher.ps1 ($remoteMain0).")
      exit 2
    }
    $tmp0 = Join-Path ([System.IO.Path]::GetTempPath()) ("${PROJECT_SLUG}-trusted-gov0-{0}-{1}" -f $remoteMain0.Substring(0, 12), [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path (Join-Path $tmp0 'scripts'), (Join-Path $tmp0 'schemas') | Out-Null
    try {
      foreach ($gp in $GOVERNANCE_REL_PATHS) {
        $blob = (Invoke-GitRawShowRepo -WorkDir $resolvedRepo -Spec "${remoteMain0}:${gp}") -replace "`r`n", "`n"
        Write-Utf8File -Path (Join-Path $tmp0 ($gp -replace '/', '\')) -Content $blob
      }
      $fwdArgs = Build-ForwardArgs (Join-Path $tmp0 'scripts\review-gate.ps1')
      & $pwshExe @fwdArgs
      exit $LASTEXITCODE
    } finally {
      if (Test-Path -LiteralPath $tmp0) { Remove-Item -LiteralPath $tmp0 -Recurse -Force -ErrorAction SilentlyContinue }
    }
  } else {
    $outOfTreeGate0Script = Join-Path $launcherBinRoot 'scripts\review-gate.ps1'
    $outOfTreeSchema      = Join-Path $launcherBinRoot 'schemas\review-verdict.schema.json'
    $outOfTreeRules       = Join-Path $launcherBinRoot 'scripts\gate-rules.json'
    $outOfTreePrompt      = Join-Path $launcherBinRoot 'scripts\review-prompt-template.md'

    foreach ($reqBin in @($outOfTreeGate0Script, $outOfTreeSchema, $outOfTreeRules, $outOfTreePrompt)) {
      if (-not (Test-Path -LiteralPath $reqBin)) {
        [Console]::Error.WriteLine("TRUSTED LAUNCHER BOOTSTRAP ERROR: Missing out-of-worktree bootstrap governance file '$reqBin'.")
        exit 2
      }
      if ($reqBin.StartsWith($resolvedRepo, [System.StringComparison]::OrdinalIgnoreCase)) {
        [Console]::Error.WriteLine("TRUSTED LAUNCHER VIOLATION: Bootstrap file '$reqBin' must reside OUTSIDE RepoDir!")
        exit 2
      }
    }

    $fwdArgs = Build-ForwardArgs $outOfTreeGate0Script
    & $pwshExe @fwdArgs
    exit $LASTEXITCODE
  }
}

# ============================================================================
# CASE 2: Gate 01..NN — ZERO EXECUTION FROM CANDIDATE WORKTREE!
# ============================================================================
$fetchRes = Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs @('fetch', 'origin', $BASE_BRANCH) -AllowFail
if ($fetchRes.ExitCode -ne 0) {
  [Console]::Error.WriteLine("CLI_EXECUTION_ERROR: Failed to fetch origin/${BASE_BRANCH}: $($fetchRes.StdErr)")
  exit 3
}
$approvedBaseSha = (Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs @('rev-parse', "origin/$BASE_BRANCH")).StdOut
$candidateHeadSha = (Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs @('rev-parse', 'HEAD')).StdOut

foreach ($gp in $GOVERNANCE_REL_PATHS) {
  $existsInMain = Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs @('cat-file', '-e', "${approvedBaseSha}:${gp}") -AllowFail
  if ($existsInMain.ExitCode -ne 0) {
    [Console]::Error.WriteLine("PRECHECK_FAILED: Gate 00 governance file '$gp' is not yet merged in origin/$BASE_BRANCH ($approvedBaseSha). Cannot run Gate $Gate.")
    exit 2
  }
}

$approvedLauncherBlob = (Invoke-GitRawShowRepo -WorkDir $resolvedRepo -Spec "${approvedBaseSha}:scripts/trusted-launcher.ps1") -replace "`r`n", "`n"
if ($selfNormHash -ne (Get-StringSha256 $approvedLauncherBlob)) {
  [Console]::Error.WriteLine("TRUSTED LAUNCHER INTEGRITY ERROR: Out-of-worktree launcher hash ($selfNormHash) differs from approved origin/$BASE_BRANCH ($approvedBaseSha) scripts/trusted-launcher.ps1!")
  exit 2
}

$govCommittedDiff = (Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs (@('diff', '--name-only', "$approvedBaseSha..$candidateHeadSha", '--') + $GOVERNANCE_REL_PATHS)).StdOut
$govWorktreeDiff  = (Invoke-GitRepo -WorkDir $resolvedRepo -GitArgs (@('status', '--porcelain', '--') + $GOVERNANCE_REL_PATHS)).StdOut

if (-not [string]::IsNullOrWhiteSpace($govCommittedDiff) -or -not [string]::IsNullOrWhiteSpace($govWorktreeDiff)) {
  $tamperDetails = (@($govCommittedDiff, $govWorktreeDiff) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join "`n"
  $stateDir = Join-Path $resolvedRunner 'state'
  $reportsDir = Join-Path $resolvedRunner 'reports'
  New-Item -ItemType Directory -Force -Path $stateDir, $reportsDir | Out-Null
  $stateFile = Join-Path $stateDir 'pipeline-state.json'
  $st = if (Test-Path -LiteralPath $stateFile) {
    Read-Utf8File $stateFile | ConvertFrom-Json -Depth 20 -AsHashtable
  } else {
    @{ repo_dir = $resolvedRepo; current_gate = $Gate; updated_at = (Get-Date).ToString('o'); gates = @{} }
  }
  if (-not $st['gates'].ContainsKey($Gate)) {
    $st['gates'][$Gate] = @{ gate_id = $Gate; round = 0; rounds = @(); finding_history = @(); merged = $false }
  }
  $gs = $st['gates'][$Gate]
  $gs['round'] = [int]$gs['round'] + 1
  $gs['base_sha'] = $approvedBaseSha
  $gs['head_sha'] = $candidateHeadSha
  $gs['governance_rule_sha'] = $approvedBaseSha
  $gs['execution_mode'] = if ($StubMode -eq 'None') { 'REAL_CODEX_CLI' } else { 'STUB_TEST' }
  $gs['outcome_category'] = 'PRECHECK_FAILED'
  $gs['latest_verdict'] = 'BLOCK'
  $repPath = Join-Path $reportsDir ("gate-{0}-round{1}.md" -f $Gate, $gs['round'])
  Write-Utf8File -Path $repPath -Content ("# Gate {0} Round {1} — PRECHECK_FAILED (TRUSTED LAUNCHER BLOCK)`n`nCandidate branch or worktree modified locked governance files (candidate script was NEVER executed):`n{2}" -f $Gate, $gs['round'], $tamperDetails)
  $gs['latest_report_path'] = $repPath
  $st['updated_at'] = (Get-Date).ToString('o')
  Write-Utf8File -Path $stateFile -Content ($st | ConvertTo-Json -Depth 20)

  [Console]::Error.WriteLine("TRUSTED LAUNCHER BLOCKED ($Action): Candidate branch modified locked governance files (untrusted candidate script was NEVER executed):`n$tamperDetails")
  exit 2
}

$trustedTempGovDir = Join-Path ([System.IO.Path]::GetTempPath()) ("${PROJECT_SLUG}-trusted-gov-{0}-{1}" -f $approvedBaseSha.Substring(0, 12), [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path (Join-Path $trustedTempGovDir 'scripts'), (Join-Path $trustedTempGovDir 'schemas') | Out-Null
try {
  foreach ($gp in $GOVERNANCE_REL_PATHS) {
    $normBlob = (Invoke-GitRawShowRepo -WorkDir $resolvedRepo -Spec "${approvedBaseSha}:${gp}") -replace "`r`n", "`n"
    Write-Utf8File -Path (Join-Path $trustedTempGovDir ($gp -replace '/', '\')) -Content $normBlob
  }

  $fwdArgs = Build-ForwardArgs (Join-Path $trustedTempGovDir 'scripts\review-gate.ps1')
  & $pwshExe @fwdArgs
  exit $LASTEXITCODE
} finally {
  if (Test-Path -LiteralPath $trustedTempGovDir) {
    Remove-Item -LiteralPath $trustedTempGovDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}
