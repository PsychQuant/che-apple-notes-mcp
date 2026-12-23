## Problem

#13 的審查找到規格前後不一致：只給內文的更新現在不改標題，而 `undo` 仍會寫回舊標題，但 `note-undo` 說 `undo` 不寫那次呼叫沒有改的部分。

## Root Cause

`undo` 一直把標題和內文一起寫回，因為寫回內文會讓 Notes 改掉標題。規格沒有寫這個例外；以前只給內文的更新真的會改掉標題，所以沒有矛盾。

## Proposed Solution

- 規格寫明：更新給了內文時，標題算是內文的一部分，`undo` 會一起寫回，之後才改的標題也一樣。補一個 Example 與測試。README 同樣寫明。
- 使用者文件補上：空字串的標題會讓備忘錄沒有標題；在 Notes 裡空白建立的備忘錄，只給內文時會留著預設標題。

## Non-Goals

- `undo` 的程式不改。改成不寫標題的話，`undo` 寫完內文後失敗、再試一次時，會把內文第一行當成原本的標題。
- 更新寫到一半失敗時的回報與 undo 紀錄由 #52 處理。

## Success Criteria

- 新的 Example 有測試；讓 `undo` 不寫標題時它會失敗；`make test-unit` 全部通過。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/NoteUndoTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, README.md, CHANGELOG.md, mcpb/manifest.json
  - New: (none)
  - Removed: (none)
