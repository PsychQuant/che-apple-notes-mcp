## Problem

第 1 輪驗證發現：寫入工具收到 v0.2.0 以前格式的 id 時，會先在資料庫裡找那張備忘錄。這次讀取失敗時錯誤被丟掉，id 原樣交給 Notes，回答是「沒有這張備忘錄」。批次工具因此先改了前面的備忘錄，才停在這一張。

## Root Cause

`NoteIDResolver.resolve` 用 `try?` 讀資料庫，把「讀取失敗」與「讀到了，但沒有這張」當成同一件事。

## Proposed Solution

- 讀取失敗時丟出錯誤；只有讀得到而找不到時，才把 id 原樣交給 Notes。
- 規格的 requirement 寫明 id 的查詢也算讀取，失敗時什麼都不交給 Notes。

## Non-Goals

- id 本身的格式與接受範圍不變。

## Success Criteria

- 新的 Example 有測試，修正前失敗、修正後通過；`make test-unit` 全部通過。

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Tests/CheAppleNotesMCPTests/ReadFailureTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
