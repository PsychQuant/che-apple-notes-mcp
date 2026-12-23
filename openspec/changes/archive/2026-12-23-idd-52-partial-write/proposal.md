## Problem

`update_note`先寫內文再寫標題，`create_note` 先建立備忘錄再讀它的 id。Notes 在第一步之後失敗時，備忘錄已經改了。#16 之後，-1728 以外的錯誤都會留下一步、帶回舊的標題與內文；-1728（沒有這則備忘錄）仍被當成什麼都沒做，下一次 `undo` 會去復原更早、不相干的操作。

## Root Cause

伺服器只看得到錯誤號碼，分不出 -1728 是第一步之前還是之後來的。只有 script 知道。

## Proposed Solution

- 兩個 script 從第一個改動開始，把 -1728 換成另一個號碼（-2700），原本的號碼留在訊息裡。#16 的規則不變，伺服器的程式也不用改。
- 用真的 script 測 -1712（守住 #16 已經做到的）與 -1728。

## Non-Goals

- `undo` 刪除時重新建立備忘錄的 script（#59）。

## Success Criteria

- 每個新的 Example 都有測試；-1728 的部分修正前失敗、修正後通過，-1712 的部分由 #16 涵蓋、本來就通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: -1728 只有在第一個改動之前才代表什麼都沒做

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, CHANGELOG.md, README.md
  - New: Tests/CheAppleNotesMCPTests/PartialWriteTests.swift
  - Removed: (none)
