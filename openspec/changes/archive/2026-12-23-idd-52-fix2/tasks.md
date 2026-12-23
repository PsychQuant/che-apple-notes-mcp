## 1. 第二輪審查的修正

- [x] 1.1 Undo SHALL NOT pass over a write whose outcome is not known：title alone, and Notes does not tell the id 這個 Example 用真的 script 寫成測試並看到失敗；再讓更新的 script 寫完之後不再問 Notes。驗證：`PartialWriteTests`。
- [x] 1.2 Scenario「Write ends in an error」的 WHEN 只排除第一個改動之前的 -1728。驗證：對照規格的 requirement。

## 2. 文件

- [x] 2.1 [after: 1.1] CHANGELOG 寫明 `undo` 寫回內文之後停下時留住步驟。驗證：對照規格的 requirement。
