## Problem

`undo` 不再重做較早的刪除時，說明寫「到它的資料夾看」（#82）。備忘錄在兩次刪除之間搬過資料夾時，可能已存在的那一則在較晚那次刪除的資料夾，使用者會找錯地方。另外，這種步驟保留舊標題與內文這件事沒有測試守住。

## Root Cause

所有較早的刪除步驟得到同一句說明，沒有區分自己的資料夾與較晚那次刪除的資料夾。

## Proposed Solution

- 說明指出：可能在較晚那次刪除取走它的那個資料夾。
- 用兩則備忘錄的測試守住：另一則換了新 id 之後，這個步驟仍交出自己的標題與內文。

## Non-Goals

- 寫出資料夾名稱：復原紀錄只有資料夾 id。

## Success Criteria

- 說明的測試修正前失敗、修正後通過；拿掉保留的內容時，第二個測試失敗；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 較早的刪除步驟指出該看哪個資料夾

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/UndoManager.swift, Tests/CheAppleNotesMCPTests/NoteUndoSafetyTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
