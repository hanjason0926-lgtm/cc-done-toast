<#
.SYNOPSIS
    Installs cc-done-toast as a Stop hook for Claude Code.

.DESCRIPTION
    - Copies hook script + icons to <ClaudeHome>\hooks\cc-done-toast\
    - Registers the Claude.NotifyDone AppUserModelID in HKCU so the toast
      shows a proper app identity + header icon
    - Merges a Stop hook entry into <ClaudeHome>\settings.json

.PARAMETER ClaudeHome
    Path to your Claude Code home. Default: $HOME\.claude
    Use this if you customize CLAUDE_CONFIG_DIR (e.g. .claude-second).

.EXAMPLE
    .\install.ps1
    .\install.ps1 -ClaudeHome "$HOME\.claude-second"
#>
param(
    [string]$ClaudeHome = (Join-Path $HOME ".claude")
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSCommandPath

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "    $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "    $msg" -ForegroundColor Yellow }

if (-not (Test-Path $ClaudeHome)) {
    throw "ClaudeHome not found: $ClaudeHome. Pass -ClaudeHome <path> if Claude Code is installed elsewhere."
}

$installDir = Join-Path $ClaudeHome "hooks\cc-done-toast"
$scriptDest = Join-Path $installDir "scripts"
$assetDest  = Join-Path $installDir "assets"

# 1. Copy files
Write-Step "Copying scripts and assets to $installDir"
New-Item -ItemType Directory -Force -Path $scriptDest, $assetDest | Out-Null
Copy-Item -Force (Join-Path $repoRoot "scripts\notify-done.ps1") $scriptDest
Copy-Item -Force (Join-Path $repoRoot "assets\*.png") $assetDest

# Ensure UTF-8 BOM on notify-done.ps1 so PowerShell 5.1 reads Chinese strings correctly
$ps1 = Join-Path $scriptDest "notify-done.ps1"
$bytes = [IO.File]::ReadAllBytes($ps1)
if ($bytes.Length -lt 3 -or $bytes[0] -ne 239 -or $bytes[1] -ne 187 -or $bytes[2] -ne 191) {
    $c = [IO.File]::ReadAllText($ps1)
    $utf8Bom = New-Object System.Text.UTF8Encoding $true
    [IO.File]::WriteAllText($ps1, $c, $utf8Bom)
}
Write-Ok "files copied"

# 2. Register AppUserModelID in HKCU
Write-Step "Registering Claude.NotifyDone AppUserModelID"
$aumi    = "Claude.NotifyDone"
$aumiKey = "HKCU:\Software\Classes\AppUserModelId\$aumi"
New-Item -Path $aumiKey -Force | Out-Null
Set-ItemProperty -Path $aumiKey -Name "DisplayName"    -Value "Claude Code"
Set-ItemProperty -Path $aumiKey -Name "ShowInSettings" -Value 1 -Type DWord
Set-ItemProperty -Path $aumiKey -Name "IconUri"        -Value (Join-Path $assetDest "claude-header-icon.png")
Write-Ok "HKCU AUMI registered"

# 3. Merge Stop hook into settings.json
Write-Step "Adding Stop hook to $ClaudeHome\settings.json"
$settingsPath = Join-Path $ClaudeHome "settings.json"
$hookCmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File "' + $ps1 + '"'

if (Test-Path $settingsPath) {
    $rawBytes = [IO.File]::ReadAllBytes($settingsPath)
    $raw      = [System.Text.Encoding]::UTF8.GetString($rawBytes)
    $settings = $raw | ConvertFrom-Json
} else {
    $settings = [PSCustomObject]@{}
}

if (-not $settings.PSObject.Properties['hooks']) {
    $settings | Add-Member -NotePropertyName hooks -NotePropertyValue ([PSCustomObject]@{})
}
if (-not $settings.hooks.PSObject.Properties['Stop']) {
    $settings.hooks | Add-Member -NotePropertyName Stop -NotePropertyValue @()
}

# Drop any existing cc-done-toast entry so install is idempotent
$cleanedStop = @($settings.hooks.Stop | Where-Object {
    $entry = $_
    -not ($entry.hooks | Where-Object { $_.command -like '*cc-done-toast*' -or $_.command -like '*notify-done.ps1*' })
})

$newEntry = [PSCustomObject]@{
    hooks = @(
        [PSCustomObject]@{
            type    = "command"
            command = $hookCmd
            async   = $true
        }
    )
}

$settings.hooks.Stop = @($cleanedStop) + @($newEntry)

$json = $settings | ConvertTo-Json -Depth 20
$utf8NoBom = New-Object System.Text.UTF8Encoding $false
[IO.File]::WriteAllText($settingsPath, $json, $utf8NoBom)
Write-Ok "settings.json patched"

# 4. Done
Write-Host ""
Write-Host "Installed." -ForegroundColor Green
Write-Host "  Installed at  : $installDir"
Write-Host "  Settings file : $settingsPath"
Write-Host ""
Write-Host "Open /hooks once in Claude Code (or restart) to reload settings. The next time"
Write-Host "Claude finishes a turn you should see a Windows toast with the session title."
