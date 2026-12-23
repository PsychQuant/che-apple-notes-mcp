## 1. 篩選不丟掉

- [x] 1.1 A folder name that matches no folder SHALL be refused：filter that is not text 這個 Example 寫成測試，並拿掉 #54 的檢查確認它會失敗。驗證：`FolderListingTests`。
- [x] 1.2 A folder name that matches no folder SHALL be refused：folder and folder_id together 這個 Example 寫成測試，並改成先看 `folder` 確認它會失敗。驗證：`FolderListingTests`。

## 2. 文件

- [x] 2.1 [after: 1.1] CHANGELOG 的 #54 那一條補上 `list_notes` 的篩選。驗證：對照規格的 requirement。
