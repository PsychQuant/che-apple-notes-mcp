## 1. 看了但不能刪

- [x] 1.1 The look at the folder and the delete SHALL be one script：failed look before the delete of undo and redo、folder that is not told to a batch 兩個 Example 寫成測試，並把每一個分支各改壞一次確認測試會失敗。驗證：`DeleteRaceTests`。
- [x] 1.2 The look at the folder and the delete SHALL be one script：what the script does 補「上層是 missing value」一列，script 答資料夾不明。驗證：`DeleteRaceTests`。

## 2. 規格一致

- [x] 2.1 Batch tools SHALL say what was done when they stop：讀資料夾逾時那一列改成問有沒有這則備忘錄。驗證：`BatchToolsTests` 的同名 Example。
