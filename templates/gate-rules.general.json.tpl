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
      "title": "Gate 00 — 建立雙 AI 審查治理、工作樹外信任根與防弊演練",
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
        "^app/",
        "^docs/0[1-7]-"
      ],
      "checklist": [
        "AGENTS.md 明確規範雙 AI 權責、關卡順序、禁止跨關偷跑、工作樹外報告與密鑰/個資零入庫規範。",
        "schemas/review-verdict.schema.json 結構嚴謹，支援記錄 base/head/governance SHA、verdict、evidence_status 與保留跨輪退件編號之 findings。",
        "scripts/trusted-launcher.ps1 與 scripts/review-gate.ps1 使用 pwsh 7.4+ 與 UTF-8，強制自已核准基準載入治理檔案防竄改，並將報告與狀態存於工作樹外。",
        "docs/00-governance-and-drill.md 附有可查驗的初始化自檢或 BLOCK -> 新 HEAD -> PASS 演練紀錄，誠實區分 STUB_TEST 與 REAL_CODEX_CLI。"
      ]
    },
    "01": {
      "gate_id": "01",
      "title": "Gate 01 — 業務需求、範圍邊界與可查驗完成條件（AC）",
      "required_prev_gate": "00",
      "required_prev_marker_file": "docs/00-governance-and-drill.md",
      "required_deliverables": [
        "docs/01-requirements.md"
      ],
      "allowed_path_patterns": [
        "^docs/01-requirements\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^app/",
        "^docs/0[2-7]-"
      ],
      "checklist": [
        "明確定義核心角色需求、本版 In-Scope 與 Out-of-Scope 邊界。",
        "每項需求皆具備客觀、可自動化或可重現測試之完成條件（Acceptance Criteria）。",
        "未超前實作任何應用程式碼或提前部署環境。"
      ]
    },
    "02": {
      "gate_id": "02",
      "title": "Gate 02 — 領域模型、狀態機與不變量（Invariants）",
      "required_prev_gate": "01",
      "required_prev_marker_file": "docs/01-requirements.md",
      "required_deliverables": [
        "docs/02-domain-and-state-machine.md"
      ],
      "allowed_path_patterns": [
        "^docs/02-domain-and-state-machine\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^app/",
        "^docs/0[3-7]-"
      ],
      "checklist": [
        "與 Gate 01 已合併需求完全一致，無偷加或遺漏範圍。",
        "清楚定義所有領域名詞、狀態機、合法／非法轉移條件、併發與失敗恢復不變量（Invariants）。",
        "未超前撰寫任何業務程式碼。"
      ]
    },
    "03": {
      "gate_id": "03",
      "title": "Gate 03 — 最小可行系統架構與資安信任邊界",
      "required_prev_gate": "02",
      "required_prev_marker_file": "docs/02-domain-and-state-machine.md",
      "required_deliverables": [
        "docs/03-architecture.md"
      ],
      "allowed_path_patterns": [
        "^docs/03-architecture\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^app/",
        "^docs/0[4-7]-"
      ],
      "checklist": [
        "定案最小可行技術架構、外部依賴限制、配額／逾時預算與資安信任邊界。",
        "確認架構無無法落地之平台假設，與 Gate 01–02 完全相容。",
        "未超前撰寫任何業務程式碼。"
      ]
    },
    "04": {
      "gate_id": "04",
      "title": "Gate 04 — 模組職責切分與資料隔離規範",
      "required_prev_gate": "03",
      "required_prev_marker_file": "docs/03-architecture.md",
      "required_deliverables": [
        "docs/04-modules.md"
      ],
      "allowed_path_patterns": [
        "^docs/04-modules\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^app/",
        "^docs/0[5-7]-"
      ],
      "checklist": [
        "逐一定義各子系統／模組之單一職責、輸入輸出依賴與權限／敏感資料隔離邊界。",
        "與 Gate 03 已合併架構一致且未超前撰寫程式碼。"
      ]
    },
    "05": {
      "gate_id": "05",
      "title": "Gate 05 — 儲存結構、API 介面合約與錯誤碼規格",
      "required_prev_gate": "04",
      "required_prev_marker_file": "docs/04-modules.md",
      "required_deliverables": [
        "docs/05-interfaces.md"
      ],
      "allowed_path_patterns": [
        "^docs/05-interfaces\\.md$",
        "^README\\.md$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^src/",
        "^app/",
        "^docs/0[6-7]-"
      ],
      "checklist": [
        "定案所有資料表／儲存欄位型別、主外鍵約束、API Request/Response Schema、冪等語意與完整錯誤碼。",
        "與 Gate 01–04 已合併規格 100% 追溯對齊，無未定義邊界行為，且未超前撰寫程式碼。"
      ]
    },
    "06": {
      "gate_id": "06",
      "title": "Gate 06 — 依合併規格實作、自動化契約測試與隔離測試部署",
      "required_prev_gate": "05",
      "required_prev_marker_file": "docs/05-interfaces.md",
      "required_deliverables": [
        "docs/06-implementation-and-test.md"
      ],
      "allowed_path_patterns": [
        "^src/.+$",
        "^app/.+$",
        "^assets/.+$",
        "^tests/.+$",
        "^configs/.+$",
        "^docs/06-[a-zA-Z0-9_-]+\\.md$",
        "^README\\.md$",
        "^\\.gitignore$",
        "^package(-lock)?\\.json$",
        "^pyproject\\.toml$",
        "^requirements.*\\.txt$",
        "^tsconfig\\.json$"
      ],
      "forbidden_existing_at_head_patterns": [
        "^docs/07-"
      ],
      "checklist": [
        "程式碼與自動化測試 100% 符合 Gate 01–05 已合併規格與介面合約，無私自刪減或偏離。",
        "完成單元測試、契約測試與故障注入測試並附上可重現執行紀錄。",
        "Git 變更與測試輸出零真實密鑰、零真實個資，且未修改任何鎖定治理檔案。"
      ]
    },
    "07": {
      "gate_id": "07",
      "title": "Gate 07 — 隔離環境端對端實測驗收與證據封存",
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
        "驗收證據明確綁定受審 Git SHA、部署版本識別及執行時間。",
        "逐項涵蓋並通過 Gate 01–05 所有正向與反向驗收條件（AC），前後狀態快照與日誌可交叉核對。",
        "所有證據完整脫敏無密鑰外洩，README.md 如實揭露驗收範圍與限制無誇大。"
      ]
    }
  }
}
