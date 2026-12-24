## 1. 用字與 undo 的原因

- [x] 1.1 Tools SHALL say when undo cannot restore：Notes 說備忘錄在「最近刪除」而沒給資料夾 id 時，`undo_unavailable_reason` 說刪除是永久的。驗證：`NoteUndoSafetyTests`。
- [x] 1.2 The look at the folder and the delete SHALL be one script：沒有資料夾 id 時，錯誤說的是沒有給 id；規格表格的那一列寫明是別的資料夾。驗證：`DeleteRaceTests`。
- [x] 1.3 A failed undo SHALL NOT be reported or recorded as done：例子寫明 Notes 是在刪除或搬移之後才答不出 id。驗證：`PartialWriteTests`，測試沒有改。
