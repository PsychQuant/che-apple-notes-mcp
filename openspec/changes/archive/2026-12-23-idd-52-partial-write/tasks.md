## 1. 做到一半的寫入

- [x] 1.1 Undo SHALL NOT pass over a write whose outcome is not known：stops between the body and the title、new note without an id 兩個 Example 用真的 script 寫成測試，看到 -1728 的部分失敗；再讓兩個 script 從第一個改動開始換掉 -1728。驗證：`PartialWriteTests`。
- [x] 1.2 [after: 1.1] A failed undo SHALL NOT be reported or recorded as done：undo stops between the body and the title 這個 Example 寫成測試。驗證：`PartialWriteTests`。

## 2. 文件

- [x] 2.1 [after: 1.2] README 與 CHANGELOG 寫明 -1728 什麼時候代表什麼都沒做。驗證：對照規格的 requirement。
