## 1. 第一輪審查的修正

- [x] 1.1 Undo SHALL NOT pass over a write whose outcome is not known：nothing to write to 這個 Example 用真的 script 寫成測試並看到失敗；再把第一個寫入移出 `try`。驗證：`PartialWriteTests`。
- [x] 1.2 [after: 1.1] A failed undo SHALL NOT be reported or recorded as done：undo is refused before it changes anything 這個 Example 寫成測試並看到失敗；句子限定在 `update_note` 的復原。驗證：`PartialWriteTests`。
- [x] 1.3 Batch tools SHALL say what was done when they stop、Undo SHALL restore what the write changed：-1728 的例外加上「第一個改動之前」。驗證：對照規格的 requirement。

## 2. 文件

- [x] 2.1 [after: 1.3] README 的批次那一段跟著改。驗證：對照規格的 requirement。
