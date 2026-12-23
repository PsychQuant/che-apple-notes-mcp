## Problem

經 MCP 呼叫時，應該是數字、開關或清單的參數如果型別不對，會被當成沒有給（#72）。`list_notes` 給 `"limit": "1"` 會回傳全部備忘錄，沒有任何提示。

## Root Cause

各工具只在型別對的時候讀取這些參數，其他情況直接略過；呼叫前的檢查只看文字參數。

## Proposed Solution

- 執行工具之前，依工具自己的 schema 檢查整數、布林與陣列參數；型別不對就回指名那個參數的錯誤，什麼都不做。
- null 仍然算沒有給。

## Non-Goals

- 把文字 `"1"` 轉成數字。
- 檢查 `keywords` 清單裡的每一項（#49）。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `mcp-arguments`: 數字、開關與清單參數的型別不對時拒絕

## Impact

- Affected specs: mcp-arguments
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/WrongTypeTests.swift
  - Removed: (none)
