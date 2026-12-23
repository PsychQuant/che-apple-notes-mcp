## Problem

沒有 Full Disk Access 時，`list_notes` 安靜忽略大部分篩選，日期欄位的名稱與有資料庫時不同，少了哪些欄位也沒說（#11）。

## Root Cause

AppleScript 路徑只用到 `folder`、`account` 與 `limit`，其餘參數讀了就丟；回答的欄位名稱是另外取的。

## Proposed Solution

Notes 做不到的參數指名拒絕，Notes 不會收到任何東西。欄位名稱與資料庫的回答一致，填不出來的列在 `missing_fields`。README 寫明差異。

## Non-Goals

- 用 AppleScript 補上那些篩選或欄位。
- 沒有 `folder` 時讀所有資料夾：維持 `Notes`，README 與工具說明寫明。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 來自 Notes 的回答指名拒絕做不到的，並列出少了哪些欄位
- `note-undo`: `get_note` 的 requirement 指到那份清單

## Impact

- Affected specs: notes-store-reading, note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, CHANGELOG.md, README.md
  - New: Tests/CheAppleNotesMCPTests/WithoutStoreTests.swift
  - Removed: (none)
