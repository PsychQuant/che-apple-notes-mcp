## 1. 修正

- [x] 1.1 A read that fails SHALL be an error：locked store、damaged bodies 兩個 Example，加上帳號清單與開檔時的讀取，先寫成測試並看到失敗，再讓 `NotesStoreReader` 的九個讀取都經過同一個讀下一列的函式。驗證：`ReadFailureTests` 裡帶這兩個 Example 標記的測試與另外兩個測試。
- [x] 1.2 [after: 1.1] A changed schema SHALL count from the next call on：column removed or added 這個 Example 先寫成測試並看到失敗，再於問欄位之前讓 SQLite 更新 schema。驗證：`ReadFailureTests` 裡帶這個 Example 標記的測試。

## 2. 文件與實測

- [x] 2.1 [after: 1.2] CHANGELOG 寫明讀取失敗現在是錯誤，以及原本的回答。驗證：對照規格的 requirement。
- [x] 2.2 [after: 1.2] 用這個分支的 binary 對 macOS 27.4 的資料庫唯讀實測每個讀取工具，與 main 的 binary 比較。驗證：結果寫進 issue 的 Implementation Complete，不含資料夾名稱與備忘錄內容。
