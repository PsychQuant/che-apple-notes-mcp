## Problem

規格說 `redo` 的結果和原本的更新相同；只改內文時，標題是 `redo` 之前的那一個（#46）。

## Root Cause

句子沒有考慮 `undo` 與 `redo` 之間在 Notes 裡改了標題。

## Proposed Solution

補上這個例外。讀取測試改成每次都抓得到少了鎖，並使用規格描述的資料。

## Non-Goals

- 修改封存的變更文件。
- 行為不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 沒有給標題時 `redo` 保留當時的標題

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/ReadFailureTests.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStoreReader.swift, Tests/CheAppleNotesMCPTests/NoteTitleTests.swift
  - New: (none)
  - Removed: (none)
