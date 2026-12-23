## 1. 結果不明的寫入

- [x] 1.1 Undo SHALL NOT pass over a write whose outcome is not known：answer comes too late、old title and body、nothing to write to 三個 Example 先寫成測試並看到失敗；再讓寫入的錯誤留下一步、說明可能已經生效並附上舊的標題與內文。驗證：`UnknownOutcomeTests`。
- [x] 1.2 [after: 1.1] Undo SHALL restore what the write changed：redo does not answer in time 這個 Example 改成 `redo` 的寫入也留下一步，測試跟著改。驗證：`NoteUndoSafetyTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] 工具說明、README 與 CHANGELOG 寫明以錯誤結束的寫入怎麼處理。驗證：對照規格的 requirement。
