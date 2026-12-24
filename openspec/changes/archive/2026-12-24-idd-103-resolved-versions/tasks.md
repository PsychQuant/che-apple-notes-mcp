## 1. Script、檔案與說明

- [x] 1.1 A release SHALL be built with the package versions of the repository：`Package.resolved` 進 repo，發布建置加上 `--force-resolved-versions`，不符時停下並說明。驗證：`ReleaseScriptTests` 與實際執行 `build`（相符與不符各一次）。
- [x] 1.2 README 說明怎麼更新套件版本；CHANGELOG。驗證：照 README 的指令試一次，不提交結果。
