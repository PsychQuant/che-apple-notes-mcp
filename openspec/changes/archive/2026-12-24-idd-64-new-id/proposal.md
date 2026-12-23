## Problem

備忘錄重新建立後，步驟的文字裡和舊 id 相同的字都被換掉，包括資料夾名稱；空的 id 也直接拿來用（#64）。

## Root Cause

步驟只存一整段文字，換 id 時逐字比對；建立的腳本回什麼就當成 id。

## Proposed Solution

步驟把 id 和文字分開存。空的 id 是錯誤，備忘錄算「可能已經建立」。

## Non-Goals

- 改變步驟的用字。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 只換掉 id；空的 id 算不確定

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/UndoStackTests.swift, Tests/CheAppleNotesMCPTests/PartialWriteTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
