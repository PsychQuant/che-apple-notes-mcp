## Problem

`list_notes` 用 `folder` 找資料夾時只取第一個同名的資料夾，其他同名資料夾的備忘錄不在答案裡，也沒有說（#38）。

## Root Cause

伺服器用 `listFolders().first` 找資料夾。沒有資料庫時，腳本的 `folder "<name>"` 也只指到一個。

## Proposed Solution

列出每一個同名資料夾的備忘錄，兩條路徑都一樣。`account` 縮小到一個帳號，`folder_id` 指名一個資料夾。

## Non-Goals

- 同名時報錯：現在可用的呼叫會因此失敗。
- 沒有資料庫時其他被忽略的條件：#11。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 資料夾名稱代表每一個同名的資料夾

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Tests/CheAppleNotesMCPTests/FolderListingTests.swift, Tests/CheAppleNotesMCPTests/NoteScriptBuilderTests.swift, CHANGELOG.md, README.md
  - New: (none)
  - Removed: (none)
