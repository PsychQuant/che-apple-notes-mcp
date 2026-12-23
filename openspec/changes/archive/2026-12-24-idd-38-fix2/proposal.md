## Problem

標記 script without the store 的測試直接呼叫腳本產生器。伺服器在這條路徑不把 `account` 與 `limit` 交給腳本時，測試照樣通過（#38 第二輪驗證）。另外規格的一句與 `folder` 的參數說明，沒有說它們只在有資料庫時成立。

## Root Cause

替身只記資料夾的名稱，沒有記其他參數。文字是從有資料庫的路徑寫的。

## Proposed Solution

替身記下會送出的整段腳本，測試從 `list_notes` 開始呼叫。規格寫明哪些是有資料庫時的行為；參數說明只留兩條路徑都成立的 `account`。

## Non-Goals

- 沒有資料庫時被忽略的條件，包括 `folder_id`：#11。

## Success Criteria

- `make test-unit` 全部通過；伺服器不交出 `account` 與 `limit` 時測試會失敗。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 哪些條件在有資料庫時套用到所有同名的資料夾

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/FolderListingTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift
  - New: (none)
  - Removed: (none)
