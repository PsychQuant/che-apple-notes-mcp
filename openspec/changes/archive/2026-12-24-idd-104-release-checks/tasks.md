## 1. Script 與測試

- [x] 1.1 A build SHALL give one program for both architectures：`otool` 失敗時停下，移除後再檢查一次。驗證：`ReleaseScriptTests` 與實際執行 `build`。
- [x] 1.2 The program SHALL be signed with what macOS needs to ask for Notes：識別名稱、hardened runtime、憑證三個檢查各有會失敗的測試。驗證：`ReleaseScriptTests`。
- [x] 1.3 All files of a release SHALL come from one commit：不受 git 設定影響，新檔案都會擋下。驗證：`ReleaseScriptTests`。
