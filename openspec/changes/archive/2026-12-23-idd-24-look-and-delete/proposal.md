## Problem

`undo` 新增、`redo` 刪除與 `delete_notes_batch` 先用一段 script 問備忘錄在哪個資料夾，再用另一段刪除。備忘錄在兩段之間進到「最近刪除」（在 Notes 手動刪除，或同步）時，刪除會把它永久移除，回答仍是成功（#24）。

## Root Cause

判斷「不在最近刪除」的是 Swift，依據是前一段 script 的回答；刪除那一段自己不看資料夾。

## Proposed Solution

- 一段 script 先看資料夾，只有不在「最近刪除」時才刪除，並回報是哪一種結果。
- 三條路徑都改用它。`redo` 仍先讀整則備忘錄，因為復原紀錄要留下 `redo` 之前的樣子（#17）。

## Non-Goals

- `delete_note`（另開 issue）：它本來就會永久刪除在「最近刪除」裡的備忘錄。
- 讓 Notes 把看與刪當成一個動作；一段 script 仍是好幾個事件。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 看資料夾與刪除在同一段 script 裡

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/AppleScript/NotesScripting.swift, Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/DeleteRaceTests.swift
  - Removed: (none)
