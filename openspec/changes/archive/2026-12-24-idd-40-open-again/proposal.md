## Problem

伺服器只在啟動時試著開一次 Notes 資料庫。那一次不論為什麼失敗，之後每個讀取工具都改走 AppleScript，或說缺 Full Disk Access，直到伺服器結束（#40）。

## Root Cause

`Capabilities.probeSQLiteAccess()` 對每一種錯誤都回 `false`，`init` 用 `try?` 丟掉開檔的錯誤，而且只做一次。

## Proposed Solution

第一個需要資料庫的呼叫才開檔，失敗的話下一個呼叫再試。只有缺少讀取權限時改走 Notes 並說明 Full Disk Access；其他失敗回報 SQLite 的代碼與訊息。`--setup` 也分開說。

## Non-Goals

- 沒有權限時 AppleScript 路徑少了哪些條件：#11。
- 遇到鎖定時在同一個呼叫裡等待。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 開不了的資料庫會再試，只有缺權限才改走 Notes

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Capabilities.swift, Sources/CheAppleNotesMCP/main.swift, Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesSQLiteError.swift, Tests/CheAppleNotesMCPTests/CapabilitiesTests.swift, CHANGELOG.md, README.md
  - New: Sources/CheAppleNotesMCP/NotesSQLite/NotesStore.swift, Tests/CheAppleNotesMCPTests/StoreOpeningTests.swift
  - Removed: (none)
