## Problem

規格說日期篩選的格式就是讀取工具給的格式，但來自 Notes 的日期是系統語言的文字，不能拿來篩選（#77）。

## Root Cause

腳本把日期轉成文字（`as string`），結果隨系統語言與格式改變。

## Proposed Solution

腳本傳回日期本身，伺服器用同一個函式寫成 `2030-01-01T00:00:00Z`。那一句規格因此成立，並直接寫出格式。

## Non-Goals

- 接受其他格式的日期篩選。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 來自 Notes 的日期與資料庫的同一種格式

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/WithoutStoreTests.swift
  - Removed: (none)
