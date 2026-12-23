## Problem

兩句舊的規格說「讀不到資料庫」時以 id 查詢要回 Full Disk Access 的訊息，與「只有缺權限才這樣」的新規則矛盾（#40 第一輪驗證）。`SQLITE_AUTH` 的判斷沒有測試，批次工具對每一個 id 各問一次有沒有資料庫。

## Root Cause

只改了一句提到「讀不到」的規格，沒有搜尋其他地方。權限的判斷寫在開檔的錯誤處理裡，測試碰不到。

## Proposed Solution

規格各處改成「缺權限」，並寫明「沒有資料庫的伺服器」指的就是缺權限。權限的判斷成為一個看錯誤碼與路徑的函式。批次的所有 id 只問一次。

## Non-Goals

- 沒有權限時少了哪些條件：#11。

## Success Criteria

- 規格沒有兩句互相矛盾；`make test-unit` 全部通過；改回每個 id 各問一次時測試會失敗。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 資料夾工具的 id 與「沒有資料庫」的意思
- `note-undo`: 備忘錄工具的 id 與 get_note 在缺權限時的回答

## Impact

- Affected specs: notes-store-reading, note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Tests/CheAppleNotesMCPTests/StoreOpeningTests.swift
  - New: (none)
  - Removed: (none)
