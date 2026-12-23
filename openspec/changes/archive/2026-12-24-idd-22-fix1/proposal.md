## Problem

資料庫沒有自己的 UUID、又有兩個資料夾有同一個 id 時，資料夾工具沒有拒絕，把 id 交給了 Notes（#22 第一輪驗證）。另有一個規格情境與 CHANGELOG 的一句話寫得太寬。

## Root Cause

「沒有 UUID 就原樣交出」的判斷排在「有幾個資料夾」之前。

## Proposed Solution

先數資料夾，再看有沒有 UUID。沒有 UUID 時，錯誤只列出帳號。`apple-notes-sharing-workflow` 的情境與 CHANGELOG 寫明是哪一種 id。

## Non-Goals

- `delete_folder` 不看子資料夾：#89。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 沒有 UUID 的資料庫裡，兩個資料夾同 id 也拒絕
- `apple-notes-sharing-workflow`: `folder not found` 用在哪些 id

## Impact

- Affected specs: notes-store-reading, apple-notes-sharing-workflow
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Notes/NoteReference.swift, Tests/CheAppleNotesMCPTests/FolderIDTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
