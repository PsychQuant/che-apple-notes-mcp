## Problem

`undo` 刪除時，備忘錄若已不在最近刪除，會重新建立一則。Notes 建好之後才回報錯誤時，只有逾時算「可能已經建好」；其他錯誤會留下那一步，再 `undo` 一次就做出第二份。建好之後的 -1728 則被當成資料夾不存在。`undo` 把備忘錄搬回去之後還會讀一次 id，這次讀取失敗時，搬好的備忘錄被回報成不存在，或被多做一份（#59）。

## Root Cause

- `restoreDeletedNote` 只認得逾時，沒有用 #16 定下的規則：錯誤之後結果不明，除非 Notes 在第一個改動之前說沒有這個備忘錄或資料夾。
- 重新建立的 script 沒有像 `create_note` 那樣，把第一個改動之後的 -1728 換成別的錯誤。
- 依資料夾 id 搬移的 script 在搬完之後讀 id，結果沒有人用。

## Proposed Solution

- 重新建立時，除了建立之前的 -1728，任何錯誤都回答 `undone: false`，附上標題與內文，並拿掉那一步。判斷用與寫入工具相同的那一個函式。
- 重新建立的 script 在備忘錄建好之後換掉 -1728。
- 依資料夾 id 搬移之後不再問 Notes。

## Non-Goals

- `undo` 新增與 `redo` 刪除時查看與刪除分成兩段（#24）。
- 搬進最近刪除（#62）。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 重新建立備忘錄時出錯，以及搬回去之後讀不到 id，`undo` 怎麼回答

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/AppleScript/NotesScripting.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, Tests/CheAppleNotesMCPTests/NoteUndoSafetyTests.swift, Tests/CheAppleNotesMCPTests/PartialWriteTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
