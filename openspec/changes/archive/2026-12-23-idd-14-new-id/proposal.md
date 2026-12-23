## Problem

`undo` 刪除時，備忘錄若已不在最近刪除，會重新建立一則，id 也跟著變。復原與重做紀錄仍指向舊的 id：`redo` 以錯誤結束，更早操作的 `undo` 回答備忘錄不存在，那一步也就丟掉了（#14）。

## Root Cause

`handleUndo` 只把新的 id 放進回答的 `restored_as`，沒有告訴紀錄。

## Proposed Solution

- `undo` 重新建立備忘錄之後，把兩個紀錄裡的舊 id 換成新的 id，包括剛復原的那一步。只剩文字說明的步驟也換。
- 比對 id 時不分大小寫，因為 Notes 接受任何大小寫。

## Non-Goals

- 重新建立時 Notes 中途失敗（#59）、搬進最近刪除（#62）。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`redo` 失敗之後的 `undo` 不會做出第二份；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 重新建立的備忘錄之後的 `undo` 與 `redo` 指向新的備忘錄

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, Tests/CheAppleNotesMCPTests/UndoStackTests.swift, README.md, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/RestoredNoteTests.swift
  - Removed: (none)
