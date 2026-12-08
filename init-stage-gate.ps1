#requires -Version 7.4
<#
.SYNOPSIS
  One-Click Project Initializer for Dual-AI (Antigravity x Codex CLI) Stage-Gate Governance.
.DESCRIPTION
  Bootstraps any new or existing repository with:
  1. Domain-agnostic Stage-Gate governance files (AGENTS.md, schemas/, scripts/)
  2. Built-in domain presets: 'general' (Web/App/Backend) or 'quant-trading' (微台指/量化程式交易研究與風控)
  3. Out-of-worktree Root-of-Trust launcher deployed to %LOCALAPPDATA%\<project-slug>-gate-runner\bin\invoke-gate.ps1
  4. Auto-detected Codex CLI binary path and version lock
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [string]$TargetRepoDir,

  [Parameter(Mandatory = $true)]
  [string]$ProjectName,

  [Parameter(Mandatory = $true)]
  [ValidatePattern('^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$')]
  [string]$ProjectSlug,

  [string]$RepoFullName = '',

  [ValidateSet('general', 'quant-trading')]
  [string]$Preset = 'general',

  [string]$BaseBranch = 'main',

  [string]$RunnerDataDir = '',

  [string]$CodexExePath = '',

  [string]$CreateLocalBareOriginPath = '',

  [switch]$InitGitAndCheckoutGate00,

  [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[Console]::InputEncoding = $utf8NoBom
[Console]::OutputEncoding = $utf8NoBom
$OutputEncoding = $utf8NoBom

function Write-Utf8NoBom([string]$Path, [string]$Content) {
  $parent = Split-Path -Parent $Path
  if ($parent -and -not (Test-Path -LiteralPath $parent)) {
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
  }
  $lfContent = $Content -replace "`r`n", "`n"
  [System.IO.File]::WriteAllText($Path, $lfContent, $utf8NoBom)
}

function Read-Utf8([string]$Path) {
  return [System.IO.File]::ReadAllText($Path, $utf8NoBom)
}

$templateRoot = Join-Path $PSScriptRoot 'templates'
if (-not (Test-Path -LiteralPath $templateRoot)) {
  throw "Template directory not found: $templateRoot"
}

New-Item -ItemType Directory -Force -Path $TargetRepoDir | Out-Null
$resolvedTarget = (Resolve-Path -LiteralPath $TargetRepoDir).Path.TrimEnd('\')

$runnerDirName = "${ProjectSlug}-gate-runner"
if ([string]::IsNullOrWhiteSpace($RunnerDataDir)) {
  $RunnerDataDir = Join-Path $env:LOCALAPPDATA $runnerDirName
} else {
  $runnerDirName = Split-Path -Leaf ($RunnerDataDir.TrimEnd('\'))
}
New-Item -ItemType Directory -Force -Path $RunnerDataDir | Out-Null
$resolvedRunner = (Resolve-Path -LiteralPath $RunnerDataDir).Path.TrimEnd('\')

if ($resolvedRunner.StartsWith($resolvedTarget, [System.StringComparison]::OrdinalIgnoreCase)) {
  throw "SECURITY ERROR: RunnerDataDir ($resolvedRunner) must reside OUTSIDE TargetRepoDir ($resolvedTarget)."
}

# 1. Auto-detect Codex CLI native binary and version prefix
$candidateCodexList = @()
if (-not [string]::IsNullOrWhiteSpace($CodexExePath)) {
  $candidateCodexList += $CodexExePath
}
if ($env:APPDATA) {
  $candidateCodexList += (Join-Path $env:APPDATA 'npm\node_modules\@openai\codex\node_modules\@openai\codex-win32-x64\vendor\x86_64-pc-windows-msvc\bin\codex.exe')
}
$cmdCodex = Get-Command codex.exe -ErrorAction SilentlyContinue
if ($cmdCodex -and $cmdCodex.Source) {
  $candidateCodexList += $cmdCodex.Source
}
if ($env:LOCALAPPDATA) {
  $candidateCodexList += (Join-Path $env:LOCALAPPDATA 'OpenAI\Codex\bin\codex.exe')
}

$detectedCodex = ''
$detectedVersionPrefix = 'codex-cli 0.'
foreach ($cand in ($candidateCodexList | Select-Object -Unique)) {
  if (-not [string]::IsNullOrWhiteSpace($cand) -and (Test-Path -LiteralPath $cand)) {
    $verRaw = (& $cand --version 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -eq 0 -and $verRaw -match '^(codex-cli\s+\d+\.\d+\.)') {
      $detectedCodex = $cand
      $detectedVersionPrefix = $Matches[1]
      break
    }
  }
}

if ([string]::IsNullOrWhiteSpace($detectedCodex)) {
  $approvedPathsJson = '["codex.exe"]'
} else {
  $approvedPathsJson = ConvertTo-Json @($detectedCodex) -Compress
}

if ([string]::IsNullOrWhiteSpace($RepoFullName)) {
  $RepoFullName = "local/$ProjectSlug"
}

# 2. Load selected gate-rules preset
$presetTplPath = Join-Path $templateRoot "gate-rules.${Preset}.json.tpl"
if (-not (Test-Path -LiteralPath $presetTplPath)) {
  throw "Missing preset template: $presetTplPath"
}

$escapedRepoForPsSingleQuote = $resolvedTarget -replace "'", "''"

function Expand-Placeholders([string]$RawText, [string]$GateEnumJson, [string]$GateTableMd) {
  $out = $RawText
  $out = $out.Replace('__PROJECT_NAME__', $ProjectName)
  $out = $out.Replace('__PROJECT_SLUG__', $ProjectSlug)
  $out = $out.Replace('__REPO_FULL_NAME__', $RepoFullName)
  $out = $out.Replace('__BASE_BRANCH__', $BaseBranch)
  $out = $out.Replace('__RUNNER_DIR_NAME__', $runnerDirName)
  $out = $out.Replace('__DEFAULT_REPO_DIR__', $escapedRepoForPsSingleQuote)
  $out = $out.Replace('__CODEX_VERSION_PREFIX__', $detectedVersionPrefix)
  $out = $out.Replace('__APPROVED_CODEX_PATHS_JSON__', $approvedPathsJson)
  if (-not [string]::IsNullOrEmpty($GateEnumJson)) {
    $out = $out.Replace('__GATE_ENUM_JSON__', $GateEnumJson)
  }
  if (-not [string]::IsNullOrEmpty($GateTableMd)) {
    $out = $out.Replace('__GATE_TABLE_MARKDOWN__', $GateTableMd)
  }
  return $out
}

$gateRulesText = Expand-Placeholders -RawText (Read-Utf8 $presetTplPath) -GateEnumJson '' -GateTableMd ''
$gateRulesObj = $gateRulesText | ConvertFrom-Json -Depth 20

$gateIds = @($gateRulesObj.gates.PSObject.Properties.Name | Sort-Object)
$gateEnumJson = ConvertTo-Json $gateIds -Compress

$mdRows = @(
  '| 關卡 | 分支命名慣例 | 必要交付物 | 前置條件 |',
  '| :--- | :--- | :--- | :--- |'
)
foreach ($gid in $gateIds) {
  $g = $gateRulesObj.gates.$gid
  $delivs = (@($g.required_deliverables) | ForEach-Object { "``$_``" }) -join '、'
  $prereq = if ([string]::IsNullOrWhiteSpace($g.required_prev_gate)) {
    "初始基線 ``origin/$BaseBranch``"
  } else {
    "Gate $($g.required_prev_gate) PR 已合併入 ``origin/$BaseBranch``"
  }
  $mdRows += ("| **{0}** | ``gate-{1}-*`` | {2} | {3} |" -f $g.title, $gid, $delivs, $prereq)
}
$gateTableMd = $mdRows -join "`n"

# 3. Render all 6 locked governance files
$renderedMap = @{
  'AGENTS.md'                          = Expand-Placeholders (Read-Utf8 (Join-Path $templateRoot 'AGENTS.md.tpl')) $gateEnumJson $gateTableMd
  'schemas/review-verdict.schema.json' = Expand-Placeholders (Read-Utf8 (Join-Path $templateRoot 'review-verdict.schema.json.tpl')) $gateEnumJson $gateTableMd
  'scripts/gate-rules.json'            = $gateRulesText
  'scripts/review-prompt-template.md'  = Expand-Placeholders (Read-Utf8 (Join-Path $templateRoot 'review-prompt-template.md.tpl')) $gateEnumJson $gateTableMd
  'scripts/review-gate.ps1'            = Expand-Placeholders (Read-Utf8 (Join-Path $templateRoot 'review-gate.ps1.tpl')) $gateEnumJson $gateTableMd
  'scripts/trusted-launcher.ps1'       = Expand-Placeholders (Read-Utf8 (Join-Path $templateRoot 'trusted-launcher.ps1.tpl')) $gateEnumJson $gateTableMd
}

# Optionally initialize Git + initial baseline commit BEFORE writing Gate 00 files so origin/$BaseBranch acts as pre-Gate-00 baseline!
if ($InitGitAndCheckoutGate00) {
  $gitDir = Join-Path $resolvedTarget '.git'
  if (-not (Test-Path -LiteralPath $gitDir)) {
    & git -C $resolvedTarget init -b $BaseBranch | Out-Null
    & git -C $resolvedTarget config core.autocrlf false | Out-Null
  }
  $gitignorePath = Join-Path $resolvedTarget '.gitignore'
  if (-not (Test-Path -LiteralPath $gitignorePath)) {
    $gi = @(
      '# Secrets & Credentials (NEVER COMMIT)',
      '.env',
      '.env.*',
      '*.pfx',
      '*.pem',
      '*.key',
      '*secret*.json',
      '*credentials*.json',
      '',
      '# Runtime & Market Data Artifacts',
      'node_modules/',
      '__pycache__/',
      '.venv/',
      'venv/',
      '.pytest_cache/',
      'data/raw/',
      'data/ticks/',
      'logs/'
    ) -join "`n"
    Write-Utf8NoBom -Path $gitignorePath -Content $gi
  }
  $hasHead = (& git -C $resolvedTarget rev-parse --verify HEAD 2>$null)
  if ($LASTEXITCODE -ne 0) {
    $initReadme = "# $ProjectName`n`nInitial repository baseline prior to Gate 00 governance bootstrap.`n"
    Write-Utf8NoBom -Path (Join-Path $resolvedTarget 'README.md') -Content $initReadme
    & git -C $resolvedTarget add .gitignore README.md | Out-Null
    & git -C $resolvedTarget commit -m "chore: initial baseline before Gate 00" | Out-Null
  }

  if (-not [string]::IsNullOrWhiteSpace($CreateLocalBareOriginPath)) {
    if (-not (Test-Path -LiteralPath $CreateLocalBareOriginPath)) {
      New-Item -ItemType Directory -Force -Path $CreateLocalBareOriginPath | Out-Null
      & git init --bare $CreateLocalBareOriginPath | Out-Null
    }
    $resolvedBare = (Resolve-Path -LiteralPath $CreateLocalBareOriginPath).Path
    $existingOrigin = (& git -C $resolvedTarget remote get-url origin 2>$null)
    if ($LASTEXITCODE -eq 0) {
      & git -C $resolvedTarget remote set-url origin $resolvedBare | Out-Null
    } else {
      & git -C $resolvedTarget remote add origin $resolvedBare | Out-Null
    }
    & git -C $resolvedTarget push -u origin $BaseBranch | Out-Null
  }

  & git -C $resolvedTarget checkout -B 'gate-00-governance' | Out-Null
}

foreach ($relPath in $renderedMap.Keys) {
  $destPath = Join-Path $resolvedTarget ($relPath -replace '/', '\')
  if ((Test-Path -LiteralPath $destPath) -and -not $Force) {
    throw "File already exists: $destPath (pass -Force to overwrite)."
  }
  Write-Utf8NoBom -Path $destPath -Content $renderedMap[$relPath]
}

# Write README.md and docs/00-governance-and-drill.md if missing or -Force
$readmeDest = Join-Path $resolvedTarget 'README.md'
$statusRows = @(
  '| 關卡 | 標題 | 必要交付物 | 狀態 |',
  '| :--- | :--- | :--- | :---: |'
)
foreach ($gid in $gateIds) {
  $g = $gateRulesObj.gates.$gid
  $delivs = (@($g.required_deliverables) | ForEach-Object { "``$_``" }) -join '、'
  $stateIcon = if ($gid -eq '00') { '🔄 建置中' } else { '⏳ 待啟動' }
  $statusRows += ("| **Gate {0}** | {1} | {2} | {3} |" -f $gid, $g.title, $delivs, $stateIcon)
}

$readmeBody = @(
  "# $ProjectName（``$RepoFullName``）",
  '',
  "> **治理模式**：Antigravity（執行開發）× Codex CLI（唯讀沙盒審查）× PM（PR 簽核合併）",
  "> **預設模板（Preset）**：``$Preset`` ｜ **工作樹外信任根**：``$resolvedRunner\bin\invoke-gate.ps1``",
  '',
  '## 關卡進度總覽',
  '',
  ($statusRows -join "`n"),
  ''
) -join "`n"
Write-Utf8NoBom -Path $readmeDest -Content $readmeBody

$doc00Dest = Join-Path $resolvedTarget 'docs\00-governance-and-drill.md'
if (-not (Test-Path -LiteralPath $doc00Dest) -or $Force) {
  $doc00Body = @(
    "# Gate 00 — 雙 AI 審查治理與工作樹外信任根初始化紀錄",
    '',
    "- **專案名稱**：$ProjectName (``$RepoFullName``)",
    "- **治理模板**：``$Preset``",
    "- **基準分支**：``$BaseBranch``",
    "- **工作樹外可信啟動器**：``$resolvedRunner\bin\invoke-gate.ps1``",
    "- **鎖定 Codex CLI 路徑**：``$(if ($detectedCodex) { $detectedCodex } else { 'codex.exe (請於 scripts/gate-rules.json 確認絕對路徑)' })``",
    "- **鎖定版本前綴**：``$detectedVersionPrefix``",
    "- **初始化時間**：``$((Get-Date).ToString('o'))``",
    '',
    '## 待補演練紀錄',
    '',
    '請於提交 Gate 00 候選分支前，執行工作樹外啟動器完成 `STUB_TEST` 防弊自檢與 `REAL_CODEX_CLI` 唯讀審查，並將查驗證據更新至本文件。'
  ) -join "`n"
  Write-Utf8NoBom -Path $doc00Dest -Content $doc00Body
}

# 4. Deploy Out-of-Worktree Root of Trust to $resolvedRunner\bin\
$binRoot = Join-Path $resolvedRunner 'bin'
New-Item -ItemType Directory -Force -Path $binRoot, (Join-Path $binRoot 'scripts'), (Join-Path $binRoot 'schemas'), (Join-Path $resolvedRunner 'state'), (Join-Path $resolvedRunner 'reports') | Out-Null

Write-Utf8NoBom -Path (Join-Path $binRoot 'invoke-gate.ps1') -Content $renderedMap['scripts/trusted-launcher.ps1']
Write-Utf8NoBom -Path (Join-Path $binRoot 'scripts\review-gate.ps1') -Content $renderedMap['scripts/review-gate.ps1']
Write-Utf8NoBom -Path (Join-Path $binRoot 'scripts\gate-rules.json') -Content $renderedMap['scripts/gate-rules.json']
Write-Utf8NoBom -Path (Join-Path $binRoot 'scripts\review-prompt-template.md') -Content $renderedMap['scripts/review-prompt-template.md']
Write-Utf8NoBom -Path (Join-Path $binRoot 'schemas\review-verdict.schema.json') -Content $renderedMap['schemas/review-verdict.schema.json']

[PSCustomObject]@{
  Status              = 'INITIALIZED'
  ProjectName         = $ProjectName
  ProjectSlug         = $ProjectSlug
  Preset              = $Preset
  TargetRepoDir       = $resolvedTarget
  RunnerDataDir       = $resolvedRunner
  TrustedLauncherPath = (Join-Path $binRoot 'invoke-gate.ps1')
  DetectedCodexBinary = $(if ($detectedCodex) { $detectedCodex } else { 'NOT_FOUND_UPDATE_GATE_RULES' })
  CodexVersionPrefix  = $detectedVersionPrefix
  GatesConfigured     = ($gateIds -join ', ')
} | ConvertTo-Json -Depth 5 | Write-Output
