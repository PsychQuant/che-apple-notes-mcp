## Problem

沒有資料庫時，名稱含 tab 的備忘錄或資料夾不在列表裡，也沒有錯誤（#44）。

## Root Cause

腳本把一列的欄位用 tab 接成一段文字，Swift 切開後欄位數不對就丟掉那一列。

## Proposed Solution

每一列以清單傳回，欄位之間不需要分隔字元。讀不懂的列是錯誤，不丟掉。

## Non-Goals

- 查 Notes 允不允許名稱有 tab。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 來自 Notes 的列表有每一列，讀不懂就是錯誤

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Tests/CheAppleNotesMCPTests/NoteScriptBuilderTests.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/WithoutStoreTests.swift
  - Removed: (none)
