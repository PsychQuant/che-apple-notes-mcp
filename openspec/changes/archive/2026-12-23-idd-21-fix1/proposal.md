## Problem

第 1 輪 verify 沒有 Blocking，有兩項 MEDIUM 與幾項較小的：

- `move_notes_batch` 搬完一則之後會再讀一次它的 id。搬成功而那次讀取失敗時，已搬走的備忘錄列在 `failed`，也沒有說可能已經搬了。
- 規格寫 `delete_notes_batch` 不會永久刪除備忘錄。沒有「最近刪除」的帳號，刪除就是永久刪除，程式擋不到。
- 只有逾時會說「可能已經做了」，送出寫入之後的其他錯誤不會說。
- README 與工具說明有幾句不準：讀資料夾逾時、`undo` 只留最後 50 筆、呼叫被拒絕時什麼都沒做、回答裡的 id 是哪一種。

## Root Cause

1. 批次改用單筆的搬移 script，那段 script 在搬移之後多一次沒有人用的讀取。
2. 規格的句子寫得比程式做到的多。
3. 判斷「可能已經做了」時只想到逾時。

## Proposed Solution

- 用資料夾名稱搬移的 script 不再於搬移後讀備忘錄。
- 送出寫入之後的錯誤，除了 Notes 說備忘錄或資料夾不存在（-1728），都說可能已經做了。
- 第二條 requirement 改名並縮到程式做到的範圍：已經在「最近刪除」的不刪。工具說明與 README 寫明沒有「最近刪除」的帳號會直接永久刪除。
- 補正 README 與工具說明的句子。

## Non-Goals

- 刪除前只讀資料夾、不讀整份內文：讀不到時會停下，不會遺失備忘錄；與 #24 要的單一 script 一起做。
- 拒絕或標示沒有「最近刪除」的帳號：`delete_note` 也一樣，這張 issue 之前就如此。
- `ids` 裡不是文字的項目（#27）。

## Success Criteria

- 規格的每個 Example 都有測試；行為上的修正在修正前失敗、修正後通過；`make test-unit` 全部通過。
- 用自建的測試備忘錄在 Notes 實測搬移，結果與之前相同。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/BatchStopped.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, Sources/CheAppleNotesMCP/AppleScript/NotesScripting.swift, Tests/CheAppleNotesMCPTests/BatchToolsTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
