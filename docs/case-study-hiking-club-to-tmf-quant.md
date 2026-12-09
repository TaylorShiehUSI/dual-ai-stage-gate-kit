# 雙 AI 協作 × Git/GitHub Stage-Gate 工程治理實戰案例（Case Study）
## 從「雲嘉五連峰登山社報名對帳系統」PR #1～#10 到通用套件與微台指量化交易落地藍圖

> **專案實證基準**：[`TaylorShiehUSI/hiking-club`](https://github.com/TaylorShiehUSI/hiking-club)（基線 `359d46f` → 最終合併 `b911199`）
> **實戰統計**：**8 道關卡（Gate 00–07）** · **10 張合併 PR（#1–#10）** · **53+1 輪自動化前置與 Codex CLI 唯讀審查** · **59 項專案缺陷（`G00-001`～`G07-006`）100% 於合併前修復 + 1 項跨專案範圍偷渡攔截（`G07-007`）**
> **線上互動式簡報（GitHub Pages）**：[`../index.html`](../index.html)（https://taylorshiehusi.github.io/dual-ai-stage-gate-kit/）
> **一鍵初始化通用腳本**：[`../init-stage-gate.ps1`](../init-stage-gate.ps1)

---

## 一、背景與核心痛點：為什麼單一 AI Agent 開發容易失控？

在導入 AI Coding Agent 進行端對端專案開發時，最常遇到四大工程失控風險：

| 常見失控風險 | 單一 Agent 自寫自審的典型症狀 | 本架構的結構性解法 |
| :--- | :--- | :--- |
| **1. 球員兼裁判（Self-Grading Bias）** | 同一個上下文既寫程式又跑測試，遇到邊界難題時傾向放寬測試斷言或略過異常分支。 | **Maker–Checker 物理隔離**：Antigravity 負責實作，獨立行程的 **Codex CLI（`--sandbox read-only --ephemeral`）** 唯讀審查，無權改檔。 |
| **2. 規格未定先寫碼（Premature Coding）** | 需求與狀態機尚未收斂就生成幾千行原型碼，導致後續併發、權限與錯誤恢復漏洞百出。 | **Stage-Gate 白名單與超前檔案禁令**：Gate 01–05 透過 `forbidden_existing_at_head_patterns` 嚴禁程式碼存在，強制先收斂規格與介面合約。 |
| **3. 竄改規則繞過檢查（Governance Tampering）** | 代理為了過關，直接修改工作樹內的 Linter、審查腳本或偽造本地 `PASS` 狀態檔。 | **工作樹外信任根（Out-of-Tree Root of Trust）**：啟動器位於 `%LOCALAPPDATA%`，執行前自 `origin/main` 提取鎖定治理檔並校驗 SHA-256，候選分支腳本**零執行**。 |
| **4. 審查報告污染 Commit SHA** | 將審查報告提交回分支會改變 `HEAD` SHA，造成「受審版本 ≠ 實際合併版本」的稽核死結。 | **工作樹外報告與記憶體直通開 PR**：報告與 JSONL 事件流存於工作樹外，同一行程驗證 `PASS` 後直接附入 GitHub PR Body 並反查遠端 `headRefOid`。 |

---

## 二、雙 AI × Git/GitHub Stage-Gate 整體架構

### 2.1 三方權責拓撲圖（Maker – Checker – Approver）

```mermaid
flowchart TB
  subgraph TrustRoot["🔒 工作樹外信任根 (%LOCALAPPDATA%/<slug>-gate-runner)"]
    Launcher["bin/invoke-gate.ps1<br/>可信啟動器 (SHA-256 自校驗)"]
    State["state/pipeline-state.json<br/>跨輪狀態與退件歷史"]
    Reports["reports/gate-XX-roundN.*<br/>.md / .verdict.json / .events.jsonl / .codex.log"]
  end

  subgraph Worktree["📂 Git 候選工作樹 (gate-XX-* 分支)"]
    Maker["🤖 Antigravity (Maker / 執行者)<br/>撰寫規格、實作程式、執行測試、蒐集脫敏證據"]
    Commit["受審候選 Commit (HEAD SHA)"]
    Maker -->|"git commit"| Commit
  end

  subgraph CheckerBox["🛡️ 獨立唯讀審查沙盒"]
    Codex["🔍 Codex CLI (Checker / 監工)<br/>codex -a never exec --sandbox read-only --ephemeral<br/>--json --output-schema review-verdict.schema.json"]
  end

  subgraph GitHub["☁️ GitHub 遠端儲存庫 (origin/main)"]
    OriginMain["origin/main<br/>已核准治理基準 + 前關合併產物"]
    PR["GitHub Pull Request<br/>附帶真實 Codex PASS 報告與 Thread ID"]
    PM["👤 人類 PM (Approver / 決策簽核)<br/>審閱 PR、業務裁決、點擊 Merge"]
  end

  Maker -->|"pwsh 呼叫 (嚴禁直接跑工作樹腳本)"| Launcher
  OriginMain -->|"1. 提取 6 份鎖定治理檔至 %TEMP%<br/>2. 檢查治理檔零竄改 & 白名單路徑"| Launcher
  Launcher -->|"3. 注入前輪 GXX-NNN 退件清單"| Codex
  Commit -.->|"唯讀檢視 git diff base..head"| Codex
  Codex -->|"4. 輸出結構化裁決 + JSONL 事件流"| Reports
  Reports -->|"BLOCK (Exit 1): 保留退件編號重修新 HEAD"| Maker
  Launcher -->|"5. 同行程記憶體確認 REAL_CODEX_CLI PASS<br/>git push + gh pr create + 核對 headRefOid"| PR
  PR --> PM
  PM -->|"Merge PR"| OriginMain
  OriginMain -->|"6. SyncMerge 驗證合併祖先關係<br/>快轉 main 並切出下一關分支"| Worktree
```

### 2.2 單一關卡從送審、退件收斂到開立 PR 之時序流程

```mermaid
sequenceDiagram
  autonumber
  actor PM as 人類 PM
  participant AG as Antigravity (Maker)
  participant TL as 工作樹外 invoke-gate.ps1
  participant GH as GitHub (origin/main)
  participant CX as Codex CLI (Read-Only)

  AG->>AG: 於 gate-XX-* 撰寫交付物並 git commit (HEAD_1)
  AG->>TL: ReviewAndOpenPR -Gate XX
  TL->>GH: git fetch origin main & 提取鎖定治理檔
  TL->>TL: 校驗治理檔 SHA-256、前關 PR MERGED 狀態、路徑白名單
  TL->>CX: 啟動唯讀沙盒審查 (BASE_SHA .. HEAD_1)
  CX-->>TL: Verdict = BLOCK (開立退件 GXX-001, GXX-002)
  TL-->>AG: Exit 1 (寫入工作樹外 gate-XX-round1.md)

  AG->>AG: 針對退件修正並提交新 Commit (HEAD_2)
  AG->>TL: ReviewAndOpenPR -Gate XX (自動帶入 GXX-001, GXX-002)
  TL->>CX: 啟動唯讀沙盒複審 (BASE_SHA .. HEAD_2)
  CX-->>TL: Verdict = PASS (GXX-001: RESOLVED, GXX-002: RESOLVED)
  TL->>TL: 驗證 JSON Schema + JSONL 事件流 (thread_id / token > 0)
  TL->>GH: git push & gh pr create (附入完整審查報告)
  TL->>GH: gh pr view 反查遠端 headRefOid == HEAD_2
  TL-->>AG: PR_READY (回報 PR 網址)

  PM->>GH: 審閱 PR 變更與 Codex 審查報告後點擊 Merge
  AG->>TL: SyncMerge -Gate XX -NextGate YY
  TL->>GH: 驗證 PR MERGED、headRefOid 與 mergeCommit 祖先關係
  TL-->>AG: 快轉本地 main 並建立 gate-YY-* 分支
```

---

## 三、六大防竄改與零信任機制深度解析（Gate 00 紅隊演練淬鍊成果）

在 `hiking-club` 的 **Gate 00（6 輪審查、19 項安全攻擊測試 `TEST-A`～`TEST-PG2`）** 中，Codex 監工與 Antigravity 共同堵住了所有潛在的代理繞過漏洞：

1. **解決「候選腳本先取得執行權」漏洞（`G00-006`、`G00-007`）**：
   - 若直接執行工作樹內的 `scripts/review-gate.ps1`，惡意或失誤的修改可在治理鎖檢查前先執行 `exit 0`。
   - **解法**：所有審查一律由工作樹外 `%LOCALAPPDATA%\<slug>-gate-runner\bin\invoke-gate.ps1` 啟動；工作樹內腳本一旦偵測 `$PSScriptRoot` 位於工作樹內，立即以 `DIRECT WORKTREE EXECUTION FORBIDDEN`（Exit `2`）拒絕執行。
2. **移除所有公開跳過參數（`G00-002`）**：
   - 徹底移除任何類似 `-SkipGovernanceCheck`、`-LockedGovernanceDir` 或外部覆寫 `-CodexPath` 的參數；Codex 執行檔路徑與版本前綴（`codex-cli 0.171.`）強制鎖定於 `origin/main:scripts/gate-rules.json`。
3. **四產物互鎖與 JSONL 事件流防偽（`G00-001`、`G00-003`）**：
   - 單純檢查磁碟上的 `verdict.json` 容易遭手動偽造。腳本強制同時核驗 `.verdict.json`、`.events.jsonl`（必須包含真實 `thread.started` 之 `thread_id`、`turn.completed` 之非零 Token 用量，且 `agent_message` 內嵌 SHA 與裁決一致）與 `.codex.log`（`EXIT CODE: 0` 且無 `STUB_TEST` 標記）。
   - 即使單獨呼叫 `-Action OpenPR`，在通過磁碟雜湊預檢後仍會**自動委派即時行程內 `ReviewAndOpenPR`**，確保偽造本地狀態檔永遠無法觸發 `git push` 或 `gh pr create`。
4. **跨輪退件編號延續鐵律（Finding ID Carry-Over）**：
   - 前輪所有退件編號（如 `G02-001`～`G02-016`）在重審時自動序列化注入提示詞，且腳本在收到裁決後會程式化檢查 `$missingPriorIds`：若模型漏掉任何一個前輪編號未交代 `RESOLVED` / `OPEN`，直接判定 `CLI_EXECUTION_ERROR`（Exit `3`）退回。
5. **SHA 變動即刻失效（Strict SHA Pinning）**：
   - 只要 `HEAD` 新增任何一個 Commit，或遠端 `origin/main` 前進，舊 `PASS` 立即失效；開立 PR 後立即反查 GitHub API `headRefOid == reviewed_head_sha`。
6. **跨關推進雙重合併祖先驗證（`G00-004`、`G00-008`）**：
   - 下一關啟動前，不僅檢查 `origin/main` 是否存在前關交付檔，更即時透過 `gh pr view` 查驗前關 PR 確實為 `MERGED`、`headRefOid` 等於前關受審 `PASS` SHA，且 `mergeCommit.oid` 為當前 `origin/main` 之合法祖先。

---

## 四、PR #1 ～ PR #10 實戰歷程總盤點（53 輪審查、59 項阻斷退件全數收斂）

下表完整記錄本儲存庫從零建立治理到完成雲端＋手機 LINE 真機端對端驗收的真實數據：

| 關卡 | 交付重點 | 審查輪次 | 攔截並修復退件數 | 合併 PR 與 Commit | Codex 唯讀審查攔截之關鍵工程缺陷代表例 |
| :--- | :--- | :---: | :---: | :--- | :--- |
| **Gate 00** | 雙 AI 治理規範、工作樹外啟動器、封存舊原型與 19 項防弊演練 | **6 輪** | **8 項**<br>(`G00-001`～`008`) | **PR #1**<br>`6c0efbb` | 抓出候選工作樹腳本先取得執行權（`G00-006/007`）、偽造磁碟狀態開 PR（`G00-001`）與跳關未驗 PR 合併（`G00-008`）。 |
| **Gate 01** | 業務需求、範圍與正反向可查驗完成條件（AC） | **8 輪** | **8 項**<br>(`G01-001`～`008`) | **PR #2** `3be846c`<br>**PR #3** `a3d9e6a` | 抓出首次綁定缺乏持有證明防冒綁（`G01-001`）、單次推播承諾與失敗重送矛盾（`G01-003`）、跨儲存區部分落盤重試死結（`G01-008`）。 |
| **Gate 02** | 領域名詞、角色權限、報名／候補／對帳／推播狀態機 | **13 輪** | **16 項**<br>(`G02-001`～`016`) | **PR #4**<br>`db0ff3e` | 全案最深度的規格淬鍊：抓出解綁殘留簽章重放（`G02-005` CRITICAL）、跨儲存區半提交收斂（`G02-011/012`）、候補直接確認收款崩潰漏發通知（`G02-016`）。 |
| **Gate 03** | 最小可行架構（GitHub Pages + LIFF + GAS + 私密試算表）與容量預算 | **5 輪** | **3 項**<br>(`G03-001`～`003`) | **PR #5**<br>`6f526ca` | 抓出以未保證 HTTP 逾時當鎖上界（`G03-001`）、PropertiesService 每會員熱鍵 707 Bytes 硬上界數學核算（`G03-003`）。 |
| **Gate 04** | 前端、GAS 各模組與試算表四分頁單一職責與個資隔離 | **2 輪** | **1 項**<br>(`G04-001`) | **PR #6**<br>`f7b69d5` | 抓出會員數與已消費配碼陣列容量上限 Off-by-One 少一筆界限誤差（`G04-001`）。 |
| **Gate 05** | 試算表純文字欄位型別、API JSON Schema 與完整錯誤碼合約 | **4 輪** | **9 項**<br>(`G05-001`～`009`) | **PR #7**<br>`16b515d` | 抓出 LINE 錯誤回應可能將敏感內容寫入稽核表（`G05-009`）、健康檢查 `backend_version` Schema 一致性（`G05-006`）。 |
| **Gate 06** | 依合併規格實作前後端／GAS、10 項自動化契約測試與隔離部署 | **9 輪** | **8 項**<br>(`G06-001`～`008`) | **PR #8** `76ed350`<br>**PR #9** `a0ae6f7` | 抓出 `__proto__` 原型鏈鍵名靜默剝除（`G06-001`）、私密分享或觸發器失敗仍宣稱初始化成功（`G06-002/003`）、試算表硬保護範圍漏檢（`G06-007`）。 |
| **Gate 07** | 正式合併版 `@12` 雲端、雙 Google 帳號與手機 LINE 真機端對端驗收 | **6 輪** | **6 項**<br>(`G07-001`～`006`) | **PR #10**<br>`b911199` | 要求補齊全部異常請求緊鄰前後 `.xlsx` 零寫入快照（`G07-006`）、雙 Google 帳號權限實測（`G07-004`）與同列二次確認 `cmd_epoch=2` 禁重送證明（`G07-005`）。 |
| **總計** | **從混亂原型到 100% 規格對齊之生產級驗收系統** | **53 輪** | **59 項全數 `RESOLVED`** | **PR #1 ～ #10** | **0 筆真實個資或密鑰外洩、0 次治理規則繞過** |

> **核心啟示**：
> 1. **左移抓漏（Shift-Left）**：Gate 02 花費 13 輪在「一行程式碼都還沒寫」的階段就抓出 16 個併發、崩潰恢復與重放攻擊狀態機漏洞；正因如此，Gate 06 實作出的 `gas/Code.gs` 架構極度穩固，完全沒有發生傳統開發「寫完才發現架構走不通要打掉重練」的慘劇。
> 2. **語意級範疇防衛（Bonus 實證 `G07-007`）**：當我們在 Gate 07 結案後嘗試將這套 2,100+ 行的通用治理套件放進 `hiking-club` 的 `docs/evidence/starter-kit/` 時，儘管路徑符合 `gate-rules.json` 的正則白名單 `^docs/evidence/.+$`，**Codex CLI（Thread `01a25792-2293-7c41-a62a-073fa19a0532`）立即開立 `G07-007 (BLOCK)`**，精準指出「這是替其他專案建立治理的可執行新軟體產品，並非本系統 `@12` 的端對端驗收證據，不得借用驗收證據目錄提交」，從而促成本通用套件獨立為專屬模板儲存庫 `TaylorShiehUSI/dual-ai-stage-gate-kit`，完美保持了原專案儲存庫的純淨度！

---

## 五、如何套用至下一個新專案：以「微台指（TMF）程式交易研究與風控系統」為例

### 5.1 為什麼「微台指程式交易」特別適合這套雙 AI Stage-Gate 模式？

量化交易研發與一般應用程式最大的不同在於**「回測看起來很賺錢，實盤卻大賠」**——因為 AI 在寫量化策略與回測腳本時，極容易無意間引入隱蔽偏誤：
1. **未來函數（Look-Ahead Bias）**：例如在計算當根 K 棒訊號時偷用到當根 `high/low/close` 卻以當根價格成交、使用未平移的 `shift(-1)`，或用全樣本計算標準化參數（Z-Score mean/std）。
2. **換月與摩擦成本失真**：微台指（TMF，每點 NT$10）每月第三個週三結算，若直接在未調整價差的連續月 K 線計算指標，換月跳空會產生假突破訊號；或低估夜盤滑價、雙邊手續費與期交稅（十萬分之二）。
3. **過度擬合（Overfitting / Data Snooping）**：反覆拿同一段歷史資料調參直到夏普率漂亮為止，沒有嚴格封存一次性盲測的 Out-of-Sample（OOS）資料集。
4. **實盤下單冪等與斷路器缺失**：網路瞬斷重試導致重複下單翻倍持倉，或缺乏獨立於策略外的單日最大虧損熔斷（Hard Kill-Switch）。
5. **券商憑證外洩風險**：誤將永豐 Shioaji / 群益 API Key 或 `.pfx` 下單憑證寫入程式碼提交至 Git。

透過 **Antigravity（量化策略／回測／下單模組開發）× Codex CLI（唯讀量化風控審計員）× PM（交易員最終風控簽核）**，這些致命陷阱會在 Gate 01～Gate 07 被逐關強制攔截！

### 5.2 微台指（TMF）專屬 Gate 00 ～ Gate 07 關卡設計（已內建於 `-Preset quant-trading`）

本儲存庫隨附的一鍵初始化套件（[`../templates/gate-rules.quant-trading.json.tpl`](../templates/gate-rules.quant-trading.json.tpl)）已內建完整的微台指量化交易 8 關卡規則：

| 關卡 | 微台指（TMF）程式交易交付物 | Codex 唯讀監工強制審查重點 |
| :--- | :--- | :--- |
| **Gate 00** | `AGENTS.md`、治理腳本、`docs/00-governance-and-drill.md` | 工作樹外信任根就緒；`.gitignore` 嚴格封鎖 `.env`、`*.pfx`、券商憑證與原始付費 Tick 檔。 |
| **Gate 01** | `docs/01-instrument-and-hypothesis.md` | 定案 TMF 合約規格（NT$10/點、日盤 `08:45-13:45`／夜盤 `15:00-05:00`、保證金、結算轉倉日）、保守雙邊成本（手續費＋期交稅＋動態滑價）與**事前鎖定之 OOS 驗收門檻**（嚴禁事後改門檻）。 |
| **Gate 02** | `docs/02-data-contract-and-anti-leakage.md` | 定案分 K／Tick 時間戳對齊、換月價差調整規則、**零未來函數因果律（t 時刻訊號僅讀 `<= t` 已收盤資料並於 `t+1` 撮合）**，並寫死 In-Sample / Validation / 封存 OOS 時間切分。 |
| **Gate 03** | `docs/03-signal-and-risk-state-machine.md` | 定案部位狀態機（`FLAT`/`LONG`/`SHORT`/`FLIPPING`/`HALTED_KILL_SWITCH`）、**獨立硬風控層（單筆停損、單日最大虧損熔斷、最大口數、結算前平倉）**、部分成交與斷線帳務不符鎖定機制。 |
| **Gate 04** | `docs/04-architecture-and-validation-design.md` | 確保**回測、模擬盤（Paper）與實盤（Live）共用同一套事件驅動策略與硬風控核心**（僅抽換 `DataFeed` 與 `ExecutionAdapter`）；定案 Walk-Forward、參數高原測試與 2x 滑價壓力測試方法。 |
| **Gate 05** | `docs/05-interfaces-and-broker-contract.md` | 定案行情／委託／成交／稽核表 Schema（`Asia/Taipei` 時區）、券商 API（如 Shioaji）Adapter 合約、`client_order_id` 冪等鍵與下單逾時 `UNKNOWN_LOCKED` 禁盲目重送合約。 |
| **Gate 06** | `src/`、`strategies/`、`backtest/`、`execution/`、`tests/`、`docs/06-implementation-and-test.md` | 必附三大自動化測試報告：**① 截斷未來資料前後訊號 100% 一致之因果測試（Causality Test）**、**② 稅費滑價與換月損益精算測試**、**③ 觸發單日虧損 Kill-Switch 與逾時禁重送故障注入測試**；預設強制鎖定模擬模式。 |
| **Gate 07** | `docs/07-verification.md`、`docs/evidence/*` | 檢附綁定受審 Git SHA 之**一次性解封 OOS 盲測報表**、2x 滑價壓力測試，以及 **Paper Trading 模擬盤連線實測與收盤部位／損益零誤差對帳證據**；經 PM 審閱通過後方可進入小口數（如 1 口微台）實盤試單。 |

### 5.3 三步驟立即啟動您的「微台指程式交易」新專案

在 PowerShell 7（`pwsh`）執行以下指令即可在 30 秒內建置完成：

```powershell
# Step 1: 使用本套件一鍵初始化「微台指程式交易」儲存庫與工作樹外信任根
pwsh -NoProfile -File "<starter-kit-dir>\init-stage-gate.ps1" `
  -TargetRepoDir "C:\Projects\tmf-quant" `
  -ProjectName "微台指（TMF）程式交易研究與自動風控系統" `
  -ProjectSlug "tmf-quant" `
  -RepoFullName "<YourGitHubUser>/tmf-quant" `
  -Preset "quant-trading" `
  -InitGitAndCheckoutGate00 `
  -Force

# Step 2: 建立 GitHub 私密儲存庫並推送 main 初始基線（策略研發務必使用 --private）
cd "C:\Projects\tmf-quant"
gh repo create <YourGitHubUser>/tmf-quant --private --source=. --remote=origin
git push -u origin main

# Step 3: 在 Antigravity 開啟「C:\Projects\tmf-quant」資料夾！
# Antigravity 會自動讀取專案根目錄的 AGENTS.md 進入 Gate 00 執行者角色，
# 完成 Gate 00 演練後自動呼叫 %LOCALAPPDATA%\tmf-quant-gate-runner\bin\invoke-gate.ps1 送交 Codex 審查並開立 PR #1！
```

---

## 六、架構反思與 v2.0 演進建議（對標業界頂尖 Agentic Engineering 實踐）

對照目前業界最前沿的多代理研發治理（如跨模型對抗審查、AWS Kiro 規格驅動開發、Anthropic/OpenAI 內部 Agent Harness 與量化對沖基金研究流水線），本架構 `v1.0` 已解決了最核心的兩大難題：**① 跨廠商異質模型權責分離（Google Antigravity 實作 × OpenAI Codex 唯讀審查，消除同家族模型盲點）**，以及 **② 工作樹外信任根與 Git SHA 證據鏈強綁定**。

若要將此框架推進至下一代企業／機構級 `v2.0`，建議依投資報酬率優先導入以下 **六大改進機制**：

### 6.1 確定性靜態守門員前置（Deterministic First, LLM Second）
- **現況檢討**：`v1.0` 在通過 Git 路徑白名單預檢後，即直接啟動 Codex CLI 進行 2～4 分鐘的語意推理；若提交本身尚有單元測試失敗、型別錯誤或誤留憑證字串，將白白消耗一輪推理時間與 Token。
- **改進設計**：於 `Test-GatePrechecks` 內建立毫秒級確定性閘門，全數通過才呼叫 Codex：
  1. **密鑰與憑證硬掃描**：整合 `gitleaks`（正則＋資訊熵檢測），100% 確定性攔截 API Key 與 `.pfx` 憑證。
  2. **自動化測試與型別必綠**：於 Gate 06/07 強制先跑 `pytest` / `npm test` 與 `ruff` / `tsc --noEmit`；測試紅燈直接判定 `PRECHECK_FAILED`（Exit `2`）秒退。
  3. **量化交易 AST 靜態禁令**：對 `strategies/` 進行抽象語法樹（AST）掃描，直接封殺 `.shift(-`（反向讀取未來 K 棒）、未固定隨機種子或繞過 `ExecutionAdapter` 直接呼叫券商下單 SDK 之語法。

### 6.2 工作樹外盲測集金庫（Out-of-Tree Holdout Vault）——根除量化過擬合
- **現況檢討**：在量化策略開發中，若將全部歷史資料（如 2020～2026 微台指／台指分 K）皆置於工作樹內，Maker AI 為追求高夏普率，極易在多輪迭代中隱性窺探全樣本分佈微調參數（Data Snooping / Overfitting）。
- **改進設計**：延伸既有的工作樹外信任根目錄，建立實體隔離之 **`vault/` 盲測金庫**：

```mermaid
flowchart LR
  subgraph Worktree["📂 Git 工作樹 (Maker 可讀寫)"]
    IS["data/in_sample/<br/>2020-2024 研發與調參集"]
    Strat["strategies/ + backtest/<br/>事件驅動策略與硬風控核心"]
    IS --> Strat
  end

  subgraph OutOfTree["🔒 工作樹外信任根 (%LOCALAPPDATA%/tmf-quant-gate-runner)"]
    Vault["vault/oos_holdout.parquet<br/>2025-2026 封存盲測集 (Maker 不可見)"]
    Launcher["bin/invoke-gate.ps1<br/>Gate 07 一次性盲測執行器"]
    Codex["🛡️ Codex CLI (Read-Only)<br/>核驗 IS vs OOS 衰退比與 2x 滑價報表"]
    Vault --> Launcher
    Launcher --> Codex
  end

  Strat -.->|"Gate 07 鎖定 Commit SHA 後提取"| Launcher
```

  - Antigravity 在 Gate 01～06 **物理上無法讀取 `vault/`**，只能基於 In-Sample 與 Walk-Forward 研發；
  - 進入 Gate 07 時，由工作樹外 `invoke-gate.ps1` 提取受審 Commit 程式碼對 `vault/oos_holdout.parquet` 執行一次性盲測並生成不可竄改之雜湊績效報告交由 Codex 驗收，徹底杜絕「看過 OOS 答案後退回偷改參數」。

### 6.3 將信任邊界延伸至 GitHub 雲端伺服器端（GitHub Rulesets + CI Attestation）
- **現況檢討**：`v1.0` 的強制力集中於本機工作樹外啟動器；若有人繞過啟動器直接手動執行 `git push origin main` 或手動開立未受審 PR，遠端儲存庫本身尚缺伺服器端硬鎖。
- **改進設計**：於 `init-stage-gate.ps1` 初始化 GitHub 遠端時，同步透過 `gh api` 自動套用 **GitHub Repository Ruleset**：
  - 鎖定預設分支 `main`：禁止直接 Push、禁止 Force Push、強制要求 Pull Request 與至少 1 位人類 Approver 簽核；
  - 搭配輕量 GitHub Actions CI：在雲端重跑單元測試、路徑白名單核對與審查報告 SHA-256 簽章驗證，形成**「本機工作樹外信任根 + GitHub 雲端 Ruleset」雙重防線**。

### 6.4 導入「Day-2 風險分級維護通道（Risk-Tiered Lanes）」降低維運期摩擦
- **現況檢討**：Gate 00～07 嚴格順序瀑布流在 **0 → 1 核心系統建置期**能大幅壓低架構返工率，但進入 **1 → N 日常維運期（Day-2 Operations）**後，面對低風險變更（如微調 UI 文案、修補單一非狀態機 Bug 或新增復盤文件，如本次 `G07-007` 案例），重走 8 關全流程會產生治理疲勞。
- **改進設計**：於 Gate 07 正式合併後解鎖分級常駐通道：
  - **Tier 1（核心架構／狀態機／下單風控變更）**：仍強制走完整規格更新 → 實作測試 → 雙 AI 審查關卡。
  - **Tier 2（`fix-*` 熱修補通道）**：允許單一 PR 同步更新程式碼、回歸測試與對應介面文件，只要自動化回歸測試 100% 綠燈且 Codex 唯讀確認未違反既有 `INV-*` 不變量即可放行。
  - **Tier 3（`docs-*` 純文件與知識庫通道）**：僅限修改文件目錄，確認零機密外洩與描述如實即快速過關。

### 6.5 機器可讀雙向追溯矩陣（Machine-Readable Spec Traceability）
- **現況檢討**：當 Gate 01～05 的純 Markdown 規格累積超過數萬字時，單靠 LLM 閱讀長文比對容易發生長上下文注意力稀釋（Lost-in-the-Middle）。
- **改進設計**：將關鍵驗收條件與不變量結構化為 `specs/traceability.json`（列出每條 `AC-XX`、`INV-XX`），並在 Gate 05 直接交付可執行 Schema（JSON Schema / OpenAPI / Pydantic）；Gate 06 測試函數強制標註 `@verifies("INV-02")`，由前置腳本 100% 確定性檢查「無任何一條 AC 或不變量缺少對應自動化測試」。

### 6.6 結合 `git worktree` 支援多代理平行策略研發（Parallel Subagent Fan-Out）
- **現況檢討**：單一工作樹目錄同一時間僅能檢出一個候選分支，多策略探索時呈線性等待。
- **改進設計**：在微台指共用回測核心與硬風控層（Gate 00～05）定版入 `main` 後，利用 `git worktree add` 同時掛載多個隔離工作樹（例如 `wt-trend`、`wt-mean-rev`、`wt-night-vol`），由多個 Antigravity Subagent 平行實作不同策略假設並各自指定獨立 `-RunnerDataDir` 平行送交 Codex CLI 審計，大幅壓縮策略探索週期。

