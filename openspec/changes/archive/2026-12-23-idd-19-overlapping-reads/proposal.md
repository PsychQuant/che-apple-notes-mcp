## Problem

兩個讀取呼叫同時到達時，伺服器行程可能停在 SQLite 裡面，記憶體裡的 undo 歷史也一起消失。用測試資料庫重疊呼叫 `get_note`，三次都讓行程停掉。

## Root Cause

`NotesStoreReader` 只有一個 SQLite 連線，用 `SQLITE_OPEN_NOMUTEX` 開啟，也就是由呼叫端保證同一時間只有一個執行緒使用它。MCP library 讓每個請求各在一個 task 裡執行，而讀取工具沒有輪流使用連線的機制。

## Proposed Solution

- 在 `NotesStoreReader` 加一把鎖，每個使用連線的函式從開始到結束都持有它。一個讀取失敗時，它的錯誤訊息也在同一輪裡取得。

## Non-Goals

- 不改用 `SQLITE_OPEN_FULLMUTEX`：它只讓單一個 SQLite 函式呼叫輪流。實測時，失敗的讀取會拿到別的呼叫留下的訊息（`code 11: not an error`），#33 的錯誤回報因此失準。
- 不為每個呼叫各開一個連線，也不讓讀取平行。

## Success Criteria

- 新的 Example 有測試，修正前失敗、修正後通過；`make test-unit` 全部通過。

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, Tests/CheAppleNotesMCPTests/ReadFailureTests.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/OverlappingReadTests.swift
  - Removed: (none)
