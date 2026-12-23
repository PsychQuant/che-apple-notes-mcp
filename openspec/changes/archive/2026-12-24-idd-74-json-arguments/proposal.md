## Problem

`--cli` 從標準輸入讀 JSON 時，`arguments` 如果不是物件（例如把物件包在清單裡），工具會照沒有參數執行（#74），回傳全部資料夾的備忘錄，沒有任何提示。

## Root Cause

程式只在 `arguments` 是物件時讀取它，其他情況當成沒有。

## Proposed Solution

- `arguments` 不是物件時回錯誤，說明它必須是物件，工具不執行。
- 沒有 `arguments`、null 與空物件仍然是沒有參數。

## Non-Goals

- 檢查 JSON 裡 `tool` 與 `arguments` 以外的欄位。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `cli-mode`: `arguments` 必須是物件

## Impact

- Affected specs: cli-mode
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/CLIRunner.swift, Tests/CheAppleNotesMCPTests/CLIRunnerTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
