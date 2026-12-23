## 1. 一段 script 看資料夾並刪除

- [x] 1.1 The look at the folder and the delete SHALL be one script：undo of a create、redo of a delete、delete_notes_batch 三個 Example 寫成測試並看到失敗；再讓三條路徑改用同一段 script。驗證：`DeleteRaceTests`。
- [x] 1.2 [after: 1.1] The look at the folder and the delete SHALL be one script：what the script does 這個 Example 用真的 script 配上替身寫成測試，並在 Notes 用一則新建的測試備忘錄確認刪除、留在最近刪除、不存在三種結果。驗證：`DeleteRaceTests` 與實測紀錄。

## 2. 文件

- [x] 2.1 [after: 1.2] CHANGELOG 寫明三條路徑不再遺失剛進到最近刪除的備忘錄。驗證：對照規格的 requirement。
