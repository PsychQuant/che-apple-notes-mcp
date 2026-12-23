## Problem

macOS 27.4 的 Notes 資料庫沒有 `ZISHIDDENNOTECONTAINER` 這個欄位。`list_folders` 一律失敗，`list_notes` 帶 `folder` 時也失敗，兩者都只回 `no such column: f.ZISHIDDENNOTECONTAINER`。

## Root Cause

列出資料夾的查詢直接點名這個欄位。SQLite 只要遇到一個不認得的欄位就拒絕整句。讀取端開得起來，所以也不會退回 AppleScript。

## Proposed Solution

- 讀取端先問 SQLite 這個欄位在不在。在，查詢與原本相同；不在，那一格以 `NULL` 代替，其餘不變。
- 沒有這個欄位的資料庫，每個資料夾的 `is_hidden` 都是 `false`。

## Non-Goals

- 退回 AppleScript 時的差異（#11）、SQLite 連線沒有鎖（#19）、`list_folders` 的 id（#22）。
- 清單裡有已刪除的資料夾（#30）、資料夾名稱不存在時回全部備忘錄（#31）。

## Success Criteria

- 規格的每個 Example 都有測試；沒有欄位的三個在修正前失敗、修正後通過；`make test-unit` 全部通過。
- 用這個分支的 binary 對 macOS 27.4 的資料庫唯讀實測，兩個工具都有結果。

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/SQLQueries.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/FolderListingTests.swift
  - Removed: (none)
