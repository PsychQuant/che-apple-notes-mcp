## Problem

有 Full Disk Access 時，`list_folders` 給的 `id` 是資料庫裡的識別碼。`update_folder`、`delete_folder`、`prepare_share_folder` 把它原樣交給 Notes，Notes 不認得，每次都失敗（#22）。

## Root Cause

資料夾工具沒有像備忘錄工具（#10）那樣，先把 id 換成 Notes 認得的 `x-coredata` 形式。

## Proposed Solution

三個工具先在資料庫裡找出那個資料夾，把它的 `x-coredata` id 交給 Notes。找不到，或兩個資料夾有同一個 id 時報錯，Notes 什麼都沒收到。已經是 `x-coredata` 形式的 id 照舊原樣交出。

## Non-Goals

- 改變 `list_folders` 給的 id：`list_notes` 的 `folder_id` 與 `get_share_metadata` 也用它。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 資料夾工具收 `list_folders` 給的 id

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/FolderIDTests.swift
  - Removed: (none)
