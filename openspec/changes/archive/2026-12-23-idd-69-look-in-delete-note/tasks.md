## 1. delete_note 用同一段 script

- [x] 1.1 The look at the folder and the delete SHALL be one script：delete_note 這個 Example 寫成測試並看到失敗；再讓 `delete_note` 在讀到別的資料夾時改用 #24 的 script。驗證：`DeleteRaceTests`。
- [x] 1.2 [after: 1.1] The look at the folder and the delete SHALL be one script：failed look before the delete of delete_note 這個 Example 寫成測試。驗證：`DeleteRaceTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] README、工具說明與 CHANGELOG 寫明這時備忘錄留在「最近刪除」、回答是 `deleted: false`。驗證：對照規格的 requirement。
