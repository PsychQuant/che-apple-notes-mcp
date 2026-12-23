## 1. 重疊的讀取

- [x] 1.1 Reads that overlap SHALL each have their own answer：先把 overlapping calls of get_note、read tools that overlap、failed read next to one that succeeds 三個 Example 寫成測試並看到失敗，再讓 `NotesStoreReader` 每個使用連線的函式都持有同一把鎖。驗證：`OverlappingReadTests` 裡帶 Example 標記的測試；拿掉任何一個函式的鎖，至少有一個測試失敗。

## 2. 文件

- [x] 2.1 [after: 1.1] CHANGELOG 寫明重疊的讀取不再讓伺服器停掉。驗證：對照規格的 requirement。
