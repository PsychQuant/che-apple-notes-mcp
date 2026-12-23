## 1. Script 與測試

- [x] 1.1 Reading the Makefile SHALL NOT start a build：八個 target 各數一次。驗證：`ReleaseScriptTests`。
- [x] 1.2 A build SHALL give one program for both architectures：有沒 commit 的改動時拒絕。驗證：`ReleaseScriptTests`。
- [x] 1.3 Only a notarized program SHALL be packed：公證指令以錯誤結束時也說明；固定底下套件的日期。驗證：`ReleaseScriptTests` 與以已發布的 0.5.0 執行 `pack`。
