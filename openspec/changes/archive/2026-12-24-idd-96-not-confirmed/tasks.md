## 1. 文字與測試

- [x] 1.1 Undo SHALL restore what the write changed：`redo` 遇到 Notes 沒有收到的錯誤時不留步驟。驗證：`UnknownOutcomeTests`。
- [x] 1.2 A failed undo SHALL NOT be reported or recorded as done：重做備忘錄的 script 不能編譯時可以再呼叫一次。驗證：`PartialWriteTests`。
- [x] 1.3 說明、README 與註解的用詞一致；鎖的測試看得到要求上鎖的動作。驗證：`ReadFailureTests`、`make test-unit`。
