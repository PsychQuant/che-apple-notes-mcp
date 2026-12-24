## Problem

#98 的審查：Notes 說了資料夾名稱而沒給 id 時，`delete_note` 仍然刪除，之後不能復原；錯誤訊息先說再試一次，才說要先看備忘錄在哪裡。

## Root Cause

檢查只看是不是「最近刪除」，不看復原需要的資料夾 id；訊息的順序照規格的寫法。

## Proposed Solution

沒有資料夾 id 也拒絕；訊息先說到 Notes 看，再說重試或自己刪；script 不能編譯時不加這段話。

## Non-Goals

- 讀到明確在「最近刪除」的備忘錄，照舊永久刪除。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 資料夾 id、錯誤訊息的順序

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/DeleteRaceTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
