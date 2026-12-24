## 1. Script 與測試

- [x] 1.1 Only a notarized program SHALL be packed：Apple 回 `Accepted` 之後，`notarize` 每 30 秒再問一次，最多 15 分鐘；逾時的錯誤說 Apple 已接受，之後可以單獨跑 `pack`；Apple 沒有接受時不等。`pack` 只問一次。驗證：`ReleaseScriptTests`，用替身時鐘，不真的等。
