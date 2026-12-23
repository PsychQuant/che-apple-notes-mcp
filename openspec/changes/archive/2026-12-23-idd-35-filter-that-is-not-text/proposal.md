## Problem

`list_notes` 的 `folder` 收到陣列或物件時，篩選被丟掉，回答是所有資料夾的備忘錄（#35）。規格也沒有寫：同時給 `folder_id` 時不看 `folder`。

## Root Cause

與 #54 同一個：handler 用 `stringValue` 讀文字，陣列與物件在那裡是 `nil`。#54 已在呼叫進到 handler 之前指名拒絕；這裡缺的是 `list_notes` 的篩選自己的測試與規格文字。

## Proposed Solution

- 規格寫明：`folder`、`folder_id`、`account` 不是文字時要拒絕，不得回一份沒有篩選的清單；給了 `folder_id` 時不看 `folder`。
- 兩件事各有 Example 與測試，用自己做的資料庫。

## Non-Goals

- 沒有 `NoteStore.sqlite` 時的行為（#11）。
- 好幾個資料夾同名（#38）。

## Success Criteria

- 拿掉 #54 的檢查時，新的測試會失敗；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: `folder` 不是文字，以及與 `folder_id` 一起給

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/FolderListingTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
