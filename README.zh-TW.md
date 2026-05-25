# cc-done-toast

[English](README.md) | **繁體中文**

Claude Code 每輪回答完成時，在 Windows 右下角跳一個 toast 通知，顯示**這個 session 的標題**（就是 `/resume` 看到的那個對話標題），讓你一眼知道「是哪一個 Claude 答完了」，而不是只有「有一個答完了」。

![screenshot](screenshot.png)

## 功能

- 掛在 Claude Code 的 `Stop` hook 上 — 一輪一次，不會洗版
- 顯示 **session 標題**（讀 Claude 自己存的 `ai-title`，不是 cwd）
- 自訂 App 身分（`Claude Code`）+ Claude 星芒當 header icon
- 5 秒後自動消失（可改）
- 純 PowerShell + 內建 Windows Runtime API，不用裝任何模組

## 需求

- Windows 10 或 11
- Windows PowerShell 5.1（任何現代 Windows 都內建）
- 已安裝 [Claude Code](https://docs.claude.com/en/docs/claude-code)

## 安裝

```powershell
git clone https://github.com/<your-user>/cc-done-toast.git
cd cc-done-toast
.\install.ps1
```

如果你的 Claude Code home 不是預設的 `~/.claude`（例如你設了 `CLAUDE_CONFIG_DIR=$HOME\.claude-second`），明確指定：

```powershell
.\install.ps1 -ClaudeHome "$HOME\.claude-second"
```

安裝完成後，在 Claude Code 裡打一次 `/hooks` 或重啟，讓設定重新載入。下次 Claude 回答完就會看到 toast。

## 解除安裝

```powershell
.\uninstall.ps1
```

同樣支援 `-ClaudeHome` 參數。會把 `settings.json` 裡的 Stop hook 條目清掉、刪安裝的檔案、移除 HKCU 註冊的 AppUserModelID。

## 自訂

主要設定都在 `scripts/notify-done.ps1` 的最上面（安裝後在 `<ClaudeHome>\hooks\cc-done-toast\scripts\notify-done.ps1`）：

| 變數          | 控制什麼                                          |
| ------------- | ------------------------------------------------- |
| `$duration`   | Toast 顯示時間（毫秒）                            |
| `$bodyIcon`   | 文字旁邊的圖（預設 Claude 貼紙）                  |
| `$headerIcon` | Toast header 左上角小圖示（透過 AUMI registry 套用） |

要改顯示文字 → 編輯 toast XML 裡的 `<text>` 內容。

## 運作原理

1. Claude Code 在每輪結束時觸發 `Stop` hook，把 JSON 從 stdin 餵進來（包含 `session_id`、`transcript_path`、`cwd` 等欄位）。
2. `notify-done.ps1` 用 UTF-8 讀 stdin、parse JSON。
3. 打開 transcript jsonl 從後面往前掃，找最後一筆 `{"type":"ai-title","aiTitle":"..."}` — 就是 `/resume` 看到的那個短標題。
4. 組一段 `ToastGeneric` 的 XML，用 `file:///` URI 指向 bundle 進來的圖示檔，透過 `Windows.UI.Notifications.ToastNotificationManager` 配合我們註冊在 HKCU 的 `Claude.NotifyDone` AppUserModelID 把 toast 跳出來。
5. `$duration` ms 後對 notifier 呼叫 `Hide()`，toast 消失（不會留在 Action Center 卡著）。

### 為什麼要註冊 AppUserModelID？

Windows toast 需要由一個「已註冊的 app」發出，header（顯示名稱 + 圖示）才會正常。我們沒有真的 app，就在 `HKCU\Software\Classes\AppUserModelId\Claude.NotifyDone` 寫個 `DisplayName` 跟 `IconUri` — Windows 看到這個 key 就知道怎麼渲染。不需要 COM activator、不需要開始功能表捷徑、不需要 admin 權限。

### 為什麼要 UTF-8 BOM？

PowerShell 5.1 預設用系統 ANSI codepage（繁中環境是 CP950 / Big5）讀 `.ps1` 檔，除非檔案開頭有 UTF-8 BOM。安裝腳本在複製完之後會補上 BOM，確保 `notify-done.ps1` 裡的中文字串不會被當亂碼。

## 來源

- Claude 貼紙圖片 — [Sticker Mule "Claude Code" 商品頁](https://www.stickermule.com/uk/claudecode/item/19156131)
- Header 星芒 icon — 用 [Simple Icons](https://simpleicons.org/icons/claude.svg) 的 Claude SVG path 在本機渲染

## 授權

MIT — 詳見 [LICENSE](LICENSE)。
