<#
.SYNOPSIS
    Removes cc-done-toast from Claude Code.

.DESCRIPTION
    - Removes the Stop hook entry from settings.json
    - Deletes the installed scripts/assets directory
    - Deletes the HKCU AppUserModelID registry key

.PARAMETER ClaudeHome
    Path to your Claude Code home. Default: $HOME\.claude
#>
param(
    [string]$ClaudeHome = (Join-Path $HOME ".claude")
)

$ErrorActionPreference = 'Stop'

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "    $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "    $msg" -ForegroundColor Yellow }

# 1. Strip Stop hook from settings.json
$settingsPath = Join-Path $ClaudeHome "settings.json"
if (Test-Path $settingsPath) {
    Write-Step "Removing Stop hook from $settingsPath"
    $rawBytes = [IO.File]::ReadAllBytes($settingsPath)
    $raw      = [System.Text.Encoding]::UTF8.GetString($rawBytes)
    $settings = $raw | ConvertFrom-Json
    if ($settings.PSObject.Properties['hooks'] -and $settings.hooks.PSObject.Properties['Stop']) {
        $remaining = @($settings.hooks.Stop | Where-Object {
            $entry = $_
            -not ($entry.hooks | Where-Object { $_.command -like '*cc-done-toast*' -or $_.command -like '*notify-done.ps1*' })
        })
        if ($remaining.Count -eq 0) {
            $settings.hooks.PSObject.Properties.Remove('Stop')
        } else {
            $settings.hooks.Stop = $remaining
        }
        $hookProps = @($settings.hooks.PSObject.Properties)
        if ($hookProps.Count -eq 0) {
            $settings.PSObject.Properties.Remove('hooks')
        }
        $json = $settings | ConvertTo-Json -Depth 20
        $utf8NoBom = New-Object System.Text.UTF8Encoding $false
        [IO.File]::WriteAllText($settingsPath, $json, $utf8NoBom)
        Write-Ok "Stop hook removed"
    } else {
        Write-Warn "No Stop hook entry found"
    }
} else {
    Write-Warn "settings.json not found at $settingsPath"
}

# 2. Delete installed files
$installDir = Join-Path $ClaudeHome "hooks\cc-done-toast"
if (Test-Path $installDir) {
    Write-Step "Deleting $installDir"
    Remove-Item -Recurse -Force $installDir
    Write-Ok "files removed"
} else {
    Write-Warn "Install dir not found: $installDir"
}

# 3. Remove HKCU AUMI
$aumiKey = "HKCU:\Software\Classes\AppUserModelId\Claude.NotifyDone"
if (Test-Path $aumiKey) {
    Write-Step "Removing $aumiKey"
    Remove-Item -Path $aumiKey -Recurse -Force
    Write-Ok "AUMI removed"
} else {
    Write-Warn "AUMI key not present"
}

Write-Host ""
Write-Host "Uninstalled." -ForegroundColor Green
