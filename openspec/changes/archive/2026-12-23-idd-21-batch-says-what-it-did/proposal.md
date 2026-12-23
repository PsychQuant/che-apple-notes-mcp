## Problem

批次工具在中間某一項失敗時，只回一個 AppleScript 錯誤，沒說前面做了什麼。呼叫者看到錯誤，合理的下一步是用同一串 id 再叫一次；對 `delete_notes_batch` 來說，這會把第一次已經移到「最近刪除」的備忘錄永久刪掉。`create_notes_batch` 失敗時，已經建好的備忘錄沒有進 undo 歷史，下一次 `undo` 撤到的是更早的動作。

在 main（854ebe4）上用自建的測試備忘錄重現過，三個工具都有，紀錄在 issue 的 Diagnosis。

## Root Cause

一批的每一項寫在同一段 AppleScript 裡，整段成功才有回傳值。Notes 拒絕其中一項時，腳本停在那裡，前面收集到的結果跟著消失，server 只拿到錯誤碼。另外，Notes 的刪除有兩種意思：移到「最近刪除」，或把已經在那裡的永久移除；`delete_notes_batch` 刪之前不看備忘錄在哪裡。

## Proposed Solution

三個工具改成一項一項呼叫已有的單筆操作（`createNote`、`moveNote`、`deleteNote`），所以每做完一項 server 就知道：

- 遇到第一個失敗的項目就停（與現在相同），回覆仍然是錯誤，並列出做完的、失敗的、沒試的；失敗的原因是逾時時，說明那一項可能其實做了。
- `create_notes_batch` 每建好一則就記進 undo 歷史。
- `delete_notes_batch` 刪每一則之前，用 `undo` 與 `redo` 已經在用的判斷看它在哪裡。已經在「最近刪除」的不動，並在回覆裡列出；Notes 沒說資料夾時停下，不刪那一則。

三段批次腳本不再使用，移除。

## Non-Goals

- `delete_notes_batch` 與 `move_notes_batch` 仍然不能 `undo`。
- 逾時但其實生效的寫入不補記進歷史（#16）；看過資料夾之後、刪除之前有人手動刪除（#24）；空清單的其他路徑（#15）。
- 不改成「失敗的跳過、其餘照做」：逾時之後每一項都可能再等兩分鐘。
- `delete_note` 的行為不變，它仍然可以永久刪除已經在「最近刪除」的備忘錄。

## Success Criteria

- 規格的每個 Example 都有測試，說明錯誤的測試在修正前失敗、修正後通過；`make test-unit` 全部通過。
- 用自建的測試備忘錄在 Notes 實測：同一串 id 叫兩次之後，第一則仍在「最近刪除」；建立失敗後 `undo` 撤到剛建的那一則。
- 量過一大批的時間，與 main 比較，寫進 issue。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/AppleScript/NotesScripting.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, Tests/CheAppleNotesMCPTests/NoteScriptBuilderTests.swift, README.md, CHANGELOG.md, mcpb/manifest.json
  - New: Sources/CheAppleNotesMCP/BatchStopped.swift, Tests/CheAppleNotesMCPTests/BatchToolsTests.swift
  - Removed: (none)
