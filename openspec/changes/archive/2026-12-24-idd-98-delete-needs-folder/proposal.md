## Problem

`delete_note` 查不出備忘錄在哪裡時仍然刪除；備忘錄當時若在「最近刪除」，就是永久刪除，而且沒有人事先知道（#98）。

## Root Cause

規格原本就這樣要求：先前狀態讀不到時照樣寫入。`redo` 與 `delete_notes_batch` 的做法相反。維護者在 2026-12-24 選擇改成拒絕。

## Proposed Solution

讀取失敗，或 Notes 沒說備忘錄在哪裡時，`delete_note` 不送出刪除，回傳錯誤，說明沒有刪除、原因與可以怎麼做。

## Non-Goals

- 讀到明確在「最近刪除」的備忘錄，照舊永久刪除；`update_note` 與 `move_note` 不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: `delete_note` 不知道備忘錄在哪裡時不刪除

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/DeleteRaceTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoTests.swift, Tests/CheAppleNotesMCPTests/UnknownOutcomeTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
