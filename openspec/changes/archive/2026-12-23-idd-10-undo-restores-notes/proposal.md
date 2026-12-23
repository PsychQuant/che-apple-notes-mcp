## Problem

`delete_note`、`update_note`、`move_note` 之後呼叫 `undo`，舊狀態沒有還原，回應卻是 `undone: true`。重現：用 `list_notes` 或 `create_note` 給的 id 呼叫 `update_note` 改標題與內文，再呼叫 `undo`，標題與內文停在新的值。

另外，把 `list_notes` 給的 id 直接交給寫入工具，Notes 回 AppleScript 錯誤 -1728。

## Root Cause

1. `NotesStoreReader.getNote(identifier:)` 拿 id 去比裸的 `ZIDENTIFIER`。工具給出去的 id 都是 `x-coredata://…/ICNote/p<PK>`，永遠比不中，呼叫端用 `try?` 吞掉，於是沒有舊狀態可還原。
2. `Note.appleScriptID` 的 host 用帳號識別碼；Notes 用的是 store 的 UUID（`Z_METADATA.Z_UUID`）。

## Proposed Solution

- 讀出 store UUID，`appleScriptID` 用它當 host；所有收備忘錄 id 的工具先經過同一個解析步驟，再交給 Notes 或 SQLite。這移除上面兩個原因。
- 寫入前向 Notes 擷取舊狀態，不用 SQLite：它可能落後剛做完的寫入。資料夾記它的 id。
- 刪除的 undo 把原本的備忘錄從「最近刪除」搬回原資料夾，id 不變。備忘錄已經不在時，才用擷取的內文重建一份。
- AppleScript 在主執行緒執行，擷取只用一次讀取拿備忘錄的屬性。server 在 Swift concurrency 的執行緒池處理呼叫，從那裡送出的 Apple event 要等很多秒才收到回覆；寫入前多了一次擷取，不改的話刪除一則備忘錄可能等上幾分鐘。
- 擷取不到時，寫入工具在結果說明，`undo` 回 `undone: false` 與原因。

## Non-Goals

- `list_notes` 依資料夾名稱篩選在 macOS 27 失敗、`update_note` 同時改標題與內文時標題丟失、`redo` 用舊 id：各有自己的 issue。
- 批次工具不記錄 undo，維持現狀。
- 內文還原的是 Notes 給出的 HTML；HTML 裝不下的內容（例如非圖片的附件）在 `update_note` 改寫內文後不會回來。

## Success Criteria

- `make test-unit` 全過，其中有測試從 `list_notes` 的輸出取 id、刪除、undo、比對標題與內文。
- 三個寫入工具在擷取失敗時都說明 undo 不可用，`undo` 不回 `undone: true`。
- 用這個分支的 binary 對自建的測試備忘錄實測刪除、更新、搬移的 undo。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/NoteEntity.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Sources/CheAppleNotesMCP/NotesSQLite/SQLQueries.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, README.md, CHANGELOG.md
  - New: Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Sources/CheAppleNotesMCP/AppleScript/NotesScripting.swift, Tests/CheAppleNotesMCPTests/NoteUndoTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, Tests/CheAppleNotesMCPTests/NotesControllerTests.swift
  - Removed: (none)
