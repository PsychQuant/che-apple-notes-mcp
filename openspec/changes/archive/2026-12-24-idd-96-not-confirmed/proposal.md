## Problem

`undo` 的說明仍寫 Notes 回報錯誤；`redo` 與把刪除的備忘錄重做一則的 `undo`，沒有測過「Notes 沒有收到」的錯誤。（#96）。

## Root Cause

#67 改了回答的用詞，沒有改說明；測試表只涵蓋第一次寫入。

## Proposed Solution

說明、README 與註解改成「沒有確認」；補測試與 Example；鎖的測試直接看有沒有要求上鎖。

## Non-Goals

- 工具的行為不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 補上 redo 與重做備忘錄時 Notes 沒有收到的 Example

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/OutcomeUnknown.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Tests/CheAppleNotesMCPTests/UnknownOutcomeTests.swift, Tests/CheAppleNotesMCPTests/PartialWriteTests.swift, Tests/CheAppleNotesMCPTests/ReadFailureTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
