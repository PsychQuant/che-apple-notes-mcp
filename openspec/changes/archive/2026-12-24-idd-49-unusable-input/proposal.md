## Problem

`--cli` 有些輸入工具用不到，卻不說（#49）：`create_note --title My note` 做出標題是 `My` 的備忘錄；打錯的參數名稱（`--limt 5`）被忽略；`search_notes` 的 `keywords` 裡有物件或清單時會略過那一項，經 MCP 也一樣。

## Root Cause

讀選項時跳過不是 `--` 開頭的字，沒有拿選項名稱對照工具的參數；`keywords` 只取能變成文字的項目。

## Proposed Solution

- 不屬於任何選項的字、工具沒有的參數名稱、沒有工具名稱卻帶選項的 JSON 呼叫，都回指名的錯誤，什麼都不做。
- `keywords` 裡不是文字的項目回指名的錯誤；null 仍然略過。
- 型別不對的值（`--limit abc`）由 #72 的檢查拒絕，這裡補 Example 與測試。

## Non-Goals

- 經 MCP 呼叫時，工具沒有的參數名稱。
- 同一個選項給兩次。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `cli-mode`: 工具用不到的輸入要拒絕
- `mcp-arguments`: `keywords` 裡不是文字的項目要拒絕

## Impact

- Affected specs: cli-mode, mcp-arguments
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/CLIRunner.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/CLIRunnerTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
