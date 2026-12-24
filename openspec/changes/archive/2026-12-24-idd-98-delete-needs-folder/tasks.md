## 1. 刪除與測試

- [x] 1.1 Tools SHALL say when undo cannot restore：讀不到先前狀態時，`update_note` 與 `move_note` 照做，`delete_note` 不刪除。驗證：`NoteUndoTests`、`DeleteRaceTests`。
- [x] 1.2 The look at the folder and the delete SHALL be one script：讀取失敗或 Notes 沒說資料夾時，`delete_note` 是錯誤，Notes 收不到刪除，歷史不變。驗證：`DeleteRaceTests`。
- [x] 1.3 Undo SHALL NOT pass over a write whose outcome is not known：例子裡不再有「查不出位置仍刪除」的情形。驗證：`UnknownOutcomeTests`。
