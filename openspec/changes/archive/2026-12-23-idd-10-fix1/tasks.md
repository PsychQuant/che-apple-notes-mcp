## 1. 順序與 id

- [x] 1.1 Changes and undo steps SHALL run one at a time on the main thread：驗證：`NoteUndoSafetyTests` 的 two undo calls at once、write during an undo，以及 `NotesControllerTests` 的 script from another thread。
- [x] 1.2 Note tools SHALL accept the ids that the read tools return：批次去重、`get_share_metadata` 收列表的 id、拒絕帶尾端斜線或查詢字串的資料夾 id。驗證：`NoteUndoTests` 的 batch tools、rejected ids 與 `NoteUndoSafetyTests` 的 share metadata by list id。

## 2. 還原

- [x] 2.1 [after: 1.1] Undo SHALL restore what the write changed：長內文寫得回去；對新建備忘錄的 undo 不會永久刪除。驗證：`NoteUndoSafetyTests` 的 long body、created note is already in Recently Deleted、refused redo，以及固定種子的隨機測試。
- [x] 2.2 [after: 2.1] Tools SHALL say when undo cannot restore：已在「最近刪除」、附件、`--cli`。驗證：`NoteUndoSafetyTests` 的對應 Example。
- [x] 2.3 [after: 2.2] A failed undo SHALL NOT be reported or recorded as done：寫不回去的內文交還呼叫端；重建逾時不重做。驗證：`NoteUndoSafetyTests` 的對應 Example。
- [x] 2.4 get_note SHALL say what it cannot give without the store：回傳 `locked`，上鎖時不給內文。驗證：`NoteUndoSafetyTests` 的 locked note without the store。

## 3. 文件與實測

- [x] 3.1 [after: 2.4] README、CHANGELOG、工具描述、E2E 測試的等待，以及單元測試在 Makefile 的 Swift 5 旗標下能編譯。驗證：用那組旗標編譯測試。
- [x] 3.2 [after: 2.4] 用這個分支的 binary 對自建的測試備忘錄實測。驗證：結果寫進 issue 的 Implementation Complete。
