## 1. Script 與測試

- [x] 1.1 All files of a release SHALL come from one commit：每一步檢查 `git status` 與建置的 commit。驗證：`ReleaseScriptTests`。
- [x] 1.2 A build SHALL give one program for both architectures：路徑檢查在工具失敗時停下；新檔案也會擋下建置。驗證：`ReleaseScriptTests` 與實際執行 `build`。
- [x] 1.3 Only a notarized program SHALL be packed：固定的時間帶時區。驗證：`ReleaseScriptTests` 與以已發布的 0.5.0 執行 `pack`。
