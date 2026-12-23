## Problem

寫入已經生效、但 Notes 用錯誤（例如逾時的 -1712）回答時，工具只回錯誤，復原紀錄裡沒有這一步。下一次 `undo` 會改去復原更早、不相干的操作，並回報成功。呼叫端看不出這次寫入可能已經生效，寫入前讀到的標題與內文也就此丟掉。

## Root Cause

工具在 Notes 沒有回報錯誤時才記錄，把錯誤當成「什麼都沒發生」。批次工具早就用另一條規則：除了備忘錄或資料夾不存在（-1728）之外，都可能已經做了。

## Proposed Solution

- 同一條規則用在所有會記錄的寫入：`create_note`、`create_notes_batch` 的每一則、`update_note`、`delete_note`、`move_note`，以及 `redo` 的寫入。
- 錯誤說明這次改動可能已經生效，並附上寫入前的標題與內文。`--cli` 也一樣，所以那裡也要先讀舊的狀態。
- 復原紀錄留一步「結果不明」。`undo` 到這一步時什麼都不改，說明結果不明、附上舊的標題與內文，並移除這一步。

## Non-Goals

- 由 `undo` 復原結果不明的寫入。改動若沒有生效，把舊內文再寫一次會讓備忘錄失去附件。
- `move_notes_batch`、`delete_notes_batch` 與資料夾的工具：它們本來就不在復原紀錄裡。

## Success Criteria

- 每個 Example 都有測試，修正前失敗、修正後通過（「nothing to write to」除外，它守住原本就對的行為）；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 以錯誤結束的寫入也有自己的一步，`undo` 不會越過它

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, Tests/CheAppleNotesMCPTests/NoteUndoSafetyTests.swift, CHANGELOG.md, README.md
  - New: Sources/CheAppleNotesMCP/OutcomeUnknown.swift, Tests/CheAppleNotesMCPTests/UnknownOutcomeTests.swift
  - Removed: (none)
