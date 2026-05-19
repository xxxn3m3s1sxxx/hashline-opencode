# Hashline OpenCode Plugin — smart auto-detecting install (PowerShell)
#
# Detects OpenCode config, project root, and Python automatically.
# Works from anywhere: local file, remote repo, or direct call.
#
# Usage:
#   .\install.ps1                          # auto-detect everything
#   .\install.ps1 -Project C:\atlas         # specific project
#   .\install.ps1 -Project . -Offline       # no download, only local files

param(
    [string]$Project = "",
    [switch]$Offline = $false
)

$RepoBase = "https://raw.githubusercontent.com/xxxn3m3s1sxxx/hashline-opencode/main"
$ErrorActionPreference = "Stop"

function Write-Step($msg) { Write-Host "  $msg" -ForegroundColor Green }
function Write-Skip($msg) { Write-Host "  $msg" -ForegroundColor Yellow }
function Write-Err($msg) { Write-Host "  $msg" -ForegroundColor Red }

# --- Detect OpenCode config dir ---
$OpencodeDir = if (Test-Path "$env:XDG_CONFIG_HOME\opencode") {
    "$env:XDG_CONFIG_HOME\opencode"
} elseif (Test-Path "$env:HOME\.config\opencode") {
    "$env:HOME\.config\opencode"
} elseif (Test-Path "$env:USERPROFILE\.config\opencode") {
    "$env:USERPROFILE\.config\opencode"
} else {
    "$env:USERPROFILE\.config\opencode"
}

# --- Detect project root ---
if (-not $Project) {
    # Try git worktree
    $Project = & git rev-parse --show-toplevel 2>$null
    if (-not $Project) { $Project = (Get-Location).Path }
}
$Project = (Resolve-Path $Project -ErrorAction SilentlyContinue).Path
if (-not $Project) { $Project = (Get-Location).Path }

# --- Detect script source dir ---
$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { "" }

Write-Host "`n  ╔══════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "  ║  Hashline OpenCode Plugin Installer  ║" -ForegroundColor Cyan
Write-Host "  ╚══════════════════════════════════════╝`n" -ForegroundColor Cyan
Write-Host "  OpenCode: $OpencodeDir"
Write-Host "  Project:  $Project`n"

# --- Helper: download or copy file ---
function Install-File($src, $dest, $name) {
    # Local copy
    if ($ScriptDir -and (Test-Path "$ScriptDir\$src")) {
        Copy-Item -LiteralPath "$ScriptDir\$src" -Destination $dest -Force
        Write-Step "$name → $dest (local)"
        return $true
    }

    # Download
    if (-not $Offline) {
        try {
            $url = "$RepoBase/$src" -replace '\\', '/'
            Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -ErrorAction Stop
            Write-Step "$name → $dest (downloaded)"
            return $true
        } catch {
            Write-Err "Download failed: $_"
        }
    }

    Write-Err "Cannot install $name (not found locally and offline/download failed)"
    return $false
}

# --- 1. Plugin file ---
$PluginDir = "$OpencodeDir\plugins"
if (-not (Test-Path $PluginDir)) { New-Item -ItemType Directory -Path $PluginDir -Force | Out-Null }
Install-File "src\hashline.ts" "$PluginDir\hashline.ts" "Plugin"

# --- 2. Python engine ---
$EngineDest = "$Project\hashline.py"
if (Test-Path $EngineDest) {
    Write-Skip "⏭️  Engine → $EngineDest (already exists)"
} else {
    Install-File "hashline.py" $EngineDest "Engine"
}

# --- 3. Test file ---
$TestDest = "$Project\test_hashline.py"
if (-not (Test-Path $TestDest) -and -not $Offline) {
    Install-File "test_hashline.py" $TestDest "Tests" 2>$null | Out-Null
}

# --- 4. Verify ---
Write-Host ""
try {
    $v = & python $EngineDest --version 2>&1
    if ($LASTEXITCODE -eq 0) { Write-Step "$v — engine OK" }
    else { Write-Skip "⚠️  Engine verify failed" }
} catch {
    Write-Skip "⚠️  python not in PATH"
}

# --- Done ---
Write-Host "`n  🎉 Hashline plugin installed! Restart OpenCode to activate.`n" -ForegroundColor Cyan
Write-Host "  Tools added:"
Write-Host "    edit()             — auto-fallback to hashline on failure"
Write-Host "    hashline_edit()    — explicit hash-anchored edit"
Write-Host "    hashline_patch()   — raw hashline diff"
Write-Host "    hashline_stats()   — show intervention rate`n"
Write-Host "  Test: python $EngineDest --version"
Write-Host "        python $TestDest`n"
