## 1. 修正

- [x] 1.1 Batch tools SHALL say what was done when they stop：move stops、delete stops、create stops、write or look does not answer in time 四個 Example 先寫成測試並看到失敗，再讓三個工具一項一項做、停下時說明做完的、失敗的與沒試的，`create_notes_batch` 每建好一則就記進 undo 歷史。驗證：`BatchToolsTests` 裡帶這四個 Example 標記的測試。
- [x] 1.2 [after: 1.1] delete_notes_batch SHALL NOT remove a note permanently：same call again、one of two is already there、batch without a folder 三個 Example 先寫成測試並看到失敗，再讓 `delete_notes_batch` 刪每一則之前先看它在哪裡。驗證：`BatchToolsTests` 裡帶這三個 Example 標記的測試。
- [x] 1.3 [after: 1.2] 三段批次 AppleScript 與它們的測試移除後，程式裡沒有用不到的批次函式，其餘行為不變。驗證：全文搜尋找不到 `createNotesBatch`、`deleteNotesBatch`、`moveNotesBatch` 的定義，`make test-unit` 全部通過。

## 2. 文件與實測

- [x] 2.1 [after: 1.2] 工具說明、README、CHANGELOG 與 `mcpb/manifest.json` 寫明批次停下時回什麼，以及 `delete_notes_batch` 不再永久刪除。驗證：逐句對照規格的兩條 requirement。
- [x] 2.2 [after: 1.3] 用這個分支的 binary 對自建的測試備忘錄實測三個工具停下與重叫一次，並量 50 則的時間與 main 比較，之後清掉測試備忘錄。驗證：結果寫進 issue 的 Implementation Complete。
