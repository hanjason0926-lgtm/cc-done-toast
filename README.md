# cc-done-toast

**English** | [繁體中文](README.zh-TW.md)

A Windows toast notification when Claude Code finishes a turn — showing the
session's auto-generated title (the one you see in `/resume`) so you know
*which* Claude is done, not just *that* one is done.

![screenshot](screenshot.png)

## Features

- Fires on Claude Code's `Stop` hook — one toast per turn, no spam
- Shows the **session title** (Claude's own `ai-title`, not the cwd) so you
  can tell which conversation just completed
- Custom app identity (`Claude Code`) with Claude burst as the header icon
- Auto-dismisses after 5 seconds (configurable)
- Pure PowerShell + built-in Windows Runtime APIs — no module install required

## Requirements

- Windows 10 or 11
- Windows PowerShell 5.1 (the default on every modern Windows)
- [Claude Code](https://docs.claude.com/en/docs/claude-code) installed

## Install

```powershell
git clone https://github.com/<your-user>/cc-done-toast.git
cd cc-done-toast
.\install.ps1
```

If your Claude Code home is not the default `~/.claude` (for example you set
`CLAUDE_CONFIG_DIR=$HOME\.claude-second`), pass it explicitly:

```powershell
.\install.ps1 -ClaudeHome "$HOME\.claude-second"
```

After install, open `/hooks` once inside Claude Code (or restart) to reload
settings. The next time Claude finishes a turn you'll see the toast.

## Uninstall

```powershell
.\uninstall.ps1
```

Same `-ClaudeHome` parameter applies. Removes the Stop hook from
`settings.json`, deletes the installed files, and removes the registered
AppUserModelID from `HKCU`.

## Customization

All knobs live at the top of `scripts/notify-done.ps1` (after install,
the installed copy is at `<ClaudeHome>\hooks\cc-done-toast\scripts\notify-done.ps1`):

| Variable      | What it controls                                       |
| ------------- | ------------------------------------------------------ |
| `$duration`   | How long the toast is visible, in milliseconds         |
| `$bodyIcon`   | Image shown beside the text (default Claude sticker)   |
| `$headerIcon` | Icon shown in the toast header — set via AUMI registry |

Want different text? Edit the `<text>` elements inside the toast XML.

## How it works

1. Claude Code fires the `Stop` hook with a JSON payload on stdin
   (`session_id`, `transcript_path`, `cwd`, ...) at end of every turn.
2. `notify-done.ps1` reads stdin as UTF-8 and parses the JSON.
3. It opens the transcript jsonl and scans backwards for the last
   `{"type":"ai-title","aiTitle":"..."}` entry — that's the same
   short title Claude shows in `/resume`.
4. It builds a `ToastGeneric` XML notification, references the bundled
   icon files via `file:///` URIs, and shows it through
   `Windows.UI.Notifications.ToastNotificationManager` using the
   `Claude.NotifyDone` AppUserModelID we registered in HKCU.
5. After `$duration` ms the script calls `Hide()` on the notifier so the
   toast disappears instead of lingering in Action Center.

### Why register an AppUserModelID?

A Windows toast must be sent from a "registered" app for the notification
header (display name + icon) to look right. We don't ship a real app — we
just write `HKCU\Software\Classes\AppUserModelId\Claude.NotifyDone` with a
`DisplayName` and `IconUri`. That tells Windows what to render. No COM
activator, no Start Menu shortcut, no admin rights.

### Why UTF-8 BOM?

PowerShell 5.1 reads `.ps1` files using the system ANSI codepage unless
they start with a UTF-8 BOM. The install script writes the BOM after copy
so Chinese / non-ASCII strings inside `notify-done.ps1` are preserved.

## Credits

- Claude sticker artwork — [Sticker Mule "Claude Code" pack](https://www.stickermule.com/uk/claudecode/item/19156131)
- Header burst icon — rendered from [Simple Icons](https://simpleicons.org/icons/claude.svg) Claude SVG path

## License

MIT — see [LICENSE](LICENSE).
