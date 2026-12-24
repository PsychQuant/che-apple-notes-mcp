## Problem

第一次實際執行 `make release-signed` 時，Apple 已經回 `Accepted`，`notarize` 卻以「Apple has not notarized」結束（#109）。

## Root Cause

`notarize` 在 `notarytool` 結束後只問這台 Mac 一次。這台 Mac 可能晚幾分鐘才查得到公證；那次大約晚了 3 分 40 秒。為什麼會晚還不知道。

## Proposed Solution

Apple 回 `Accepted` 之後，每 30 秒再問一次，最多 15 分鐘。過了期限仍以錯誤結束，錯誤說 Apple 已經接受，之後可以單獨跑 `pack`。

## Non-Goals

- Apple 沒有接受時不等。
- `pack` 自己的檢查維持只問一次。
- 不改 `sign` 在公證之前執行程式的做法：它是不是原因沒有測試過。

## Success Criteria

- 替身前幾次查不到、之後通過時，步驟成功；一直查不到時在期限後以錯誤結束；Apple 拒絕時立刻結束。測試不真的等。
- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: Apple 接受之後，`notarize` 會再問這台 Mac，有總期限

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: scripts/release.sh, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
