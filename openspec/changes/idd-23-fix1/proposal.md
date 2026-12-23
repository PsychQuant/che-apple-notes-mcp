## Problem

#23 的審查找到規格與程式不一致的兩處：null 的新行為也影響選項值裡的 JSON 與 `search_notes` 的 `keywords`，規格沒寫；文字選項「照打的字交給工具」寫得比程式寬，`-v` 等五個旗標由程式本身先取走。

## Root Cause

規格只寫了標準輸入的 JSON 與 `notes` 項目的欄位，沒有列出 `jsonToValue` 的其他用處。

## Proposed Solution

- 要求改成涵蓋兩種 JSON 輸入，並寫明 `keywords` 裡的 null 會略過；各補一個 Example 與測試。
- 要求寫明五個旗標不會到達工具（#50 追蹤要不要改）。

## Non-Goals

- 程式不改。`-v` 等值的行為由 #50 處理，MCP 呼叫裡的 data URL 由 #48 處理。

## Success Criteria

- 兩個新的 Example 有測試；把 null 換回空字串時它們失敗；`make test-unit` 全部通過。

## Impact

- Affected specs: cli-mode
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/CLIRunnerTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
