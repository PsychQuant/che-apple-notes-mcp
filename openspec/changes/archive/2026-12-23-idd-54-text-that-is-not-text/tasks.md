## 1. 文字參數收到陣列或物件

- [x] 1.1 A list or an object where text belongs SHALL be refused：list or object for the text of a note、list or object in an entry of a batch 兩個 Example 寫成測試並看到失敗；再於呼叫進到 handler 之前與 `create_notes_batch` 的每一筆檢查。驗證：`NotTextTests`。
- [x] 1.2 [after: 1.1] A list or an object where text belongs SHALL be refused：JSON input of the command line、every text argument of every tool、values that still count as text 三個 Example 寫成測試。驗證：`NotTextTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] CHANGELOG 寫明這種呼叫會指名拒絕、什麼都不改。驗證：對照規格的 requirement。
