## 1. 修正

- [x] 1.1 Undo SHALL restore what the write changed：標題逐碼位比較；`--cli` 的 null 退回原樣。驗證：`NoteUndoTextTests` 的 titles that AppleScript takes for equal。
- [x] 1.2 get_note SHALL say what it cannot give without the store：讀 container 失敗時當作不知道資料夾。驗證：`NotesControllerTests` 的 folder cannot be read。
- [x] 1.3 Note tools SHALL accept the ids that the read tools return：scheme 不分大小寫，句子縮到程式做到的範圍。驗證：`NoteUndoTests` 的 accepted forms。

## 2. 文件

- [x] 2.1 CHANGELOG。驗證：內容與程式一致。
- [x] 2.2 用這個分支的 binary 對自建的測試備忘錄實測。驗證：結果寫進 issue 的 Implementation Complete。
