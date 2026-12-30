# `pvz_rouge` 文档中心

本目录汇集项目现行权威规格、近期专项工程设计定稿、长期制作指南、待排期 Backlog 与历史归档。

## 文档分层与阅读优先级

1. **`specs/`（现行权威规格）**：已落地或正在维护的系统设计基准，排查现行规则优先查阅此目录。
2. **`superpowers/specs/`（专项工程设计定稿）**：按日期沉淀的单次专项重构 / UX / 机制设计方案，实施与验收以此为准。
3. **`guides/`（长期制作指南）**：跨版本复用的美术生成与批处理规范。
4. **`backlog/`（待排期候选）**：尚未排期或仅完成前期预研的内容点子，不代表当前已实装。
5. **`archive/`（只读历史归档）**：已完成、被替代或已合入 `specs/` 的旧稿，**仅作历史溯源，不得作为现行实现依据**。

---

## 1. 现行权威规格（`specs/`，10 篇）

| 文档 | 核心主题 | 状态说明 |
| --- | --- | --- |
| [STS_ROGUELIKE_OVERHAUL_SPEC_V1.md](specs/STS_ROGUELIKE_OVERHAUL_SPEC_V1.md) | 杀戮尖塔化改造（节点结构、商店促销、草坪药水等） | 已实装基线（Batch 1–4，含 2026-12-28 药水修订） |
| [BRAIN_BALANCE_CURRENT.md](specs/BRAIN_BALANCE_CURRENT.md) | 十个大脑的平衡审计与首轮增强基线 | 首轮增强已实装并由 `brain_buff_round1_suite.gd` 回归 |
| [WORLD_TIME_WEATHER_SPEC.md](specs/WORLD_TIME_WEATHER_SPEC.md) | 四季抽袋多地图、24h 现实时间、三大主题专属天气/节日、`1♥` 重伤机制 | 现行权威规格（核心模块已实装） |
| [ZOMBIE_SPAWN_AND_BOSSES.md](specs/ZOMBIE_SPAWN_AND_BOSSES.md) | 默认原版刷怪池、五档出怪分级、关底配置与调试切换 | 现行权威规格 |
| [CUSTOM_ZOMBIES_CATALOG.md](specs/CUSTOM_ZOMBIES_CATALOG.md) | 运河、鸭子、盘丝洞、白骨岭、中华园林与僵王博士机制及死亡演出图鉴 | 现行权威规格 |
| [ITEMS_AND_CURSES_SPEC.md](specs/ITEMS_AND_CURSES_SPEC.md) | 高协同 DLC 饰品、稀世爽剧引擎与 5 道 Boss 临终诅咒 | 已实装基线（现行道具总数以 `resources/items/*.tres` 为准） |
| [IZOMBIE_SPEC.md](specs/IZOMBIE_SPEC.md) | 「我是僵尸」肉鸽模式（双轨经济、升阶、炼金、实验室融合、三幕与 Boss） | Phase 1 / V2-A / V2-B 已实装；V2-C 待办 |
| [UI_AND_MOBILE_SPEC.md](specs/UI_AND_MOBILE_SPEC.md) | Android 15 适配、PvZ1 视觉母版标准、字号/对比度底线与手机端存档迁移 | 现行权威规格（真机导出需单独复验） |
| [WORLD_DLC_INTERFACE.md](specs/WORLD_DLC_INTERFACE.md) | PvZ2 风格世界 DLC（`.tres` / `.pck`）热插拔与无侵入扩展接口 | 现行接口规范 |
| [RUN_TELEMETRY.md](specs/RUN_TELEMETRY.md) | 本地 `user://telemetry/*.jsonl` 离线对局遥测字段与分析边界 | 已实装（纯本地不联网上传） |

---

## 2. 专项工程设计定稿（`superpowers/specs/`，3 篇）

| 日期 | 文档 | 核心主题 |
| --- | --- | --- |
| `2026-12-30` | [2026-12-30-stacked-plant-hp-ui-design.md](superpowers/specs/2026-12-30-stacked-plant-hp-ui-design.md) | 多植物堆叠分层血条、等阶盾牌去重、格子级统一详情卡（A+）与空手长按缺陷修复 |
| `2026-12-29` | [2026-12-29-boss-elite-cc-resistance-design.md](superpowers/specs/2026-12-29-boss-elite-cc-resistance-design.md) | Boss 与精英怪 R0–R4 控制抗性梯度、三轨解耦与动态破甲降抗设计 |
| `2026-12-29` | [2026-12-29-battle-hint-ux-redesign.md](superpowers/specs/2026-12-29-battle-hint-ux-redesign.md) | 战内提示「折中极简加强版」重设计（统一长按查看、紧凑魔药警示、右上单通道阅读泳道） |

---

## 3. 长期制作指南与待排期 Backlog

### 长期制作指南（`guides/`）
- [DOUBAO_TEXTURE_PROMPT_GUIDE.md](guides/DOUBAO_TEXTURE_PROMPT_GUIDE.md) — 豆包 / Seedream 全品类贴图生图参数、Prompt 模板与批处理规范。

### 待排期 Backlog（`backlog/`）
- [FEATURED_CONTENT_PACK_V1.md](backlog/FEATURED_CONTENT_PACK_V1.md) — 特色扩展内容包（5 植物 / 4 僵尸 / 6 饰品待排期，仅 `tidal_snapper` 预备贴图）。
- [SECRET_SEEDS_RECOVERY_IDEAS.md](backlog/SECRET_SEEDS_RECOVERY_IDEAS.md) — 彩蛋种子退役后的候选回收点子（血月天气、周年大促、脆甲词缀等）。

---

## 4. 只读历史归档（`archive/`）

> 以下目录均为只读历史记录，仅用于追溯设计演进或查找旧实验源码，**请勿将其数值或清单视为现行状态**。

| 子目录 | 文件数 | 内容范围 |
| --- | ---: | --- |
| `archive/art_and_animation/` | 2 | 历史豆包排期提示词表与 2D 僵尸动画方案对比 |
| `archive/audio_bgm_synth/` | 5 | 早期程序化合成 BGM 脚本归档（含 `.gdignore`，不参与导入与运行） |
| `archive/balance_history/` | 9 | V1/V2 与第 3–6 轮平衡调参审计及实施记录 |
| `archive/prototype_202609/` | 2 | 2026-09 原型期学习路线图与架构评审报告 |
| `archive/roadmaps_and_tasklists/` | 6 | 已完成或已并入 `specs/` 的阶段路线图、任务清单与彩蛋种子下线清单 |

---

## 5. 工程文档与项目专属 Skills

### 根级与测试/素材文档
- [../README.md](../README.md) — 项目总览、快速开始、键位表与双端打包
- [../AGENTS.md](../AGENTS.md) — 常驻开发规范、静态红线与统一运行入口
- [../tools/tests/README.md](../tools/tests/README.md) — 无头自动化测试套件运行与扩展约定
- [../assets/SOURCES.md](../assets/SOURCES.md) — 全量美术、音频与字体来源账本

### 项目专属 Skills（`.agents/skills/`）
- [godot-headless-qa](../.agents/skills/godot-headless-qa/SKILL.md) — Godot 4.7 无头 5 步验收与排查
- [pvz-content-authoring](../.agents/skills/pvz-content-authoring/SKILL.md) — 植物、僵尸、饰品、地图、Boss 与 World DLC 数据驱动创作
- [pvz-refactor](../.agents/skills/pvz-refactor/SKILL.md) — 保留行为的重构与 300 行热点脚本拆分
- [pvz-android-artboard](../.agents/skills/pvz-android-artboard/SKILL.md) — Android 真机分辨率离线画板渲染与 UI 巡检
- [pvz-gemini-art-pipeline](../.agents/skills/pvz-gemini-art-pipeline/SKILL.md) — Gemini 风格锁定批量生图、抠图与入库管线
- [pvz-zombie-animation](../.agents/skills/pvz-zombie-animation/SKILL.md) — 2D 僵尸精灵表与动画制作（Method 4C 锁脚烘焙、技能条、骨茬等）
