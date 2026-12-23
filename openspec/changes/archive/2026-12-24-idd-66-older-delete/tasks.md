## 1. 更早的刪除不再重建

- [x] 1.1 A failed undo SHALL NOT be reported or recorded as done：older delete after a new note that may be there 這個 Example 寫成測試並看到失敗；再讓更早的刪除步驟只交出內容。驗證：`NoteUndoSafetyTests`。
- [x] 1.2 [after: 1.1] A failed undo SHALL NOT be reported or recorded as done：older delete after a new note that was not made、older delete in another letter case 兩個 Example 寫成測試。驗證：`NoteUndoSafetyTests`、`UndoStackTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] README 與 CHANGELOG 寫明。驗證：對照規格的 requirement。
