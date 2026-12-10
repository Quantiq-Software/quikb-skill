<#
.SYNOPSIS
  Install the QuikB public frontend agent skill into a project.

.DESCRIPTION
  Installs the latest release (or a pinned ref) into the harness directories
  detected in the current project. Project scope only; never writes outside it.

.EXAMPLE
  .\install.ps1

.EXAMPLE
  .\install.ps1 -Ref v1.0.2 -Tools opencode,claude

.EXAMPLE
  .\install.ps1 -Uninstall
#>
[CmdletBinding()]
param(
    [string]$Ref = $env:REF,
    [string]$Tools = $env:TOOLS,
    [switch]$Force,
    [switch]$DryRun,
    [switch]$Uninstall,
    [switch]$Help
)

$ErrorActionPreference = 'Stop'
$Repo = 'Quantiq-Software/quikb-skill'
$SkillName = 'quikb-skill'
$ManifestDir = '.quikb-skill'
$ManifestPath = Join-Path $ManifestDir 'manifest.json'

function Write-Log { param([string]$Message) Write-Host $Message }
function Stop-WithError { param([string]$Message) Write-Error $Message -ErrorAction Continue; exit 1 }

function Get-ToolDirectory {
    param([string]$Tool)
    switch ($Tool) {
        'claude'      { return '.claude/skills' }
        'claude-code' { return '.claude/skills' }
        'codex'       { return '.agents/skills' }
        'agents'      { return '.agents/skills' }
        'opencode'    { return '.opencode/skills' }
        'cursor'      { return '.cursor/skills' }
        'dsh'         { return '.dsh/skills' }
        'deepseek'    { return '.dsh/skills' }
        'pi'          { return '.pi/skills' }
        'gemini'      { return '.gemini/skills' }
        'copilot'     { return '.github/skills' }
        'github-copilot' { return '.github/skills' }
        'antigravity' { return '.agent/skills' }
        'grok'        { return '.grok/skills' }
        'kiro'        { return '.kiro/skills' }
        'qwen'        { return '.qwen/skills' }
        default       { return $null }
    }
}

function Show-Usage {
    @'
Install the QuikB public frontend agent skill.

Usage: install.ps1 [options]

  -Ref REF         Branch, tag or commit to install (default: main)
  -Tools IDS       Comma-separated harness ids, or "all" (default: detect)
  -Force           Replace an existing installation
  -DryRun          Print what would happen and write nothing
  -Uninstall       Remove what the manifest says this script installed
  -Help            Show this help text

Harness ids:
  claude, codex, opencode, cursor, dsh, pi, gemini, copilot,
  antigravity, grok, kiro, qwen

Examples:
  .\install.ps1
  .\install.ps1 -Tools opencode,claude
  .\install.ps1 -Ref v1.0.2 -Force
  .\install.ps1 -Uninstall -DryRun
'@ | Write-Host
}

if ($Help) { Show-Usage; exit 0 }
if (-not $Ref) { $Ref = 'main' }

# Resolve the project root.
$root = $null
try { $root = (git rev-parse --show-toplevel 2>$null) } catch { }
if (-not $root) { $root = (Get-Location).Path }
Set-Location $root

$allTools = @(
    'claude', 'codex', 'opencode', 'cursor', 'dsh', 'pi',
    'gemini', 'copilot', 'antigravity', 'grok', 'kiro', 'qwen'
)

if ($Uninstall) {
    if (-not (Test-Path $ManifestPath)) { Stop-WithError "no $ManifestPath found; nothing to uninstall" }
    $manifest = Get-Content -Raw $ManifestPath | ConvertFrom-Json
    $targets = @($manifest.targets)
    if ($targets.Count -eq 0) { Stop-WithError "no targets recorded in $ManifestPath" }

    foreach ($target in $targets) {
        $normalized = $target -replace '\\', '/'
        if ($normalized -notmatch '/skills/quikb-skill$') {
            Write-Warning "refusing to remove unexpected path: $target"
            continue
        }
        if (-not (Test-Path $target)) {
            Write-Log "already absent: $target"
            continue
        }
        if ($DryRun) {
            Write-Log "would remove: $target"
        } else {
            Remove-Item -Recurse -Force $target
            Write-Log "removed: $target"
        }
    }

    if ($DryRun) {
        Write-Log "would remove: $ManifestDir"
    } else {
        Remove-Item -Recurse -Force $ManifestDir
        Write-Log "removed: $ManifestDir"
    }
    exit 0
}

$tar = Get-Command tar -ErrorAction SilentlyContinue
if (-not $tar) { Stop-WithError "tar is required (Windows 10 1803+ includes it)" }

# Pick the target harness directories.
$targets = New-Object System.Collections.Generic.List[string]
if ($Tools) {
    foreach ($id in ($Tools -split ',')) {
        $id = $id.Trim()
        if (-not $id) { continue }
        if ($id -eq 'all') {
            foreach ($tool in $allTools) { $targets.Add((Get-ToolDirectory $tool)) }
            continue
        }
        $dir = Get-ToolDirectory $id
        if (-not $dir) { Stop-WithError "unknown harness: $id (try -Help)" }
        $targets.Add($dir)
    }
} else {
    foreach ($tool in $allTools) {
        $dir = Get-ToolDirectory $tool
        $harnessRoot = $dir -replace '/skills$', ''
        if (Test-Path $harnessRoot) { $targets.Add($dir) }
    }
    if ($targets.Count -eq 0) {
        $targets.Add('.agents/skills')
        Write-Log 'No known agent directory found; installing to .agents/skills.'
    }
}
$targets = @($targets | Select-Object -Unique)

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('quikb-skill-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $archive = Join-Path $tmp 'archive.tar.gz'
    $srcRoot = Join-Path $tmp 'src'
    New-Item -ItemType Directory -Path $srcRoot | Out-Null

    $url = "https://codeload.github.com/$Repo/tar.gz/$Ref"
    Write-Log "Downloading $Repo@$Ref..."
    Invoke-WebRequest -Uri $url -OutFile $archive -UseBasicParsing

    tar -xzf $archive -C $srcRoot
    if ($LASTEXITCODE -ne 0) { Stop-WithError 'could not extract the archive' }

    $src = Get-ChildItem -Path $srcRoot -Directory | Select-Object -First 1
    if (-not $src) { Stop-WithError 'unexpected archive layout' }
    $skillSrc = Join-Path $src.FullName "skills/$SkillName"
    $skillFile = Join-Path $skillSrc 'SKILL.md'
    if (-not (Test-Path $skillFile)) { Stop-WithError "archive does not contain skills/$SkillName" }

    $versionMatch = Select-String -Path $skillFile -Pattern '^\s{2}version:\s*"(.*)"' | Select-Object -First 1
    if (-not $versionMatch) { Stop-WithError 'could not read metadata.version from SKILL.md' }
    $version = $versionMatch.Matches[0].Groups[1].Value

    Write-Log "QuikB skill version: $version"

    $installed = New-Object System.Collections.Generic.List[string]
    $skipped = New-Object System.Collections.Generic.List[string]

    foreach ($dir in $targets) {
        $target = Join-Path $dir $SkillName
        if ((Test-Path $target) -and -not $Force) {
            $skipped.Add($target)
            continue
        }
        if ($DryRun) {
            Write-Log "would install: $target"
        } else {
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
            if (Test-Path $target) { Remove-Item -Recurse -Force $target }
            Copy-Item -Path $skillSrc -Destination $target -Recurse -Force
            Write-Log "installed: $target"
        }
        $installed.Add($target)
    }

    foreach ($target in $skipped) {
        Write-Warning "already exists, skipped: $target (use -Force to replace)"
    }

    if ($DryRun) {
        Write-Log 'Dry run complete; nothing was written.'
        exit 0
    }
    if ($installed.Count -eq 0) {
        Write-Log 'Nothing installed.'
        exit 0
    }

    $manifest = [ordered]@{
        version      = $version
        ref          = $Ref
        installed_at = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
        targets      = @($installed | ForEach-Object { $_ -replace '\\', '/' })
    }

    New-Item -ItemType Directory -Force -Path $ManifestDir | Out-Null
    $manifest | ConvertTo-Json | Set-Content -Path $ManifestPath -Encoding ASCII

    Write-Log "QuikB skill v$version installed. Reload your agent and use @$SkillName."
    Write-Log "Recorded installs in $ManifestPath."
}
finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}