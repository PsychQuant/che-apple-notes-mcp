## Problem

`list_notes` 的日期篩選讀不懂時被安靜丟掉，回答是所有日期的備忘錄；只有日期沒有時間的寫法也一樣（#34）。

## Root Cause

`parseISODate` 對讀不懂的文字回 `nil`，`handleListNotes` 把 `nil` 當成沒有篩選。

## Proposed Solution

- 給了而讀不懂的日期，指名拒絕，錯誤裡寫出正確的寫法。
- 四個參數的說明寫明要有時間與時區。

## Non-Goals

- 接受只有日期的寫法：那要替呼叫的人決定時區，以及「之前」算不算那一天。
- 沒有 `NoteStore.sqlite` 時套用日期篩選（#11）。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 讀不懂的日期篩選要拒絕

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/DateFilterTests.swift
  - Removed: (none)
