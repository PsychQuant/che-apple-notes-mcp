## 1. 修正

- [x] 1.1 Folders that are marked for deletion SHALL NOT count as folders：deleted folders are not listed、deleted folder with the name of an existing one、name of a deleted folder 三個 Example 先寫成測試並看到失敗，再在 `SQLQueries.foldersBase` 加上排除已刪除資料夾的條件。驗證：`FolderListingTests` 裡帶這三個 Example 標記的測試。

## 2. 文件與實測

- [x] 2.1 [after: 1.1] CHANGELOG 寫明兩個工具不再看已刪除的資料夾，以及原本的行為。驗證：對照規格的 requirement。
- [x] 2.2 [after: 1.1] 用這個分支的 binary 對 macOS 27.4 的資料庫唯讀實測：`list_folders` 的筆數、每個資料夾用名稱查備忘錄的筆數。驗證：結果寫進 issue 的 Implementation Complete，不含資料夾名稱與備忘錄內容。
