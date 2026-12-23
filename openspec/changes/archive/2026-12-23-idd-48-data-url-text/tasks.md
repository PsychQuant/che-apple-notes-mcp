## 1. 參數的檢查

- [x] 1.1 A text that did not arrive as it was sent SHALL be refused：text of a new note、update with a title and such a body、such a text among ids, keywords and names、data inside a text 四個 Example 先寫成測試並看到失敗，參數照函式庫的方式解碼；再讓 `executeToolCall` 在工具執行之前拒絕。驗證：`DataURLTextTests`。

## 2. 文件

- [x] 2.1 [after: 1.1] README 與 CHANGELOG 寫明這種文字會被拒絕、怎麼避開。驗證：對照規格的 requirement。
