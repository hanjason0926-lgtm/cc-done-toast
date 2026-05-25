# cc-done-toast - Stop hook for Claude Code
# Fires a Windows toast when Claude finishes a turn, showing the session title.

$ErrorActionPreference = 'SilentlyContinue'

$scriptDir  = Split-Path -Parent $PSCommandPath
$repoRoot   = Split-Path -Parent $scriptDir
$bodyIcon   = Join-Path $repoRoot "assets\claude-icon-sq.png"
$headerIcon = Join-Path $repoRoot "assets\claude-header-icon.png"
$aumi       = "Claude.NotifyDone"
$duration   = 5000   # ms toast stays visible

# Read UTF-8 stdin (Claude Code Stop hook payload)
$stdin = $null
try {
    $reader = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), [System.Text.Encoding]::UTF8)
    $stdin  = $reader.ReadToEnd()
} catch {}

$transcript = $null
$cwd        = $null
if ($stdin) {
    try {
        $payload    = $stdin | ConvertFrom-Json
        $transcript = [string]$payload.transcript_path
        $cwd        = [string]$payload.cwd
    } catch {}
}

# Session title = last "ai-title" entry in transcript jsonl (what /resume shows)
$title = $null
if ($transcript -and (Test-Path $transcript)) {
    try {
        $lines = [IO.File]::ReadAllLines($transcript, [System.Text.Encoding]::UTF8)
        for ($i = $lines.Length - 1; $i -ge 0; $i--) {
            $line = $lines[$i]
            if ($line -like '*"type":"ai-title"*') {
                try {
                    $obj = $line | ConvertFrom-Json
                    if ($obj.aiTitle) { $title = [string]$obj.aiTitle; break }
                } catch {}
            }
        }
    } catch {}
}
if (-not $title -and $cwd) { $title = Split-Path $cwd -Leaf }
if (-not $title) { $title = "session" }

# Build toast
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType=WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType=WindowsRuntime] | Out-Null

function XmlEscape($s) {
    ($s -replace '&','&amp;') -replace '<','&lt;' -replace '>','&gt;' -replace '"','&quot;' -replace "'", '&apos;'
}
$escTitle = XmlEscape $title
$bodySrc  = "file:///" + ($bodyIcon -replace '\\','/')

$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
$xml.LoadXml(@"
<toast duration="short">
  <visual>
    <binding template="ToastGeneric">
      <image placement="appLogoOverride" src="$bodySrc"/>
      <text>Claude 回答完成</text>
      <text>$escTitle</text>
    </binding>
  </visual>
</toast>
"@)

$toast    = [Windows.UI.Notifications.ToastNotification]::new($xml)
$notifier = [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($aumi)
$notifier.Show($toast)
Start-Sleep -Milliseconds $duration
try { $notifier.Hide($toast) } catch {}
