## 1. 空清單

- [x] 1.1 An empty list from Notes SHALL be an empty answer：folder without notes 這個 Example 先寫成測試並看到行程停掉，再讓 `NotesController.runReturningList` 對空清單回傳空清單。驗證：`EmptyListTests` 裡帶這個 Example 標記的測試。
- [x] 1.2 `create_notes_batch` 給空陣列時什麼都不建立，加一個測試守住。驗證：`EmptyListTests`。

## 2. 文件

- [x] 2.1 [after: 1.1] CHANGELOG 寫明空清單不再讓伺服器停掉。驗證：對照規格的 requirement。
