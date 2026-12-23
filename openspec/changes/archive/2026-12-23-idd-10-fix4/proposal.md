## Problem

第 4 輪 verify 有 2 項要先修、4 項較小的：

- 上一輪把 `--cli` 的 null 改成「沒有給」，影響到所有工具，規格只寫了 `update_note`。
- `undo` 用 AppleScript 的文字比較決定要不要寫回標題。AppleScript 把全形與半形、平假名與片假名、`…` 與三個點當成一樣，所以標題沒有還原，回答卻是成功。
- 讀不到備忘錄的 container 時，新建的 `undo` 被當成「備忘錄不存在」而丟掉。
- 「只差大小寫的 id 算同一則」與「有特殊字元的 id 拒絕」寫得比程式寬；CHANGELOG 有一句太寬。

## Root Cause

1. 為了一個工具改了共用的轉換。
2. 比較的是 AppleScript 認為的「相等」，不是文字本身。
3. 規格的句子寫得比程式做到的多。

## Proposed Solution

- `--cli` 退回原本的行為，規格只承諾 MCP 呼叫裡的 null。
- 標題比較碼位。
- 讀 container 失敗時當作不知道資料夾。
- 規格與 CHANGELOG 的句子縮到程式真的做到的範圍；id 的 scheme 不分大小寫。

## Non-Goals

- `--cli` 對 null 的處理（另開 issue），以及 #13 到 #19、#21、#22。

## Success Criteria

- 規格的每個 Example 都有測試；行為上的修正在修正前失敗、修正後通過。

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/CLIRunner.swift, Sources/CheAppleNotesMCP/Server.swift, Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
