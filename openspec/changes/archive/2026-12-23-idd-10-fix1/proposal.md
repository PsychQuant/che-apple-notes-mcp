## Problem

第 1 輪 verify 找到 undo 在幾種情況下仍然說錯或弄丟東西：

- 兩個重疊的 `undo` 都回報成功，其中一個操作沒有還原就從歷史消失。
- `delete_notes_batch` 收到同一則備忘錄的兩種 id，會刪兩次，第二次是永久刪除。
- 對新建備忘錄的 `undo` 不看它在哪裡，已經在「最近刪除」的會被永久刪除。
- 四千多行以上的內文寫不回去。
- 已經在「最近刪除」的備忘錄、附件消失、以及 `--cli` 模式，回報的 `undo_available` 或 `undone` 與事實不符。
- 沒有 Full Disk Access 時，`get_note` 把上鎖的備忘錄回成空的備忘錄。

## Root Cause

1. 這次改動讓 `undo` 先看歷史、等 Notes 回答、再移除「當時最後一筆」，中間沒有排隊。
2. id 解析之後沒有去掉重複。
3. 還原前沒有看備忘錄目前所在的資料夾與附件數。
4. `AppleScriptEscape.quote` 每一行產生一個 `& return &`，AppleScript 處理不了太長的運算式。

## Proposed Solution

- 會改備忘錄的工具與 `undo`、`redo`、`undo_history` 各自整個在主執行緒執行，一次一個。
- 批次工具解析 id 之後去掉重複，保留順序。
- 擷取多讀附件數；資料夾名稱是 `Recently Deleted` 時視為已刪除。
- 換行放進字串常數裡。
- `--cli` 每次呼叫是一個獨立的程序，所以回報不能 undo。

## Non-Goals

- 逾時但實際生效的寫入（#16）、`redo` 後 `undo` 蓋掉中間的編輯（#17）、`redo` 用舊 id（#14）。

## Success Criteria

- 規格的每個 Example 都有測試，修正前失敗、修正後通過。
- 用自建的測試備忘錄實測：長內文、附件、已在「最近刪除」、以及原本的刪除、更新、搬移。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/main.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Sources/CheAppleNotesMCP/AppleScript/AppleScriptEscape.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, README.md, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/NoteUndoSafetyTests.swift
  - Removed: (none)
