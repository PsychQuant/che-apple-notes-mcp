## 1. redo 記下寫入前一刻的狀態

- [x] 1.1 Undo SHALL restore what the write changed：note was changed before the redo、note is gone after the redo of a delete、two changes are done again 三個 Example 寫成測試，看到前兩個失敗；再讓 `redo` 用寫入前一刻的狀態做新的操作。驗證：`RedoTests`。
- [x] 1.2 [after: 1.1] Tools SHALL say when undo cannot restore：capture fails before a redo、note was locked before a redo 兩個 Example 寫成測試並看到失敗；再讓 `redo` 的回答與第一次寫入一樣。驗證：`RedoTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] README、CHANGELOG 與 `redo` 的說明寫明之後的 `undo` 恢復什麼。驗證：對照規格的 requirement。
