## 1. 第一輪審查的修正

- [x] 1.1 Undo SHALL NOT pass over a write whose outcome is not known：old title and body、delete that cannot be undone、redo after an edit、failed write to a locked note、nothing left to redo 五個 Example 寫成測試並看到失敗；再把寫入前讀到的內容與復原用的操作分開，`redo` 也先讀一次。驗證：`UnknownOutcomeTests`。
- [x] 1.2 Undo SHALL restore what the write changed：規格的說法與 -1728 一致。驗證：對照規格的 requirement。

## 2. 文件

- [x] 2.1 [after: 1.1] README 寫明帶回的是寫入前那一刻的內容，鎖定的只有標題。驗證：對照規格的 requirement。
