## Problem

有 Full Disk Access 時，Notes 顯示的某些帳號不在列表裡，沒有任何說明（#37）。

## Root Cause

IMAP、Exchange 這類帳號的資料放在 Notes 較舊的資料庫，伺服器只讀 `NoteStore.sqlite`。

## Proposed Solution

唯讀打開較舊的資料庫，只取帳號名稱，在列表之後另附一段文字說明答案少了哪些帳號。列表本身不變，也不問 Notes。`list_notes` 找不到資料夾時，錯誤也附上同一句。

## Non-Goals

- 把那些帳號的資料夾與備忘錄放進答案：舊資料庫有 Notes 不顯示的資料夾，選哪些要用猜的。
- 每次列表都問 Notes。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 答案說明資料庫沒有哪些帳號

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/NotesStore.swift, Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/CLIRunner.swift, CHANGELOG.md, README.md, mcpb/manifest.json
  - New: Sources/CheAppleNotesMCP/NotesSQLite/OlderNotesStore.swift, Tests/CheAppleNotesMCPTests/OtherAccountsTests.swift
  - Removed: (none)
