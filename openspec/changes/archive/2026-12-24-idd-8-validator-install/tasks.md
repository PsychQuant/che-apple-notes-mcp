## 1. Script 與測試

- [x] 1.1 A build SHALL give one program for both architectures：三個版本都要在錯誤裡；寫明旗標；路徑檢查。驗證：`ReleaseScriptTests` 與實際執行 `build`。
- [x] 1.2 Only a notarized program SHALL be packed：工具裝到暫存資料夾；檢查套件內容。驗證：`ReleaseScriptTests` 與以已發布的 0.5.0 執行 `pack`。
