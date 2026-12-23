## 1. 修正

- [x] 1.1 Redo of a delete SHALL NOT remove a note permanently：note was deleted again、Notes does not tell the folder 兩個 Example 先寫成測試並看到失敗，再讓 `redo` 一次刪除之前先看備忘錄在哪裡。驗證：`NoteUndoSafetyTests` 裡帶這兩個 Example 標記的測試。
- [x] 1.2 [after: 1.1] 不該變的行為有測試：note is back in its folder 時 `redo` 照常刪除並可再 `undo`；note was created and deleted 時兩次 `redo` 都被拒絕。驗證：`NoteUndoSafetyTests` 裡帶這兩個 Example 標記的測試，以及 `make test-unit` 全部通過。

## 2. 文件與實測

- [x] 2.1 [after: 1.2] README 的 `redo` 說明與 CHANGELOG 寫明：備忘錄已經在「最近刪除」、或 Notes 沒說資料夾時，`redo` 不刪。驗證：內容與規格的 requirement 一致。
- [x] 2.2 [after: 1.2] 用這個分支的 binary 對自建的測試備忘錄實測刪除、還原、再刪除、`redo`，看到備忘錄仍在「最近刪除」，之後清掉測試備忘錄。驗證：結果寫進 issue 的 Implementation Complete。
