## Problem

`apple-notes-sharing-metadata` 的情境說，只要 SQLite 不可用，`get_share_metadata` 就回 Full Disk Access 的訊息。這與「只有缺權限才這樣」矛盾，程式與測試照後者（#40 第二輪驗證）。

## Root Cause

上一次修正只搜尋了「readable store」，這一句的用詞是「SQLite reader is unavailable」。

## Proposed Solution

這個 requirement 改成缺權限，並指向其他失敗的規則。這次把所有規格裡提到讀不到、不可用與 Full Disk Access 的句子都讀過，沒有別的矛盾。另外把一個 Example 引用的錯誤訊息補成整句。

## Non-Goals

- 程式的行為不變。

## Success Criteria

- 規格沒有兩句互相矛盾；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `apple-notes-sharing-metadata`: 缺權限時的回答
- `notes-store-reading`: 一個 Example 引用整句錯誤訊息

## Impact

- Affected specs: apple-notes-sharing-metadata, notes-store-reading
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/ServerHandlerTests.swift
  - New: (none)
  - Removed: (none)
