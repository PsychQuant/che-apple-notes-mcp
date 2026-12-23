## 1. 復原時中途出錯

- [x] 1.1 A failed undo SHALL NOT be reported or recorded as done：new note stops the undo 這個 Example 用真的 script 寫成測試並看到失敗；再讓 `undo` 重新建立備忘錄時照 #16 的規則，除了建立之前的 -1728，任何錯誤都回答 `undone: false`、附上標題與內文並拿掉那一步。驗證：`PartialWriteTests`。
- [x] 1.2 [after: 1.1] A failed undo SHALL NOT be reported or recorded as done：moved note is not found under its old id 這個 Example 寫成測試並看到失敗；再讓依資料夾 id 搬移的 script 搬完之後不再讀備忘錄。驗證：`PartialWriteTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] README 與 CHANGELOG 寫明重新建立時出錯的結果。驗證：對照規格的 requirement。
