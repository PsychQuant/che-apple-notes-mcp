## Problem

`redo` 重做一次刪除時，直接要 Notes 刪掉備忘錄，沒有先看它在哪裡。`delete_note`、`undo` 之後，如果備忘錄又被 `delete_notes_batch` 或在 Notes 裡手動刪除，`redo` 會把它從「最近刪除」永久移除，還回報 `redone: true`。

## Root Cause

在 Notes 裡，刪除有兩種意思：把備忘錄移到「最近刪除」，或把已經在那裡的備忘錄永久移除。`undo` 一次新建時會先看備忘錄在哪裡，`redo` 一次刪除時不會。批次刪除與手動刪除不進 undo 歷史，所以舊的刪除步驟還留在 redo 歷史裡。

## Proposed Solution

`redo` 一次刪除之前，用 `undo` 一次新建已經在用的同一個判斷（`isInRecentlyDeleted`）。Notes 說它不在「最近刪除」才刪；已經在那裡，或 Notes 沒說資料夾，就什麼都不刪，回答 `redone: false` 與原因。

## Non-Goals

- `redo` 用舊的 id（#14）、`redo` 之後 `undo` 蓋掉中間的編輯（#17）。
- 其他工具的行為不變。

## Success Criteria

- 規格的每個 Example 都有測試；前兩個在修正前失敗、修正後通過。
- 用自建的測試備忘錄在 Notes 裡實測：修正前備忘錄不見，修正後仍在「最近刪除」。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/NoteUndoSafetyTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
