## 1. 規則

- [x] 1.1 Undo SHALL NOT pass over a write whose outcome is not known：Example 寫成測試並看到失敗；再加上封閉的清單。驗證：`UnknownOutcomeTests`、`PartialWriteTests`。
- [x] 1.2 [after: 1.1] Batch tools SHALL say what was done when they stop：表格加上兩個號碼。驗證：`BatchToolsTests`。
- [x] 1.3 [after: 1.1] A failed undo SHALL NOT be reported or recorded as done：沒有問到 Notes 的 `undo` 可以再叫一次。驗證：`PartialWriteTests`。

## 2. 文件

- [x] 2.1 [after: 1.1] README 與 CHANGELOG 寫明。驗證：對照規格的 requirement。
