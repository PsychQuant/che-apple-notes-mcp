## Problem

規格把有資料庫與沒有資料庫的行為寫在同一段，有一句只靠「then」說它是哪一種（#38 第三輪驗證）。README 與 CHANGELOG 沒有說 `shared` 在沒有 Full Disk Access 時是錯誤，`folder` 的參數說明沒有說 `folder_id` 優先。

## Root Cause

前兩次修正都在同一段裡加句子，沒有把兩種情況分開。

## Proposed Solution

規格分成兩部分，各自寫明條件。另外三處各補一句。程式的行為不變。

## Non-Goals

- 沒有資料庫時被忽略的條件：#11。

## Success Criteria

- 每一句都寫明它在哪一種情況成立；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 資料夾名稱的規則分成有資料庫與沒有資料庫兩部分

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, CHANGELOG.md, README.md
  - New: (none)
  - Removed: (none)
