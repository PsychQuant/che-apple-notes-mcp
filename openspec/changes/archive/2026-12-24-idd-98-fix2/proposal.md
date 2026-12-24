## Problem

#98 第 2 輪審查：規格有兩句可以讀成和程式不同的意思；Notes 說備忘錄在「最近刪除」而沒給資料夾 id 時，`undo` 不能用的原因寫錯；Notes 說了資料夾名稱而沒給 id 時，錯誤說成沒有說是哪個資料夾。

## Root Cause

決定原因時先看資料夾 id，再看是不是「最近刪除」；兩種情形共用一句錯誤訊息。

## Proposed Solution

先看是不是「最近刪除」；沒有 id 時用自己的訊息；規格寫清楚。

## Non-Goals

- 哪些備忘錄會刪除、哪些不會，都不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 永久刪除時的 undo 原因、沒有資料夾 id 時的錯誤

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/DeleteRaceTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoSafetyTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
