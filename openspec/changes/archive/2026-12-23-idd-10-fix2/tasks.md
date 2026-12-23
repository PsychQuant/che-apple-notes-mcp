## 1. 修正

- [x] 1.1 Undo SHALL restore what the write changed：讀不到資料夾時保留操作、`create_notes_batch` 一次還原一則、`redo` 成功後才回到 undo 歷史。驗證：`NoteUndoSafetyTests` 的 folder is not known、notes made by create_notes_batch、redo does not answer in time。
- [x] 1.2 Tools SHALL say when undo cannot restore：拿掉附件數，改寫內文的回答都有同一句 `undo_limit`。驗證：`NoteUndoSafetyTests` 的 attachments。
- [x] 1.3 AppleScript SHALL read a text as it was given to the script：補 requirement 與直接讀字串常數的測試。驗證：`NoteUndoTextTests` 的 characters that end or change a literal、20,000 lines，以及固定種子的隨機測試。

## 2. 測試與文件

- [x] 2.1 script from another thread 與 body with a tab 的測試走真的 `NotesController`。驗證：拿掉主執行緒的切換、改回用 tab 切欄位，各跑 6 次都失敗。
- [x] 2.2 README、CHANGELOG 與工具描述。驗證：內容與程式一致。
- [x] 2.3 用這個分支的 binary 對自建的測試備忘錄實測。驗證：結果寫進 issue 的 Implementation Complete。
