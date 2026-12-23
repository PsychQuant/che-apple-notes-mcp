## 1. 標題與內文的順序

- [x] 1.1 update_note SHALL leave the note with the title that was given or that it had：new title and new body、new body only 兩個 Example 先寫成測試並看到失敗，再讓 `NoteScriptBuilder.updateNote` 先寫內文、後寫標題，沒有給標題時寫回原本的。驗證：`NoteTitleTests`。
- [x] 1.2 [after: 1.1] 工具說明、README 與 CHANGELOG 寫明只給內文時標題不變。驗證：對照規格的 requirement。
- [x] 1.3 [after: 1.1] 用建好的 server 在 Notes 裡對新建的測試備忘錄試更新、`undo` 與 `redo`，用完清掉。驗證：每一步之後讀回標題與內文。
