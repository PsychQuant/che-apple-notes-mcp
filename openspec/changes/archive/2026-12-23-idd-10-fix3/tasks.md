## 1. 修正

- [x] 1.1 Undo SHALL restore what the write changed：被拒絕的 `redo` 清空 redo 歷史；`update_note` 只改有給值的部分，兩者都沒給就拒絕。驗證：`NoteUndoSafetyTests` 的 refused redo、`NoteUndoTests` 的 body is null 與 nothing to change。
- [x] 1.2 Note tools SHALL accept the ids that the read tools return：去重與資料夾檢查不分大小寫，含可列印 ASCII 以外字元的 id 拒絕。驗證：`NoteUndoTests` 的 letter case、rejected ids、characters that no id has。
- [x] 1.3 AppleScript SHALL read a text as it was given to the script：跳脫改成線性時間，補上 U+FEFF 的例外。驗證：`NoteUndoTextTests` 的 characters that end or change a literal，以及 400 萬個引號的時間測試。

## 2. 文件

- [x] 2.1 README、CHANGELOG 與 `undo` 的描述。驗證：內容與程式一致。
- [x] 2.2 用這個分支的 binary 對自建的測試備忘錄實測。驗證：結果寫進 issue 的 Implementation Complete。
