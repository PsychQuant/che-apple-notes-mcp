## 1. 讀不懂的日期

- [x] 1.1 A date filter that cannot be read SHALL be refused：dates that cannot be read 這個 Example 寫成測試並看到失敗；再讓 `list_notes` 指名拒絕。驗證：`DateFilterTests`。
- [x] 1.2 [after: 1.1] A date filter that cannot be read SHALL be refused：dates that can be read 這個 Example 寫成測試。驗證：`DateFilterTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] 四個參數的說明寫明要有時間與時區；CHANGELOG 寫明這種呼叫會拒絕。驗證：對照規格的 requirement。
