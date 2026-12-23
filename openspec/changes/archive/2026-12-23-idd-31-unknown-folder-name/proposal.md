## Problem

`list_notes` 帶的 `folder` 沒有對應的資料夾時，回答是所有資料夾的備忘錄，而且沒有任何提示。打錯一個字，拿到的清單看起來就像那個資料夾的內容；接著拿去搬移或刪除，動到的是別的備忘錄。

## Root Cause

`handleListNotes` 先用名稱找資料夾，找到才設篩選條件。找不到時條件留空，查詢就沒有篩選。

## Proposed Solution

- 找不到時回錯誤，寫出資料夾的名稱；有帶 `account` 時也寫出帳號。
- 不回空清單：空清單看起來像資料夾存在、只是沒有備忘錄。沒有完整磁碟取用權限時走的 AppleScript 本來就回錯誤，兩條路一致。

## Non-Goals

- 哪些資料夾算存在（#30）、讀到一半失敗（#33）、AppleScript 那條路的差異（#11）、看不懂的日期（#34）。
- `folder_id` 對不到資料夾時，照舊是空清單。

## Success Criteria

- 規格的每個 Example 都有測試，修正前失敗、修正後通過；`make test-unit` 全部通過。
- 用這個分支的 binary 對 macOS 27.4 的資料庫唯讀實測，不存在的名稱得到錯誤。

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/FolderListingTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
