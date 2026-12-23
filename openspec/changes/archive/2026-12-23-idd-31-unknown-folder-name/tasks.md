## 1. 修正

- [x] 1.1 A folder name that matches no folder SHALL be refused：folder name that matches no folder、folder name in another account 兩個 Example 先寫成測試並看到失敗，再讓 `handleListNotes` 在找不到資料夾時回錯誤。驗證：`FolderListingTests` 裡帶這兩個 Example 標記的測試。

## 2. 文件與實測

- [x] 2.1 [after: 1.1] CHANGELOG 寫明不存在的 `folder` 是錯誤，以及原本的行為。驗證：對照規格的 requirement。
- [x] 2.2 [after: 1.1] 用這個分支的 binary 對 macOS 27.4 的資料庫唯讀實測：不存在的名稱、存在的名稱、不帶 `folder`。驗證：結果寫進 issue 的 Implementation Complete，不含資料夾名稱與備忘錄內容。
