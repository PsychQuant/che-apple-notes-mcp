## 1. 紀錄指向新的備忘錄

- [x] 1.1 Undo SHALL restore what the write changed：delete is redone、older change is undone、created note is made again、later change is redone、step without an undo、redo fails 六個 Example 寫成測試並看到失敗；再讓 `undo` 重新建立備忘錄之後，把兩個紀錄裡的舊 id 換成新的 id。驗證：`RestoredNoteTests`。
- [x] 1.2 [after: 1.1] Undo SHALL restore what the write changed：id in another letter case 寫成測試，比對時不分大小寫，也不誤認開頭相同的 id。驗證：`UndoStackTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] README 與 CHANGELOG 寫明之後的 `undo` 與 `redo` 指向新的備忘錄。驗證：對照規格的 requirement。
