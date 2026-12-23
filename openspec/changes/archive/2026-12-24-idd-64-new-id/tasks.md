## 1. id

- [x] 1.1 Undo SHALL restore what the write changed：Example 寫成測試並看到失敗；再把 id 和文字分開。驗證：`UndoStackTests`。
- [x] 1.2 Undo SHALL NOT pass over a write whose outcome is not known：空的 id 是錯誤。驗證：`PartialWriteTests`。
- [x] 1.3 [after: 1.2] A failed undo SHALL NOT be reported or recorded as done：`undo` 拿到空的 id 時其他步驟不變。驗證：`PartialWriteTests`。

## 2. 文件

- [x] 2.1 [after: 1.1] CHANGELOG 寫明。驗證：對照規格的 requirement。
