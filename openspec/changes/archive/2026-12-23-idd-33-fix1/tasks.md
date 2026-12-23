## 1. 修正

- [x] 1.1 A read that fails SHALL be an error：locked store and the id of a note to change 這個 Example 先寫成測試並看到失敗，再讓 `NoteIDResolver.resolve` 不丟掉讀取的錯誤。驗證：`ReadFailureTests` 裡帶這個 Example 標記的測試。

## 2. 文件

- [x] 2.1 [after: 1.1] CHANGELOG 補上寫入工具的行為，以及 `get_note` 讀取失敗時不改問 Notes。驗證：對照規格的 requirement。
