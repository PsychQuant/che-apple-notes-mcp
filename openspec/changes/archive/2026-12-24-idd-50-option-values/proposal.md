## Problem

`--cli create_note --title -v` 印出版本就結束，沒有做出備忘錄（#50）。`--version`、`-v`、`--help`、`-h`、`--setup` 五個字當成選項的值時，永遠到不了工具。

## Root Cause

程式先看整個命令列有沒有這五個字，才看 `--cli`；它不分這個字是選項還是別的選項的值。

## Proposed Solution

- `--cli <工具>` 之後，選項的值屬於工具，不論是什麼文字。
- 這五個字在其他位置照舊由程式自己處理。

## Non-Goals

- 改變這五個選項本身，或 `--cli <工具> --help` 顯示說明的行為。

## Success Criteria

- 新的測試通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `cli-mode`: 選項的值屬於工具，包括程式自己的五個選項

## Impact

- Affected specs: cli-mode
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/main.swift, CHANGELOG.md
  - New: Sources/CheAppleNotesMCP/LaunchMode.swift, Tests/CheAppleNotesMCPTests/LaunchModeTests.swift
  - Removed: (none)
