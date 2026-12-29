# PVZ Roguelike · 植物大战僵尸：爬塔版

基于 **Godot 4.7.2** 开发的 Roguelike 植物大战僵尸游戏，支持 **PC（桌面端）与 Android 15（API 35）双端共码**。

## 游戏特色与现行规模

- **三幕 36 层爬塔主线**：10 套差异化大脑特质、6 大流派专精觉醒、双核共振与单卡基因铭文、24h 昼夜与四季生态、专属天气与节日机制、`1♥` 重伤背水博弈、商店惊喜促销、工具升级体系及 Boss 临终诅咒。
- **扩展玩法模式**：**旅行无尽模式**（18 轮纯数值封顶与四季轮回）、**「我是僵尸」肉鸽模式**（僵王攻城：双轨经济、兵营升阶、4 实验与 3 融合、三幕地形与戴夫 Boss 战）。
- **内容规模**（以 `resources/` 实存 `.tres` 为准）：**51** 株植物 · **77** 种僵尸（默认原版刷怪池，扩展池含运河水路 / 盘丝洞 / 白骨岭 / 中华园林）· **99** 件饰品/圣物/诅咒 · **10** 张战斗地图 · **4** 套主题。
- **工程特性**：纯数据驱动 `.tres` 配置、无头自动化 QA 门禁（静态约束 + `--import` + `validate_data.gd` + 回归测试套件）、本地 JSONL 离线对局遥测、Android 15 SAF 存档导入导出与跨端存档码。

---

## 快速运行与无头 QA

- **打开编辑器**：直接用 Godot 4.7.2 打开根目录 `project.godot`，按 `F5` 运行。
- **命令行约定**：优先读取 `$env:GODOT_BIN`，默认回退 `D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe`（Windows PowerShell 5.1）。
- **无头全量验收（推荐）**：
  ```powershell
  powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
  ```
- **常用专项测试**：
  ```powershell
  # 日常快速回归
  powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode fast
  # 按标签运行指定套件
  powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Suite ui,map
  ```
  详细说明见 [tools/tests/README.md](tools/tests/README.md)。

---

## 顶层目录结构

```text
pvz_rouge/
├── project.godot          # Godot 项目配置
├── AGENTS.md              # 项目常驻开发规范与硬性红线
├── README.md              # 项目总览与文档导航（本文件）
├── assets/                # 图片、音频、字体、Shader（SOURCES.md 记录来源）
├── data/                  # 纯 JSON 静态数据（如我是僵尸单行模块表）
├── docs/                  # 结构化文档（specs / guides / backlog / archive）
├── resources/             # 只读 .tres 数据配置（plants/zombies/items/maps/themes/heroes/boss）
├── scenes/                # Godot 场景文件（.tscn）
├── scripts/               # 强类型 GDScript（单文件 ≤ 300 行）
│   ├── core/              # EventBus / DataRegistry / GameManager / 刷怪与战术控制
│   ├── roguelike/         # RunData / 经济 / 商店 / 构筑 / 大脑 / 地图 / 存档 / 遥测
│   ├── maps/              # 环境、天气、节日、地形规则、草坪药水与兜底
│   ├── boss/              # Boss FSM、技能、控制韧性与演出
│   ├── grid/              # 网格、多槽位与连续水域渲染
│   ├── plants/ zombies/ projectiles/ effects/ audio/ dlc/ debug/ izombie/ ui/
├── tools/                 # 数据校验、美术批处理脚本与无头测试套件
└── .agents/skills/        # 项目专属开发、内容创作、重构与美术管线 Skills
```

### 核心 Autoload 单例
- `EventBus`（`scripts/core/event_bus.gd`）：全局事件总线，信号上限 `≤ 15`（当前 11 个）。
- `DataRegistry`（`scripts/core/data_registry.gd`）：启动自动扫描并加载 `resources/` 与 World DLC 包。
- `RunData`（`scripts/roguelike/run_data.gd`）：单局肉鸽状态、卡组、饰品与全局生命。
- `CheatPanel`（`scripts/debug/cheat_panel.gd`）：调试作弊面板（发布版自动隔离）。
- `AudioManager`（`scripts/audio/audio_manager.gd`）：BGM 分轨与 SFX 调度。

---

## 文档导航

### 1. 开发规范与工具说明
- [AGENTS.md](AGENTS.md) — 常驻工程规范与硬性架构/美术红线
- [tools/tests/README.md](tools/tests/README.md) — 无头自动化测试运行与拆分约定
- [assets/SOURCES.md](assets/SOURCES.md) — 全量美术、音频与字体来源账本

### 2. 现行权威规格（`docs/specs/`）
- [WORLD_DLC_INTERFACE.md](docs/specs/WORLD_DLC_INTERFACE.md) — 世界 DLC 热插拔与扩展接口
- [RUN_TELEMETRY.md](docs/specs/RUN_TELEMETRY.md) — 本地 JSONL 离线对局遥测规范
- [STS_ROGUELIKE_OVERHAUL_SPEC_V1.md](docs/specs/STS_ROGUELIKE_OVERHAUL_SPEC_V1.md) — 杀戮尖塔化改造基线（已实装，含 2026-12-28 药水修订）
- [BRAIN_BALANCE_CURRENT.md](docs/specs/BRAIN_BALANCE_CURRENT.md) — 十个大脑平衡审计与首轮增强基线
- [ZOMBIE_SPAWN_AND_BOSSES.md](docs/specs/ZOMBIE_SPAWN_AND_BOSSES.md) — 默认原版刷怪池、F8 控制台、五档出怪与三段式关底 V2
- [CUSTOM_ZOMBIES_CATALOG.md](docs/specs/CUSTOM_ZOMBIES_CATALOG.md) — 运河/鸭子/白骨岭/太极/僵王博士机制与死亡演出图鉴
- [IZOMBIE_SPEC.md](docs/specs/IZOMBIE_SPEC.md) — 「我是僵尸」肉鸽模式统一规格（含 V2-C 待办）
- [WORLD_TIME_WEATHER_SPEC.md](docs/specs/WORLD_TIME_WEATHER_SPEC.md) — 四季地图袋、24h 时间、`1♥` 重伤、主题天气节日与元素兜底
- [ITEMS_AND_CURSES_SPEC.md](docs/specs/ITEMS_AND_CURSES_SPEC.md) — 6 件高协同 DLC 饰品、6 件稀世爽剧引擎与 5 道 Boss 临终诅咒
- [UI_AND_MOBILE_SPEC.md](docs/specs/UI_AND_MOBILE_SPEC.md) — Android 15 适配、PvZ1 视觉母版四条硬标准与手机端存档迁移

### 3. 活跃设计与待排期 Backlog
- [2026-12-29-boss-elite-cc-resistance-design.md](docs/superpowers/specs/2026-12-29-boss-elite-cc-resistance-design.md) — Boss 与精英怪控制抗性机制设计（当日定稿）
- [FEATURED_CONTENT_PACK_V1.md](docs/backlog/FEATURED_CONTENT_PACK_V1.md) — 特色扩展内容包（5 植物 / 4 僵尸 / 6 饰品待排期）
- [SECRET_SEEDS_RECOVERY_IDEAS.md](docs/backlog/SECRET_SEEDS_RECOVERY_IDEAS.md) — 血月天气 / 周年大促 / 脆甲词缀等候选回收点子

### 4. 长期制作指南与历史归档
- [DOUBAO_TEXTURE_PROMPT_GUIDE.md](docs/guides/DOUBAO_TEXTURE_PROMPT_GUIDE.md) — 豆包 / Seedream 全品类贴图生图提示词指南
- `docs/archive/` — 只读历史归档（`audio_bgm_synth/`、`prototype_202609/`、`roadmaps_and_tasklists/`、`balance_history/`、`art_and_animation/`）

---

## 版权与合规提醒

仓库部分历史素材源自社区/反编译归档，**仅供个人学习研究与极小范围非商用试玩**，不得用于商业发行或公开发布含原版版权资产的构建包。
