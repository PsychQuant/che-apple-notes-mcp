## Problem

歷史裡有同一則備忘錄的兩次刪除時，`undo` 仍可能做出兩份（#66）：重建時 Notes 回報錯誤，`undo` 只丟掉那一步；更早的 `delete_note` 還留著舊 id 與內容，輪到它時又做一份。

## Root Cause

復原紀錄沒有地方記住「這則備忘錄可能已經以一個不知道的 id 存在」。

## Proposed Solution

- `undo` 可能已經重建備忘錄時，復原紀錄裡同一則備忘錄更早的刪除步驟都不再重建：留在原位、說明原因、交出當時的標題與內文。
- 確定沒有重建時（例如資料夾不存在），更早的步驟不變。

## Non-Goals

- 找出那一則新備忘錄的 id。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 可能已經重建之後，更早的刪除步驟不再重建

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/NoteUndoSafetyTests.swift, Tests/CheAppleNotesMCPTests/UndoStackTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
