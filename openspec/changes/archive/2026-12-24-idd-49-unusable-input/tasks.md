## 1. 用不到的輸入

- [x] 1.1 Input that the tool cannot use SHALL be refused：value of another type、title without quotation marks、name that the tool does not have、options next to JSON input 四個 Example 寫成測試並看到失敗；再拒絕多出來的字與工具沒有的名稱。驗證：`CLIRunnerTests`。
- [x] 1.2 An argument with another type than its schema declares SHALL be refused：object among the keywords 這個 Example 寫成測試；再拒絕 `keywords` 裡不是文字的項目。驗證：`CLIRunnerTests`。

## 2. 文件

- [x] 2.1 [after: 1.1, 1.2] README 與 CHANGELOG 寫明，並改正 #72 那一條對 `notes` 與 `ids` 的說法。驗證：對照規格的 requirement。
