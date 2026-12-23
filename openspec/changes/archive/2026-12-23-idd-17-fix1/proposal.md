## Problem

#17 的第一輪審查找到：`redo` 換掉內文之前讀不到備忘錄，或備忘錄已被鎖定時，仍然寫入。復原紀錄裡更早讀到的舊內容也跟著丟掉，之後的 `undo` 既不恢復、也不帶回它。

## Root Cause

`redo` 沿用第一次寫入的規則：讀不到也寫。第一次寫入是使用者要的改動，不能因為讀不到就不做；`redo` 只是把復原過的事再做一次，不做不會遺失任何東西。

## Proposed Solution

- `redo` 只在讀得到 `undo` 需要的狀態時寫入。讀取出錯就回傳錯誤；資料夾或鎖定的內文沒有給，就回答 `redone: false` 與原因。兩種情況都不改備忘錄。
- 刪除的 `redo` 原本就這樣，三種 `redo` 因此共用一條規則。
- 做了的 `redo` 一定可以復原，所以回答不再有 `undo_available`。

## Non-Goals

- 第一次寫入讀不到時照樣寫入，不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；#18 的測試不改也通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: `redo` 讀不到 `undo` 需要的狀態時不寫入

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Tests/CheAppleNotesMCPTests/RedoTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
