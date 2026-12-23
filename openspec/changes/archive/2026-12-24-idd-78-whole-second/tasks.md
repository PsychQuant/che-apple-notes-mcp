## 1. 整秒

- [x] 1.1 A date filter SHALL take the whole second that it names：note at the end and at the start of the range、the next second 兩個 Example 寫成測試並看到失敗；再讓 `created_before` 與 `modified_before` 包含那一整秒。驗證：`DateFilterTests`。

## 2. 文件

- [x] 2.1 [after: 1.1] CHANGELOG 寫明。驗證：對照規格的 requirement。
