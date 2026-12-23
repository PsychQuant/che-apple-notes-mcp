## Problem

#52 的第一輪審查找到四件事：

- 更新的 script 把第一個寫入本身也算成「已經改了一部分」。Notes 以 -1728 拒絕它時什麼都沒改，卻回報可能已經改了、留下一步，和 Example「nothing to write to」相反；`undo` 用同一個 script，會停在同一步。
- 那個 Example 的測試不跑 script，所以看不到。
- 批次、`redo` 的 Scenario 與 README 仍說 -1728 一律代表沒有做。
- 「A failed undo」新加的句子也涵蓋了重新建立被刪除的備忘錄，那裡照字面做會多做一份。

## Root Cause

`try` 從第一個寫入之前開始，而不是從它完成之後。

## Proposed Solution

- 第一個寫入留在 `try` 之外，之後的步驟才換掉 -1728。
- 用真的 script 測「nothing to write to」，以及 `undo` 的第一個寫入被拒絕。
- 規格與 README 的其他幾處加上「第一個改動之前」；`undo` 的句子只說 `update_note` 的復原。

## Non-Goals

- 重新建立備忘錄、與 `undo` 搬移的 script（#59）。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: -1728 的例外在每一處都只算第一個改動之前

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Tests/CheAppleNotesMCPTests/PartialWriteTests.swift, README.md
  - New: (none)
  - Removed: (none)
