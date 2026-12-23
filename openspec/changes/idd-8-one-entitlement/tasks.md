## 1. Script 與測試

- [x] 1.1 The program SHALL be signed with what macOS needs to ask for Notes：比對整份 entitlements。驗證：`ReleaseScriptTests`。
- [x] 1.2 Only a notarized program SHALL be packed：檢查 manifest 的工具固定版本。驗證：以已發布的 0.5.0 執行 `pack`。
- [x] 1.3 A step SHALL stop when something is missing：`make release-signed` 不先建置。驗證：`ReleaseScriptTests`。
