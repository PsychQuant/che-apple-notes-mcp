## 1. 修正

- [x] 1.1 Batch tools SHALL say what was done when they stop：write or look fails 與 moved notes cannot be found again 兩個 Example 先寫成測試並看到失敗，再拿掉搬移之後的讀取，並改「可能已經做了」的判斷。驗證：`BatchToolsTests` 裡帶這兩個 Example 標記的測試。
- [x] 1.2 [after: 1.1] delete_notes_batch SHALL NOT delete a note that is in Recently Deleted：requirement 改名並縮到程式做到的範圍，same call again、one of two is already there、batch without a folder 三個 Example 的測試照舊通過。驗證：`BatchToolsTests` 裡帶這三個 Example 標記的測試。

## 2. 文件與實測

- [x] 2.1 [after: 1.2] 工具說明、README 與 CHANGELOG 的句子與規格一致。驗證：逐句對照兩條 requirement。
- [x] 2.2 [after: 1.1] 用這個分支的 binary 對自建的測試備忘錄再實測一次搬移、刪除與建立，之後清掉。驗證：結果寫進 issue 的 Implementation Complete。
