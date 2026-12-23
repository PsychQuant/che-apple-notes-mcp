## Problem

`delete_note` 先讀備忘錄（給 `undo` 用），再用另一段 script 刪除。備忘錄在兩段之間進到「最近刪除」（在 Notes 手動刪除，或同步）時，刪除會把它永久移除，回答仍是 `deleted: true` 而且 `undo_available: true`（#69）。

## Root Cause

與 #24 相同：前一段 script 的回答決定後一段要做什麼，刪除那一段自己不看資料夾。#24 沒有改 `delete_note`，因為它本來就會永久刪除在「最近刪除」裡的備忘錄。

## Proposed Solution

- 讀到備忘錄在別的資料夾時，改用 #24 的那一段 script 刪除。
- script 發現它已在「最近刪除」：什麼都不刪，回答 `deleted: false` 與原因，復原紀錄不變。
- script 不知道資料夾：回錯誤，寫明什麼都沒有刪。

## Non-Goals

- 改變「讀的時候就在最近刪除」的情況：仍然永久刪除。
- 改變「讀的時候 Notes 不說資料夾」的情況：仍然刪除，回答說不能復原。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: `delete_note` 也在同一段 script 裡看資料夾與刪除

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/DeleteRaceTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
