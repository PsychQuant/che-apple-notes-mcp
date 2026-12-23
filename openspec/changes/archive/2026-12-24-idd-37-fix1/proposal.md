## Problem

第一輪驗證的三項：讀不到舊資料庫的 Example 沒有照著測、兩個資料庫都有的帳號會被說成讀不到、兩個工具的說明沒提第二段文字（#37）。

## Root Cause

測試直接呼叫產生文字的函式；帳號名稱沒有和資料庫自己的帳號比對；說明只改了兩個工具。

## Proposed Solution

測試鎖住一個真的資料庫檔案並呼叫 `list_folders`；資料庫已有同名帳號時不說；補上兩個工具的說明。

## Non-Goals

- 以名稱以外的方式比對帳號：兩個資料庫的識別碼不同。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 資料庫也有的帳號不列入

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/OtherAccountsTests.swift
  - New: (none)
  - Removed: (none)
