## Problem

#35 的第一輪審查：`folder` 與 `folder_id` 併用的 Example 與測試，在兩個篩選都被丟掉時仍通過。新的規格句「給了 `folder_id` 就不看 `folder`」比程式寬：沒有 store 時不成立，而且 `folder` 不是文字時仍會被拒絕。

## Root Cause

測試資料庫只有一則備忘錄，就在 `folder_id` 指的資料夾裡，所以「照 id 篩選」與「沒有篩選」的答案相同。規格句寫的時候只看了讀得到 store 的那條路徑。

## Proposed Solution

- Example 加一組：`folder_id` 指沒有備忘錄的資料夾、`folder` 是有備忘錄的那個，答案是空的。
- 規格句與 Scenario 限定為讀得到 store 時，而且只說文字的 `folder` 不用來找資料夾。

## Non-Goals

- 改變程式。
- 沒有 store 時的 `folder_id`（#11）。

## Success Criteria

- 兩個參數都給時把篩選丟掉，測試會失敗；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: `folder` 與 `folder_id` 併用時的說法

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/FolderListingTests.swift
  - New: (none)
  - Removed: (none)
