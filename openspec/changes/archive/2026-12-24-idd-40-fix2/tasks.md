## 1. 規格

- [x] 1.1 AppleScript fallback SHALL refuse share metadata queries when SQLite is unavailable：改成缺權限，測試標上情境。驗證：`ServerHandlerTests`，並列出所有規格裡提到讀不到、不可用與 Full Disk Access 的句子逐句讀過。
- [x] 1.2 A store that cannot be opened SHALL be tried again：file that is missing or no database 引用整句錯誤訊息。驗證：`StoreOpeningTests`。
