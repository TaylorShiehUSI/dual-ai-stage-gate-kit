# Dual-AI Stage-Gate Governance Kit（Antigravity × Codex CLI × Git/GitHub）

> **線上互動式簡報與架構圖（GitHub Pages）**：https://taylorshiehusi.github.io/dual-ai-stage-gate-kit/
> **實證來源儲存庫**：[`TaylorShiehUSI/hiking-club`](https://github.com/TaylorShiehUSI/hiking-club)（Gate 00 ～ Gate 07 全流程交付，**10 張合併 PR、53 輪審查、59+1 項阻斷退件 100% 於合併前攔截**）

本儲存庫將「雲嘉五連峰登山社活動網頁與 LINE 報名對帳系統」實戰淬鍊出的 **Maker（Antigravity）× Checker（Codex CLI 唯讀沙盒）× Approver（人類 PM GitHub PR 簽核）** 工程治理框架完整抽離業務邏輯，封裝為**任何新專案皆可 30 秒一鍵初始化**的通用治理套件，並內建**通用軟體工程（`general`）**與**微台指／量化程式交易（`quant-trading`）**雙預設模板。

---

## 一、核心設計亮點

1. **三方物理權責分離（杜絕球員兼裁判）**
   - **Antigravity（Maker）**：撰寫規格、實作程式、建置測試與蒐集脫敏證據；無權直接執行工作樹內審查腳本，亦無權自行合併 PR 至 `main`。
   - **Codex CLI（Checker）**：以 `codex -a never exec --sandbox read-only --ephemeral --json --output-schema` 非互動唯讀模式審查 `git diff`，強制跨輪追蹤 `GXX-NNN` 退件編號直到全數 `RESOLVED`。
   - **人類 PM（Approver）**：僅審閱已取得真實 Codex `PASS` 的 GitHub PR 並簽核 Merge，以及裁決業務與風控取捨。
2. **工作樹外信任根（Out-of-Worktree Root of Trust）**
   - 可信啟動器部署於 Git 工作樹外的 `%LOCALAPPDATA%\<project-slug>-gate-runner\bin\invoke-gate.ps1`。
   - 執行前自動向 `origin/main` 校驗自身與全部 6 份治理檔案之 SHA-256；候選分支一旦修改任何治理檔案，**在未載入任何候選腳本前即以 Exit `2` 阻斷**。
3. **工作樹外報告與四產物 JSONL 防偽校驗**
   - 審查狀態與報告存於工作樹外（避免提交報告改變受審 `HEAD SHA`）。
   - 僅當同一行程記憶體確認真實 Codex JSONL 事件流（非空 `thread_id`、`input/output_tokens > 0`、SHA 吻合）為 `MODEL_VERDICT_PASS` 時，才允許推送並呼叫 `gh pr create`，最後反查遠端 PR `headRefOid`。

---

## 二、儲存庫檔案結構

```text
dual-ai-stage-gate-kit/
├── index.html                                  # 互動式簡報與架構圖網頁（GitHub Pages 首頁）
├── README.md                                   # 快速啟動指南與專案總覽
├── init-stage-gate.ps1                         # 一鍵初始化腳本（PowerShell 7.4+）
├── templates/
│   ├── AGENTS.md.tpl                           # 雙 AI 角色權責、防竄改與零密鑰規範模板
│   ├── review-verdict.schema.json.tpl          # Codex CLI 結構化裁決 JSON Schema
│   ├── review-prompt-template.md.tpl           # 跨輪退件編號延續審查提示詞
│   ├── gate-rules.general.json.tpl             # 通用軟體／Web／API 工程預設關卡（Gate 00-07）
│   ├── gate-rules.quant-trading.json.tpl       # 微台指（TMF）／量化程式交易專屬關卡（Gate 00-07）
│   ├── trusted-launcher.ps1.tpl                # 工作樹外可信啟動器（Root of Trust）
│   └── review-gate.ps1.tpl                     # 前置白名單檢查、JSONL 防偽校驗、開 PR 與 SyncMerge 引擎
├── docs/
│   └── case-study-hiking-club-to-tmf-quant.md  # 深度實戰案例：PR #1-#10 復盤與微台指程式交易套用藍圖
└── tests/
    └── smoke-test.ps1                          # 隔離沙盒防弊自檢腳本（5 項核心安全斷言）
```

---

## 三、30 秒一鍵初始化新專案

### 場景 A：啟動「微台指（TMF）程式交易研究與自動風控系統」（`-Preset quant-trading`）

針對量化交易最常見的**未來函數（Look-Ahead Bias）**、**台指結算換月跳空失真**、**全樣本調參過擬合**、**缺乏單日虧損熔斷（Kill-Switch）**與**券商 API 憑證外洩**五大風險，`quant-trading` 模板已預設好 Gate 00～07 嚴格檢核表：

```powershell
# 1. 下載本套件並一鍵初始化微台指專案與工作樹外信任根
git clone https://github.com/TaylorShiehUSI/dual-ai-stage-gate-kit.git
cd dual-ai-stage-gate-kit

pwsh -NoProfile -File .\init-stage-gate.ps1 `
  -TargetRepoDir "C:\Projects\tmf-quant" `
  -ProjectName "微台指（TMF）程式交易研究與自動風控系統" `
  -ProjectSlug "tmf-quant" `
  -RepoFullName "<YourGitHubUser>/tmf-quant" `
  -Preset "quant-trading" `
  -InitGitAndCheckoutGate00 `
  -Force

# 2. 建立 GitHub 私密儲存庫並推送 main 基線（量化策略務必使用 --private）
cd "C:\Projects\tmf-quant"
gh repo create <YourGitHubUser>/tmf-quant --private --source=. --remote=origin
git push -u origin main

# 3. 提交 Gate 00 並呼叫【工作樹外可信啟動器】執行真實 Codex 唯讀審查 + 開立 PR #1
git add .
git commit -m "chore(gate-00): bootstrap dual-AI stage-gate governance for TMF quant trading"
pwsh -NoProfile -File "$env:LOCALAPPDATA\tmf-quant-gate-runner\bin\invoke-gate.ps1" `
  -Action ReviewAndOpenPR -Gate 00
```

### 場景 B：啟動一般 Web / App / 後端系統（`-Preset general`）

```powershell
pwsh -NoProfile -File .\init-stage-gate.ps1 `
  -TargetRepoDir "C:\Projects\my-service" `
  -ProjectName "雲端業務服務系統" `
  -ProjectSlug "my-service" `
  -RepoFullName "<YourGitHubUser>/my-service" `
  -Preset "general" `
  -InitGitAndCheckoutGate00 `
  -Force
```

---

## 四、執行內建隔離防弊煙霧測試

```powershell
pwsh -NoProfile -File .\tests\smoke-test.ps1
```

---

## 五、對標業界最佳實踐：架構優勢與 v2.0 六大演進建議

與市面上常見僅依賴單一 `.cursorrules` / `CLAUDE.md`（由同一個 Agent 自寫自測）的做法相比，本架構已率先落實**跨廠商異質模型對抗審查（Google Antigravity × OpenAI Codex）**與**工作樹外信任根 + Git SHA 強綁定**兩大核心防線。對照業界前沿 Agentic DevOps 與量化機構研發標準，後續可依投資報酬率推進以下 **6 項 v2.0 強化方向**（完整分析詳見 [`docs/case-study-hiking-club-to-tmf-quant.md` §六](docs/case-study-hiking-club-to-tmf-quant.md)）：

| 優先序 | 演進方向 | 現況痛點／邊界 | v2.0 具體落地做法 |
| :---: | :--- | :--- | :--- |
| **P1** | **確定性靜態守門員前置**<br>*(Deterministic First, LLM Second)* | 測試未過或含高風險語法的提交仍會啟動 2～4 分鐘的 Codex 推理，消耗時間與 Token。 | 於 `Test-GatePrechecks` 先串接毫秒級檢查：`gitleaks` 密鑰硬掃描、`pytest` / `npm test` 必綠、量化策略 AST 靜態封殺 `.shift(-`（未來資料平移）與實盤 API 直呼，全過才呼叫 Codex。 |
| **P1** | **工作樹外盲測集金庫**<br>*(Out-of-Tree Holdout Vault)* | 量化回測若將全區間歷史行情放於工作樹內，Maker AI 易反覆偷看全樣本調參導致過擬合（Data Snooping）。 | 工作樹僅放 In-Sample 研發數據；將 **Out-of-Sample（OOS）盲測行情實體隔離於 `%LOCALAPPDATA%\<slug>-gate-runner\vault\`**，僅在 Gate 07 由工作樹外啟動器掛載執行一次性盲測並交由 Codex 驗收。 |
| **P2** | **雲端伺服器端雙重鎖定**<br>*(GitHub Rulesets + CI)* | 目前防竄改集中於本機啟動器；若繞過啟動器手動執行 `git push` 仍需遠端硬性攔截。 | 於 `init-stage-gate.ps1` 透過 `gh api` 自動配置 **GitHub Branch Ruleset**（禁止直推 `main`、強制 PR 簽核與 GitHub Actions 測試／範圍檢查必綠）。 |
| **P2** | **Day-2 風險分級維護通道**<br>*(Risk-Tiered Fast-Track Lanes)* | Gate 00–07 線性瀑布流適合 0→1 系統建置，但上線後微調參數、修小 Bug 或補文件若重走全套關卡成本過高。 | 於 Gate 07 結案後啟用分級常駐通道：`fix-*`（Hotfix 通道：回歸測試全綠＋單關 Codex 不變量審查）與 `docs-*`（純文件／復盤輕量通道）。 |
| **P3** | **機器可讀雙向追溯矩陣**<br>*(Executable Spec Traceability)* | 規格超過數萬字純 Markdown 時，LLM 審查可能出現長上下文注意力稀釋而漏對單一條款。 | Gate 01/02 同步輸出結構化 `specs/invariants.json`（`AC-ID` / `INV-ID`），Gate 05 輸出標準 JSON Schema / OpenAPI / Pydantic，前置腳本自動核對測試標記覆蓋率達 100%。 |
| **P3** | **`git worktree` 多代理平行實驗**<br>*(Parallel Subagent Fan-Out)* | 單一工作樹一次僅能切一個分支線性等待審查。 | 在量化共用引擎與硬風控（Gate 00–05）合併後，利用 `git worktree` 同時切出多個隔離策略工作樹，派發多個 Subagent 平行研發回測並各自送交 Codex 審計，僅將優勝策略合併回 `main`。 |

---

## 六、深度技術案例與線上簡報

- **線上互動式簡報（含 v2.0 演進路線）**：[`index.html`](index.html)（或開啟 https://taylorshiehusi.github.io/dual-ai-stage-gate-kit/）
- **完整技術復盤、架構對標與微台指量化藍圖**：[`docs/case-study-hiking-club-to-tmf-quant.md`](docs/case-study-hiking-club-to-tmf-quant.md)
