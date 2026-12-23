## 1. 較早的刪除步驟

- [x] 1.1 A failed undo SHALL NOT be reported or recorded as done：older delete from another folder 這個 Example 寫成測試並看到失敗；再讓說明指出是較晚那次刪除的資料夾。驗證：`NoteUndoSafetyTests`。
- [x] 1.2 A failed undo SHALL NOT be reported or recorded as done：older delete and a new id for another note 這個 Example 寫成測試；拿掉 `replacingNote` 保留的內容時測試會失敗。驗證：`NoteUndoSafetyTests`。

## 2. 文件

- [x] 2.1 [after: 1.1, 1.2] CHANGELOG 寫明，並拿掉對應的已知問題。驗證：對照規格的 requirement。
