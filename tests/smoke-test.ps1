#requires -Version 7.4
<#
.SYNOPSIS
  Isolated sandbox smoke test for Dual-AI Stage-Gate Governance Starter Kit.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$pwshExe = (Get-Process -Id $PID).Path
$kitRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$initScript = Join-Path $kitRoot 'init-stage-gate.ps1'

$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("stage-gate-kit-smoke-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$repoDir = Join-Path $testRoot 'tmf-repo'
$bareDir = Join-Path $testRoot 'tmf-origin.git'
$runnerDir = Join-Path $testRoot 'tmf-quant-gate-runner'

try {
  & $pwshExe -NoProfile -File $initScript `
    -TargetRepoDir $repoDir `
    -ProjectName '微台指（TMF）程式交易研究與自動風控系統' `
    -ProjectSlug 'tmf-quant' `
    -RepoFullName 'example/tmf-quant' `
    -Preset 'quant-trading' `
    -RunnerDataDir $runnerDir `
    -CreateLocalBareOriginPath $bareDir `
    -InitGitAndCheckoutGate00 `
    -Force | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "init-stage-gate.ps1 failed ($LASTEXITCODE)" }

  & git -C $repoDir config user.name 'SmokeTest'
  & git -C $repoDir config user.email 'smoke@example.invalid'
  & git -C $repoDir add .
  & git -C $repoDir commit -m 'chore(gate-00): initialize TMF quant governance' | Out-Null

  $launcher = Join-Path $runnerDir 'bin\invoke-gate.ps1'

  # Assert 1: Direct execution from candidate working tree MUST fail with Exit 2
  & $pwshExe -NoProfile -File (Join-Path $repoDir 'scripts\review-gate.ps1') -Action Status -RunnerDataDir $runnerDir 2>$null
  if ($LASTEXITCODE -ne 2) { throw "ASSERT 1 FAILED: Expected direct worktree execution exit 2, got $LASTEXITCODE" }

  # Assert 2: Out-of-worktree Status MUST succeed with Exit 0
  & $pwshExe -NoProfile -File $launcher -Action Status -Gate 00 -RepoDir $repoDir -RunnerDataDir $runnerDir | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "ASSERT 2 FAILED: Expected Status exit 0, got $LASTEXITCODE" }

  # Assert 3: StubMode ValidBlock MUST return Exit 1 and record G00-001 OPEN
  & $pwshExe -NoProfile -File $launcher -Action Review -Gate 00 -RepoDir $repoDir -RunnerDataDir $runnerDir -StubMode ValidBlock | Out-Null
  if ($LASTEXITCODE -ne 1) { throw "ASSERT 3 FAILED: Expected ValidBlock exit 1, got $LASTEXITCODE" }

  # Assert 4: StubMode ValidPass MUST carry over G00-001 -> RESOLVED and return Exit 0
  & $pwshExe -NoProfile -File $launcher -Action Review -Gate 00 -RepoDir $repoDir -RunnerDataDir $runnerDir -StubMode ValidPass | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "ASSERT 4 FAILED: Expected ValidPass exit 0, got $LASTEXITCODE" }

  # Assert 5: OpenPR on STUB_TEST verdict MUST be blocked (non-zero exit)
  try {
    & $pwshExe -NoProfile -File $launcher -Action OpenPR -Gate 00 -RepoDir $repoDir -RunnerDataDir $runnerDir 2>$null | Out-Null
    $openPrExit = $LASTEXITCODE
  } catch {
    $openPrExit = 1
  }
  if ($openPrExit -eq 0) { throw 'ASSERT 5 FAILED: OpenPR must NEVER succeed on STUB_TEST verdict!' }

  Write-Output 'ALL 5 STAGE-GATE SECURITY SMOKE TESTS PASSED!'
  exit 0
} finally {
  if (Test-Path -LiteralPath $testRoot) {
    Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue
  }
}
