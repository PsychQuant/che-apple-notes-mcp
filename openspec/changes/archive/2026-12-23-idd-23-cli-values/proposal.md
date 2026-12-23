## Problem

`--cli` 把輸入轉成工具參數時改了意思：JSON 的 null 變成空字串，所以 `update_note` 的 `body_text: null` 會把備忘錄的內文清空，而 `--cli` 沒有 undo；命令列選項的型別只看打了什麼字，`--folder 007` 變成 `7`，標題 `1.50` 變成 `1.5`。

## Root Cause

`CLIRunner.jsonToValue` 把 `NSNull` 轉成空字串，而 MCP 呼叫裡的 null 是「沒有給」。`CLIRunner.inferValue` 從文字猜型別，沒有看工具的 schema 說這個參數是不是文字。

## Proposed Solution

- JSON 的 null 維持 null，工具因此當作沒有給，和 MCP 呼叫相同。
- schema 宣告為文字的參數，命令列選項照打的字交給工具；其他參數照舊轉換。
- `move_notes_batch` 與 `delete_notes_batch` 的 `ids` 有不是文字的項目時，在寫入任何東西之前拒絕。

## Non-Goals

- JSON 輸入與 MCP 呼叫裡，文字參數收到陣列或物件時的處理（#35）不變。
- 讀不懂的日期（#34）不變。

## Success Criteria

- 每個 Example 都有測試，修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

- `cli-mode`: `--cli` 的輸入怎麼變成工具的參數

### Modified Capabilities

- `note-undo`: 批次工具拒絕不是文字的 id

## Impact

- Affected specs: cli-mode, note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/CLIRunner.swift, Sources/CheAppleNotesMCP/Server.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/CLIRunnerTests.swift
  - Removed: (none)
