## 1. 規格與測試

- [x] 1.1 Undo SHALL restore what the write changed：寫明更新給了內文時標題也會寫回，title was changed after an update of the body 這個 Example 寫成測試，並確認讓 `undo` 不寫標題時會失敗。驗證：`NoteUndoTests`。
- [x] 1.2 測試替身 `FakeNotes.updateNote` 對不存在的備忘錄一律回錯誤。驗證：`make test-unit`。
- [x] 1.3 README、CHANGELOG 與 `mcpb/manifest.json` 補上標題的說明。驗證：對照規格與程式。
