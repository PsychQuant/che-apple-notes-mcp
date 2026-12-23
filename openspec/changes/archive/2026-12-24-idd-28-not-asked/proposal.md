## Problem

macOS 不准這支程式問 Notes、Notes 沒有在執行、或腳本編譯不過時，錯誤仍說「可能已經做了」（#28）。

## Root Cause

`mayHaveBeenDone` 把 -1728 以外的每個錯誤都當成不確定。

## Proposed Solution

一份封閉的清單：-1728、-1743、-600 與編譯不過，表示什麼都沒做。同一份清單用在腳本裡：第一次寫入之後才出現這些號碼時，換成另一個錯誤，照舊算不確定。

## Non-Goals

- `move_note` 之後換了 id 的備忘錄（issue 第 5 點，選做）。
- -609：Notes 可能正在做的時候斷線，照舊算不確定。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 哪些錯誤表示什麼都沒做

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Tests/CheAppleNotesMCPTests/BatchToolsTests.swift, Tests/CheAppleNotesMCPTests/UnknownOutcomeTests.swift, Tests/CheAppleNotesMCPTests/PartialWriteTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
