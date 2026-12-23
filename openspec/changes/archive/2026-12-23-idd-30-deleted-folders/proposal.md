## Problem

`list_folders` 也回傳已經刪除的資料夾。`list_notes` 帶 `folder` 時，用名稱取第一列；那一列若是已刪除的資料夾，還在的同名資料夾裡的備忘錄就找不到，回答是空清單。

## Root Cause

Notes 刪除資料夾後留著那一列，只設 `ZMARKEDFORDELETION`。讀備忘錄的查詢會排除這種列，讀資料夾的查詢沒有。

## Proposed Solution

- 讀資料夾的查詢加上與備忘錄相同的條件：`ZMARKEDFORDELETION` 是空的或 0 才算。有沒有隱藏資料夾的欄位，兩種查詢都加。
- `list_folders`（含 `shared`）與 `list_notes` 的 `folder` 共用這個查詢，一起修好。

## Non-Goals

- 不在這個資料庫裡的帳號（#37）、幾個還在的資料夾同名（#38）、讀到一半失敗（#33）、資料夾 id 的格式（#22）、AppleScript 那條路的差異（#11）。
- 「最近刪除」是還在的資料夾，Notes 會顯示，所以留在清單裡。

## Success Criteria

- 規格的每個 Example 都有測試，修正前失敗、修正後通過；`make test-unit` 全部通過。
- 用這個分支的 binary 對 macOS 27.4 的資料庫唯讀實測，`list_folders` 的筆數與 Notes 回報的同一個帳號相同，每個資料夾用名稱都查得到自己的備忘錄。

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/SQLQueries.swift, Tests/CheAppleNotesMCPTests/FolderListingTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
