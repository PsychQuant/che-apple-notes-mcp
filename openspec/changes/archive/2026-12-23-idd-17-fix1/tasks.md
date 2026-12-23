## 1. 第一輪審查的修正

- [x] 1.1 Undo SHALL restore what the write changed：state before a redo is not known 這個 Example 寫成測試並看到失敗；再讓 `redo` 只在讀得到寫入前的狀態時寫入，否則不寫並說明原因。驗證：`RedoTests`。
- [x] 1.2 [after: 1.1] Tools SHALL say when undo cannot restore：寫入照樣進行的規則只適用於第一次寫入；`redo` 的回答不再有 `undo_available`，因為做了就一定可以復原。驗證：`RedoTests`、對照規格的 requirement。

## 2. 文件

- [x] 2.1 [after: 1.2] README、CHANGELOG 與 `redo` 的說明跟著改。驗證：對照規格的 requirement。
