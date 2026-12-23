## 1. 規格與測試

- [x] 1.1 update_note SHALL leave the note with the title that was given or that it had：改寫一句，加一個例子。驗證：在 `undo` 與 `redo` 之間改標題的測試。
- [x] 1.2 `ReadFailureTests` 的資料與鎖的測試。驗證：拿掉 `checkpoint()` 的鎖，測試每次都失敗。
