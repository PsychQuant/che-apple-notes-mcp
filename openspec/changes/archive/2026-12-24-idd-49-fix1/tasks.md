## 1. 用不到的輸入

- [x] 1.1 Input that the tool cannot use SHALL be refused：title without quotation marks、options next to JSON input、option that is given twice、other field next to the tool、field that an entry of notes does not have、unknown name with null 六個 Example 寫成測試；再拒絕這些輸入。驗證：`CLIRunnerTests`。
- [x] 1.2 A value that is not in the list of its argument SHALL be refused：other text for each of them、values of the list and null 兩個 Example 寫成測試；再於呼叫進到 handler 之前對照 schema 的清單。驗證：`CLIRunnerTests`。

## 2. 文件

- [x] 2.1 [after: 1.1, 1.2] README 與 CHANGELOG 寫明。驗證：對照規格的 requirement。
