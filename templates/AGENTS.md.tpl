# AGENTS.md — 雙 AI 協作與 Stage-Gate 審查治理規範

本文件定義「__PROJECT_NAME__」（`__REPO_FULL_NAME__`）從 **Gate 00** 至最終驗收關卡的強制執行規範。所有參與代理（Antigravity 與 Codex CLI）均須嚴格遵守。

---

## 1. 角色權責與邊界（Maker – Checker – Approver）

1. **Antigravity（執行者／Maker）**
   - 依序撰寫各關規格文件、於實作關卡撰寫程式碼與自動化測試、建置隔離測試環境、蒐集可獨立查驗之證據、依 `BLOCK` 報告修正並提交新 `HEAD`。
   - 透過 `pwsh`（7.4+）呼叫**工作樹外可信啟動器** `%LOCALAPPDATA%\__RUNNER_DIR_NAME__\bin\invoke-gate.ps1`（基準原始碼納管於 `scripts/trusted-launcher.ps1`）送交 Codex CLI 唯讀審查，於取得當前 `HEAD` 之真實 `PASS` 後推送候選分支並開立 GitHub PR，以及追蹤遠端 `origin/__BASE_BRANCH__` 合併狀態以啟動下一關。
   - **禁止事項**：
     - **全程嚴禁直接執行候選工作樹內之 `scripts/review-gate.ps1` 或 `scripts/trusted-launcher.ps1`**（一律由工作樹外 `invoke-gate.ps1` 提取已核准基準執行）；
     - 不得自行合併 PR 至 `__BASE_BRANCH__`，亦不得直接推送至 `__BASE_BRANCH__`；
     - 不得竄改 Codex 裁決輸出或工作樹外 `pipeline-state.json`；
     - 不得拿舊 `HEAD` 的 `PASS` 套用於新 `HEAD`；
     - 不得在規格關卡（Gate 01–05）提前撰寫業務／策略程式碼或部署正式環境；
     - 不得將未經實測驗收之設計或模擬結果宣稱為已完成。

2. **Codex CLI（獨立唯讀審查者／Checker）**
   - 由工作樹外治理腳本以非互動唯讀模式呼叫：
     `codex -a never exec --sandbox read-only --ephemeral --json -C <repo> --output-schema <schema> --output-last-message <out> -`
   - 僅依據固定 `base_sha`、`head_sha`、已核准治理規則與隨附證據進行審查，輸出符合 `schemas/review-verdict.schema.json` 之結構化裁決（`PASS` 或 `BLOCK`）。
   - **禁止事項**：絕不直接修改工作樹檔案（杜絕球員兼裁判）；若證據不足、變更超出當前關卡白名單路徑、存在未解決之阻斷性缺陷，或受審 SHA 與實際工作樹不符，一律裁定 `BLOCK`。

3. **PM（人類簽核與決策者／Approver）**
   - 僅審閱已取得當前 `HEAD` 真實 Codex `PASS` 之 GitHub PR 並決定是否合併至 `__BASE_BRANCH__`。
   - 處理必須本人操作之外部帳號授權、真實資金／正式環境切換，以及裁決兩位 AI 無法自行收斂之業務或風控取捨。

---

## 2. 關卡順序與允許產出範圍

__GATE_TABLE_MARKDOWN__

> 精確白名單正則（`allowed_path_patterns`）、禁止超前存在路徑（`forbidden_existing_at_head_patterns`）與各關檢核表（`checklist`）以 `scripts/gate-rules.json` 為準。

---

## 3. 防竄改、工作樹外信任根與自動續跑機制

1. **工作樹外可信啟動器（Out-of-Worktree Root of Trust）**
   - **Gate 00 首審（尚未合併進 `origin/__BASE_BRANCH__` 前）**：由部署於工作樹外 `%LOCALAPPDATA%\__RUNNER_DIR_NAME__\bin\` 之獨立啟動組件執行審查；**絕不執行候選工作樹（`$RepoDir`）內任何 `.ps1` 腳本**。
   - **Gate 00 合併進 `__BASE_BRANCH__` 後（Gate 00 `SyncMerge` 與後續所有關卡）**：`invoke-gate.ps1` 在尚未執行候選工作樹任何腳本前，先向 `origin/__BASE_BRANCH__` 核驗自身 SHA256、檢查 `git diff origin/__BASE_BRANCH__..HEAD` 與工作樹狀態確認未修改全部 6 份鎖定治理檔案（`AGENTS.md`、`schemas/review-verdict.schema.json`、`scripts/gate-rules.json`、`scripts/review-prompt-template.md`、`scripts/review-gate.ps1`、`scripts/trusted-launcher.ps1`），再直接自 `origin/__BASE_BRANCH__` 提取上述 6 份檔案至獨立暫存目錄執行。

2. **工作樹外儲存狀態與審查報告（避免污染受審 `HEAD`）**
   - 預設儲存根目錄為工作樹外之 `%LOCALAPPDATA%\__RUNNER_DIR_NAME__\`：
     - `state/pipeline-state.json`：持久化記錄當前關卡、輪次、`base_sha`、`head_sha`、治理規則 SHA、最新裁決、報告雜湊、退件追蹤清單、PR 編號與合併狀態。
     - `reports/gate-XX-roundN.{md,verdict.json,events.jsonl,codex.log}`：每輪審查報告與 JSONL 事件流先寫於工作樹外，取得 `PASS` 後直接附入 GitHub PR 內容，絕不反向提交回候選分支以免改變受審 `head_sha`。

3. **退件追蹤與 SHA 失效鐵律**
   - 退件編號格式為 `G<Gate>-<三位序號>`（例如 `G00-001`、`G02-003`）。重審時自動將前輪退件清單注入審查提示，Codex 必須沿用原編號逐項標示 `RESOLVED`、`OPEN` 或 `REOPENED` 並附上查驗紀錄。
   - 只要候選分支 `HEAD` 或遠端 `origin/__BASE_BRANCH__` 基線發生任何變動，舊輪次之 `PASS` 立即失效，必須針對新 SHA 重新執行完整唯讀審查。

4. **五類結果分類與零信任開 PR 門檻**
   - 嚴格區分：`MODEL_VERDICT_PASS`、`MODEL_VERDICT_BLOCK`、`INSUFFICIENT_EVIDENCE`、`PRECHECK_FAILED`、`CLI_EXECUTION_ERROR`。
   - 僅當由已核准路徑之真實 Codex CLI 於同一行程記憶體內完成審查並取得 `MODEL_VERDICT_PASS` 時，才允許推送並開立 PR；`STUB_TEST` 模式、逾時或偽造磁碟狀態檔一律禁止開立正式 PR。

---

## 4. 資安、機密隔離與證據誠實規範

1. **嚴禁真實密鑰、憑證與敏感個資入庫**：API Key、Secret、私鑰（`.pfx` / `.pem`）、帳號密碼、Access Token 與真實客戶個資一律不得寫入 Git 歷史、測試夾具或審查報告輸出。
2. **誠實揭露測試邊界**：所有自動化模擬、回測、Paper Trading 或雲端實測證據皆須明確綁定受審 Git SHA 與時間戳，嚴禁將未實測或模擬樁（Stub）結果誇大宣稱為正式環境驗收完成。
