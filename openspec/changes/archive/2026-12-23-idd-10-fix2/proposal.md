## Problem

第 2 輪 verify 還有 3 項要先修、6 項較小的：

- 文字跳脫的改動沒有 requirement。
- 新建備忘錄的 `undo` 只要一次讀不到資料夾，操作就被丟掉。
- 修改內文之後才加的附件，`undo` 時會消失而且沒有提示；附件數讀不到時被當成 0。
- `redo` 出錯時，操作已經回到 undo 歷史。
- 兩個測試沒有測到 Example 寫的事。
- `undo` 的描述沒有說 `create_notes_batch` 一次還原一則；README 的 Swift 版本不對。

## Root Cause

1. 「讀不到資料夾」被當成永遠不能還原，其實可能是會過去的錯誤。
2. 附件的提示靠一個在寫入前記下的數字，數字會過期，也可能讀不到。
3. `redo` 在執行之前就先改歷史。
4. 測試把出過錯的那一層整個換掉了。

## Proposed Solution

- 讀不到資料夾時回錯誤並保留操作。
- 拿掉附件數。凡是改寫內文的回答，都用同一句話說明附件不會回來。
- `redo` 成功後才放回 undo 歷史；出錯時清空 redo 歷史。
- 測試可以換掉「執行一段腳本」這一步，其餘都走真的程式。
- 補上文字跳脫的 requirement。

## Non-Goals

- `redo` 對已在「最近刪除」的備忘錄（#18）、同時讀取（#19），以及 #13 到 #17。

## Success Criteria

- 規格的每個 Example 都有測試；行為上的修正在修正前失敗、修正後通過。
- 拿掉主執行緒的切換、或改回用 tab 切欄位時，對應的測試每次都失敗。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
