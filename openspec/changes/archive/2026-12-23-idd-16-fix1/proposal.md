## Problem

#16 的第一輪審查找到五件事，其餘的寫在該 issue 的 verify 報告：

- 刪除已經在 Recently Deleted 的備忘錄、或 Notes 沒說在哪個資料夾時，錯誤與 `undo` 都沒有帶回已經讀到的標題與內文。這正是備忘錄會永久消失的情況。
- `redo` 結果不明時，帶回的是第一次寫入之前的內容，不是 `redo` 之前的；中間的修改沒有出現在任何地方。
- 結果不明的寫入會清空 redo 歷史，規格沒有寫。
- 鎖定的備忘錄改完標題後被移除，`undo` 的回答多了 `captured_title`，規格沒有寫。
- `redo` 刪除與搬移、`delete_note` 帶回的內容沒有測試守住。

## Root Cause

寫入前讀到的內容只存在「可以復原的操作」裡：不能復原時，內容跟著丟掉；`redo` 時，操作裡的內容是第一次寫入之前的。

## Proposed Solution

- 寫入前讀到的內容與復原用的操作分開；錯誤與結果不明的那一步一律帶寫入前那一刻讀到的內容，`redo` 也先讀一次。
- `undo` 一次成功寫入的回答回到原本的樣子。
- 規格寫明 redo 歷史會清空、macOS 拒絕的請求（-1743）也算結果不明，並去掉與 -1728 的矛盾。
- `--cli` 的 `move_note` 不再多讀一次備忘錄。

## Non-Goals

- `redo` 之後的 `undo` 蓋掉中間的修改（#17）。
- 內文寫完之後才以 -1728 結束的更新（#52）。

## Success Criteria

- 新的 Example 都有測試，修正前失敗、修正後通過（「nothing left to redo」與 `redo` 搬移的行為原本就在，由測試守住）；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 結果不明的寫入一律帶回寫入前那一刻的內容，並寫明 redo 歷史

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Sources/CheAppleNotesMCP/Notes/NoteSnapshot.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, Tests/CheAppleNotesMCPTests/UnknownOutcomeTests.swift, README.md
  - New: (none)
  - Removed: (none)
