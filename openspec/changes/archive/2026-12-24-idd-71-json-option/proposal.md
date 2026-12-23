## Problem

文字參數的規則漏寫 `--cli` 選項裡的 JSON，測試的清單又來自受測的程式（#71）。

## Root Cause

測試與檢查用同一個函式取得清單，漏一個參數兩邊一起漏。

## Proposed Solution

規格與 CHANGELOG 補上選項裡的 JSON；測試自己寫明每個工具的文字參數。

## Non-Goals

- 行為不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `mcp-arguments`: 寫明選項裡的 JSON

## Impact

- Affected specs: mcp-arguments
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/NotTextTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
