## Problem

第 3 輪 verify 沒有 Blocking，還有這些要修：

- 被拒絕的 `redo` 之後，後面的步驟還在，下一次 `redo` 會搬動或修改已經在「最近刪除」的備忘錄。
- `update_note` 的內文給 null 時，內文被清空；標題與內文都沒給時仍記成一次修改，`undo` 會蓋掉之後改的標題。
- id 裡有 NUL 時繞過「每則只交一次」與「不收資料夾 id」的檢查。
- 文字跳脫的時間隨長度平方成長。
- 文字開頭的 U+FEFF 會不見，requirement 沒寫；README 與工具描述有三處不準。

## Root Cause

1. 清空 redo 歷史只寫在出錯的那條路上。
2. 「有這個引數」和「這個引數有值」沒有分開。
3. 去重比的是字串，Notes 認 id 不分大小寫；AppleScript 又會拿掉開頭的 U+FEFF。
4. 每遇到一個要跳脫的字元就複製整段文字。

## Proposed Solution

- 被拒絕的 `redo` 也清空 redo 歷史。
- `update_note` 只改有給值的部分，兩者都沒給就拒絕。
- 含可列印 ASCII 以外字元的 id 一律拒絕；去重與資料夾檢查不分大小寫。
- 跳脫時一次加一個字元。

## Non-Goals

- 批次中途失敗時的回報、資料夾 id 的形式（另開 issue），以及 #13 到 #19。

## Success Criteria

- 規格的每個 Example 都有測試；行為上的修正在修正前失敗、修正後通過。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Sources/CheAppleNotesMCP/AppleScript/AppleScriptEscape.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
