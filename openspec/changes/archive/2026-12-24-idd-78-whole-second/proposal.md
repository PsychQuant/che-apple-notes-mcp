## Problem

把工具給的 `modified_at` 或 `created_at` 傳回 `list_notes` 當 `modified_before` 或 `created_before`，那一則備忘錄自己不在答案裡（#78）。

## Root Cause

工具給的時間沒有小數秒，資料庫裡的時間有。`<=` 拿帶小數的時間與整秒比，同一秒裡稍晚的就算超過。

## Proposed Solution

範圍包含給的那一整秒：改成小於下一秒。

## Non-Goals

- 讓工具給出或接受小數秒。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 日期範圍包含給的那一整秒

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Tests/CheAppleNotesMCPTests/DateFilterTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
