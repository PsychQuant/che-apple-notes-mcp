## Problem

Notes 給了空的 id 時，`undo` 與 `undo_history` 說 Notes 回了錯誤（#64）。

## Root Cause

這兩段文字是為了有錯誤的情形寫的，空的 id 沒有錯誤。

## Proposed Solution

兩種情形都改說「Notes 沒有確認」。

## Non-Goals

- 改變哪些寫入算不確定。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: Example 寫明不說 Notes 回了錯誤

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Tests/CheAppleNotesMCPTests/PartialWriteTests.swift
  - New: (none)
  - Removed: (none)
