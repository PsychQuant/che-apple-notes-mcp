## 1. Script 與檔案

- [x] 1.1 A build SHALL give one program for both architectures：clean clone、兩個架構、去除除錯符號與工具鏈路徑、檢查版本一致。驗證：`ReleaseScriptTests` 與實際執行 `build`。
- [x] 1.2 The program SHALL be signed with what macOS needs to ask for Notes：entitlements 檔與簽章後的檢查。驗證：`ReleaseScriptTests` 與實際執行 `sign`。
- [x] 1.3 Only a notarized program SHALL be packed：公證與打包的檢查。驗證：以已發布的 0.5.0 執行 `pack`，並以沒有公證的檔案確認會被拒絕；送出到 Apple 的指令以替身執行，沒有真的送出。
- [x] 1.4 A step SHALL stop when something is missing：環境變數、身分、程式檔。驗證：`ReleaseScriptTests`。

## 2. 文件

- [x] 2.1 README 的 Signing and Notarization、CHANGELOG、`make release-signed`。驗證：`make release-signed` 在沒有變數時立刻失敗。
