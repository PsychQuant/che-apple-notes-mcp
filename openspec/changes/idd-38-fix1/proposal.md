## Problem

沒有資料庫時，`list_notes` 沒給 `folder` 的呼叫現在會列每一個名為 `Notes` 的資料夾，而規格、CHANGELOG 與 README 都沒有寫；CHANGELOG 還說那條路徑也有其他條件與順序（#38 第一輪驗證）。

## Root Cause

腳本改了，文件只從有資料庫的路徑來寫。腳本的測試也只找幾段文字。

## Proposed Solution

寫明沒有資料庫時的行為：讀哪些資料夾、哪些參數有用、大小寫由 Notes 判斷。測試比對整段腳本，並補上沒給 `folder` 的呼叫。

## Non-Goals

- 沒有資料庫時被忽略的條件：#11。

## Success Criteria

- `make test-unit` 全部通過；腳本的迴圈放錯層時測試會失敗。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 沒有資料庫時資料夾名稱代表哪些資料夾

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/NoteScriptBuilderTests.swift, Tests/CheAppleNotesMCPTests/FolderListingTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, CHANGELOG.md, README.md
  - New: (none)
  - Removed: (none)
