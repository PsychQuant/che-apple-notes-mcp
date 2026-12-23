## 1. 規格

- [x] 1.1 Folder tools SHALL accept the id that list_folders gives、Note tools SHALL accept the ids that the read tools return、get_note SHALL say what it cannot give without the store：改成缺權限。驗證：搜尋規格裡其他提到讀不到資料庫的句子。

## 2. 程式與測試

- [x] 2.1 A store that cannot be opened SHALL be tried again：what a code of SQLite means 寫成測試；批次的 id 只問一次。驗證：`StoreOpeningTests`。
