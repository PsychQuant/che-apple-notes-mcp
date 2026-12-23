## Problem

讀 `NoteStore.sqlite` 時若中途出錯，讀取工具當成「沒有更多資料」。資料庫鎖住或損毀時，回答是空清單、少了內文的備忘錄，或「沒有分享」，看不出是讀取失敗。

## Root Cause

`NotesStoreReader` 只把 `sqlite3_step` 的結果與 `SQLITE_ROW` 比對，「讀完了」與「出錯」都算結束。另外，判斷有沒有隱藏資料夾欄位時用的是連線記得的 schema；別的連線改了 schema 之後，第一次呼叫會選錯查詢。

## Proposed Solution

- 一個共用的函式讀下一列：有列、讀完、其他一律丟出帶錯誤碼與 SQLite 訊息的錯誤。九個讀取的地方都用它。
- 讀內文失敗也是錯誤；`body_decode_error` 只留給讀得到但解不開的內文，以及資料庫不支援內文查詢的情況。
- 問欄位之前先跑一個小查詢，讓 SQLite 看到新的 schema。

## Non-Goals

- 不等待鎖、不自動重試：呼叫的人看到錯誤後可以再試。
- 啟動時開檔失敗就一直走 AppleScript（#40）、重疊的呼叫共用一條連線（#19）、AppleScript 那條路的差異（#11）。

## Success Criteria

- 規格的每個 Example 都有測試，修正前失敗、修正後通過；`make test-unit` 全部通過。
- 用這個分支的 binary 對 macOS 27.4 的資料庫唯讀實測，各讀取工具的筆數與修正前相同，沒有錯誤。

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/ReadFailureTests.swift
  - Removed: (none)
