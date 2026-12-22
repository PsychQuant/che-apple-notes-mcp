## 1. 備忘錄 id

- [ ] 1.1 Note tools SHALL accept the ids that the read tools return：`list_notes` 的 id 帶 store UUID，解析步驟接受三種寫法、原樣交出其他 store 的 id、拒絕資料夾與帳號的 id；沒有 `Z_METADATA` 的資料庫仍可開啟。驗證：`NoteUndoTests` 的 accepted forms、batch tools、rejected ids、get_note by list id，以及更新後的 `NoteEntityTests`。

## 2. 還原

- [ ] 2.1 [after: 1.1] 寫入前擷取標題、內文、資料夾 id 與是否上鎖，內文含 tab 也讀得到；`NotesController` 前面有 protocol，handler 測試不需要 Notes.app。驗證：`NoteScriptBuilderTests` 與 `NoteUndoTests`。
- [ ] 2.2 [after: 2.1] Undo SHALL restore what the write changed：刪除搬回原資料夾、不在時重建，更新只寫回改過的部分，搬移依資料夾 id 搬回。驗證：`NoteUndoTests` 的 delete by list id and undo、note was removed from Recently Deleted、title and body、title only、move and undo。
- [ ] 2.3 [after: 2.2] Tools SHALL say when undo cannot restore：三個工具回報 `undo_available`，`undo` 回 `undone: false` 與原因。驗證：`NoteUndoTests` 的 capture fails、older operation stays reachable、locked note。
- [ ] 2.4 [after: 2.3] A failed undo SHALL NOT be reported or recorded as done：可重試的錯誤保留操作，永遠做不到的移除，成功才進 redo。驗證：`NoteUndoTests` 的 Notes does not answer in time、folder no longer exists，以及 `UndoStackTests`。

## 3. 文件與實測

- [ ] 3.1 [after: 2.4] README、CHANGELOG 與工具描述說明 undo 還原什麼、不還原什麼。驗證：內容與 `openspec` 的 requirement 對照。
- [ ] 3.2 [after: 2.4] 用這個分支的 binary 對自建的測試備忘錄做刪除、更新、搬移的 undo，結果與寫入前的 `get_note` 相同，之後清掉。驗證：實測輸出寫進 issue 的 Implementation Complete。
