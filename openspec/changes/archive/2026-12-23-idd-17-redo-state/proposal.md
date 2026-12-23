## Problem

`redo` 把操作原樣放回復原紀錄，裡面是第一次寫入之前的狀態。`undo` 與 `redo` 之間在 Notes 做的修改，會被下一次 `undo` 蓋掉，兩次呼叫都回報成功。`update_note` 遺失標題與內文，`delete_note` 與 `move_note` 遺失資料夾；重做刪除之後備忘錄又被永久刪除時，`undo` 用舊的內容重新建立它（#17）。

## Root Cause

`handleRedo` 最後以從重做紀錄拿出來的那一個操作呼叫 `completeRedo`，沒有用寫入前那一刻讀到的狀態。`redo` 搬移之前完全沒有讀。

## Proposed Solution

- `redo` 是一次新的寫入：用寫入前那一刻的狀態重新做一個操作，做法與第一次呼叫共用同一段程式。
- 讀不到時照第一次寫入的規則：照樣寫入，回答 `undo_available: false` 與原因，之後的 `undo` 說明無法復原。
- `redo` 的回答與第一次寫入一樣有 `undo_available`、`undo_limit`。

## Non-Goals

- `redo` 刪除在不知道資料夾時照舊拒絕（#18）。
- 重新建立的備忘錄 id 不同（#14）。

## Success Criteria

- 五種寫入的 `redo` 之後，`undo` 恢復中間的修改；新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: `redo` 之後的 `undo` 恢復 `redo` 前一刻的狀態

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, README.md, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/RedoTests.swift
  - Removed: (none)
