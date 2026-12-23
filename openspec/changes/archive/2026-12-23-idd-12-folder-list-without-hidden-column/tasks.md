## 1. 修正

- [x] 1.1 Folders SHALL be listed with or without the column for hidden folders：folders without the column、shared filter without the column、notes of a named folder without the column 三個 Example 先寫成測試並看到失敗，再讓讀取端在沒有欄位時以 `NULL` 代替；hidden folder with the column 的測試在修正前後都通過。驗證：`FolderListingTests` 裡帶這四個 Example 標記的測試。

## 2. 文件與實測

- [x] 2.1 [after: 1.1] CHANGELOG 寫明兩個工具在沒有這個欄位的 macOS 上可用，以及 `is_hidden` 的值。驗證：逐句對照規格的 requirement。
- [x] 2.2 [after: 1.1] 用這個分支的 binary 對 macOS 27.4 的資料庫唯讀實測 `list_folders`（含 `shared`）與 `list_notes` 帶 `folder`。驗證：結果寫進 issue 的 Implementation Complete，不含資料夾名稱與備忘錄內容。
