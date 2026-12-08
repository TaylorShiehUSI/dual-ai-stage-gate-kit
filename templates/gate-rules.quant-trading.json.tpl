{
  "project_name": "__PROJECT_NAME__",
  "project_slug": "__PROJECT_SLUG__",
  "base_branch": "__BASE_BRANCH__",
  "expected_codex_version_prefix": "__CODEX_VERSION_PREFIX__",
  "approved_codex_paths": __APPROVED_CODEX_PATHS_JSON__,
  "governance_files": [
    "AGENTS.md",
    "schemas/review-verdict.schema.json",
    "scripts/gate-rules.json",
    "scripts/review-prompt-template.md",
    "scripts/review-gate.ps1",
    "scripts/trusted-launcher.ps1"
  ],
  "gates": {
    "00": {
      "gate_id": "00",
      "title": "Gate 00 — 建立量化研究審查治理、工作樹外信任根與零密鑰規範",
      "required_prev_gate": null,
      "required_prev_marker_file": null,
      "required_deliverables": [
        "AGENTS.md",
        "README.md",
        "schemas/review-verdict.schema.json",
        "scripts/gate-rules.json",
        "scripts/review-prompt-template.md",
        "scripts/review-gate.ps1",
        "scripts/trusted-launcher.ps1",
        "docs/00-governance-and-drill.md"
      ],
      "allowed_path_patterns": [
        "^AGENTS\\.md$",
        "^README\\.md$",
        "^\\.gitignore$",
        "^schemas/review-verdict\\.schema\\.json$",
        "^scripts/.+\\.(ps1|json|md)$",
        "^docs/00-[a-zA-Z0-9_-]+\\.md$",
        "^archive/.+$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^strategies/",
        "^backtest/",
        "^execution/",
        "^docs/0[1-7]-"
      ],
      "checklist": [
        "AGENTS.md 明定雙 AI 權責、關卡順序、工作樹外報告機制，以及券商 API Key / 憑證（.pfx）與付費原始行情嚴禁入庫規範。",
        "schemas/review-verdict.schema.json 與 scripts/review-gate.ps1、scripts/trusted-launcher.ps1 具備完整工作樹外防竄改與退件編號追蹤能力。",
        "docs/00-governance-and-drill.md 附有可查驗的初始化與防弊自檢紀錄。"
      ]
    },
    "01": {
      "gate_id": "01",
      "title": "Gate 01 — 交易標的合約規格、摩擦成本模型與策略驗收門檻",
      "required_prev_gate": "00",
      "required_prev_marker_file": "docs/00-governance-and-drill.md",
      "required_deliverables": [
        "docs/01-instrument-and-hypothesis.md"
      ],
      "allowed_path_patterns": [
        "^docs/01-instrument-and-hypothesis\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^strategies/",
        "^backtest/",
        "^execution/",
        "^docs/0[2-7]-"
      ],
      "checklist": [
        "精確定義交易標的合約規格（如微台指 TMF 契約乘數每點 NT$10、最小跳動點 1 點、日夜盤交易時段、結算日轉倉規則、原始與維持保證金基準）。",
        "明確定義保守摩擦成本模型（雙邊手續費、十萬分之二期交稅、固定＋波動率動態滑價點數）與策略經濟假設。",
        "訂定客觀樣本外（OOS）與模擬盤（Paper Trading）通過門檻（如淨期望值、最大回撤 MDD 上限、Calmar / Sharpe 下限、最低交易筆數），嚴禁事後調降門檻。"
      ]
    },
    "02": {
      "gate_id": "02",
      "title": "Gate 02 — 市場數據契約、連續月換月對齊與零未來函數（No Look-Ahead）規範",
      "required_prev_gate": "01",
      "required_prev_marker_file": "docs/01-instrument-and-hypothesis.md",
      "required_deliverables": [
        "docs/02-data-contract-and-anti-leakage.md"
      ],
      "allowed_path_patterns": [
        "^docs/02-data-contract-and-anti-leakage\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^strategies/",
        "^backtest/",
        "^execution/",
        "^docs/0[3-7]-"
      ],
      "checklist": [
        "明確定義 Tick / 分 K 時間戳語意（Bar open vs Bar close 對齊規則）、缺漏 K 棒補值／略過策略、夜盤跨日歸屬與台指結算換月價差調整（Back-adjustment vs 不調整訊號／真實成交價分離）規範。",
        "訂定嚴格『防未來函數（Look-Ahead Bias）』與『防資料窺探（Data Snooping）』不變量：訊號計算在時刻 t 僅能讀取已收盤之 <= t 歷史序列，並在次一可成交時點（t+1 Open 或次筆 Tick）撮合。",
        "定義嚴格鎖定之 In-Sample（研發集）、Validation（調參集）與 Out-of-Sample（一次性盲測封存集）時間區間切分。"
      ]
    },
    "03": {
      "gate_id": "03",
      "title": "Gate 03 — 策略訊號狀態機、部位管理與硬性風控斷路器（Kill-Switch）規格",
      "required_prev_gate": "02",
      "required_prev_marker_file": "docs/02-data-contract-and-anti-leakage.md",
      "required_deliverables": [
        "docs/03-signal-and-risk-state-machine.md"
      ],
      "allowed_path_patterns": [
        "^docs/03-signal-and-risk-state-machine\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^strategies/",
        "^backtest/",
        "^execution/",
        "^docs/0[4-7]-"
      ],
      "checklist": [
        "定義完整部位與委託狀態機（FLAT / PENDING_ENTRY / LONG / SHORT / PENDING_EXIT / FLIPPING / HALTED_KILL_SWITCH）與所有合法／非法轉移。",
        "定義獨立於策略訊號之外的硬性風控層（Hard Risk Guard）：單筆最大停損、單日累計最大虧損熔斷、最大持倉口數上限、保證金維持率警戒線、收盤／結算前強制平倉或不留倉規則。",
        "定義網路斷線、券商回報延遲、部分成交（Partial Fill）與本地倉位／券商帳務不符時之強制對帳與鎖定停機收斂行為。"
      ]
    },
    "04": {
      "gate_id": "04",
      "title": "Gate 04 — 回測與實盤共用核心架構（Event-Driven Parity）及防過擬合檢驗設計",
      "required_prev_gate": "03",
      "required_prev_marker_file": "docs/03-signal-and-risk-state-machine.md",
      "required_deliverables": [
        "docs/04-architecture-and-validation-design.md"
      ],
      "allowed_path_patterns": [
        "^docs/04-architecture-and-validation-design\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^strategies/",
        "^backtest/",
        "^execution/",
        "^docs/0[5-7]-"
      ],
      "checklist": [
        "確保回測（Backtest）、模擬盤（Paper Trading）與實盤（Live）共用同一套事件驅動策略與風控核心模組（僅替換 DataFeed 與 ExecutionAdapter），消除回測／實盤雙套邏輯落差。",
        "定義 Walk-Forward 滾動驗證、參數高原敏感度測試（禁止孤島尖峰參數）、成本加倍壓力測試（2x 滑價）與隨機擾動檢驗方法。"
      ]
    },
    "05": {
      "gate_id": "05",
      "title": "Gate 05 — 行情儲存 Schema、券商下單 Adapter 合約與冪等防重送規格",
      "required_prev_gate": "04",
      "required_prev_marker_file": "docs/04-architecture-and-validation-design.md",
      "required_deliverables": [
        "docs/05-interfaces-and-broker-contract.md"
      ],
      "allowed_path_patterns": [
        "^docs/05-interfaces-and-broker-contract\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^strategies/",
        "^backtest/",
        "^execution/",
        "^docs/0[6-7]-"
      ],
      "checklist": [
        "定案行情／特徵／委託／成交／風控稽核日誌之精確欄位型別、時區（Asia/Taipei UTC+8）與主外鍵約束。",
        "定案券商 API Adapter（如永豐 Shioaji / 群益 API / 模擬撮合器）之介面合約、`client_order_id` 冪等防重送鍵、逾時狀態未明（UNKNOWN_LOCKED）禁盲目重送規則與錯誤碼映射。"
      ]
    },
    "06": {
      "gate_id": "06",
      "title": "Gate 06 — 策略核心、回測引擎與模擬下單實作及未來函數／風控故障注入測試",
      "required_prev_gate": "05",
      "required_prev_marker_file": "docs/05-interfaces-and-broker-contract.md",
      "required_deliverables": [
        "docs/06-implementation-and-test.md"
      ],
      "allowed_path_patterns": [
        "^src/.+$",
        "^strategies/.+$",
        "^backtest/.+$",
        "^execution/.+$",
        "^tests/.+$",
        "^configs/.+$",
        "^docs/06-[a-zA-Z0-9_-]+\\.md$",
        "^README\\.md$",
        "^\\.gitignore$",
        "^pyproject\\.toml$",
        "^requirements.*\\.txt$",
        "^package(-lock)?\\.json$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^docs/07-"
      ],
      "checklist": [
        "實作 100% 符合 Gate 01–05 已合併規格，回測與模擬執行共用同一策略與硬風控模組。",
        "自動化測試必含：(1) 截斷未來資料前後訊號 100% 一致之『零未來函數因果測試（Causality Test）』；(2) 手續費、期交稅、換月價差與滑價精算核對測試；(3) 單日虧損超限觸發 Kill-Switch、部分成交與下單逾時禁重送之故障注入測試。",
        "嚴格確認無任何券商真實 API Key、憑證或密碼入庫，且預設執行模式強制鎖定為 Paper / Simulation（真實下單須雙重環境旗標與人類手動啟用）。"
      ]
    },
    "07": {
      "gate_id": "07",
      "title": "Gate 07 — 封存樣本外（OOS）一次性盲測與 Paper Trading 模擬盤端對端對帳驗收",
      "required_prev_gate": "06",
      "required_prev_marker_file": "docs/06-implementation-and-test.md",
      "required_deliverables": [
        "docs/07-verification.md",
        "README.md"
      ],
      "allowed_path_patterns": [
        "^docs/07-verification\\.md$",
        "^docs/evidence/.+$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [],
      "checklist": [
        "檢附綁定受審 Git SHA 之 In-Sample、Walk-Forward 與『首次解封 Out-of-Sample 盲測集』完整績效報表、2x 滑價壓力測試與逐筆交易明細雜湊（禁止看過 OOS 結果後退回微調參數重跑而不揭露）。",
        "完成 Paper Trading 模擬盤端對端連線實測：驗證即時行情接收、訊號觸發、模擬委託／成交回報、Kill-Switch 熔斷演練與收盤部位／損益對帳零誤差。",
        "如實揭露策略失效情境、最大回撤風險與實盤小口數試單前置條件，無誇大績效宣稱且零機密外洩。"
      ]
    }
  }
}
