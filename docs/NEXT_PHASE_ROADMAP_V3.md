# pvz_rouge 下一阶段演进与分期路线图（V3 · 周末业余执行版）

> **状态**：`v0.5.0-rc1` 基线更新 · 已完成并发 **平衡 V2 P0（5 项规则基线）+ P1（P1.1 经济与 P1.2 通用强件/三线）** 落地与全量 QA（**1,415/1,415 项全通过、0 泄漏**），见 [battle_clock.gd](../scripts/core/battle_clock.gd)、[balance_v2_p0_test.gd](../tools/tests/balance_v2_p0_test.gd)、[balance_v2_p1_test.gd](../tools/tests/balance_v2_p1_test.gd)；**P2（节奏/事件/芯片）与 P3（困难/进阶/无尽 18 轮封顶）仍待实施**。  
> **排期口径**：周末/业余节奏（约 `6–10 小时/周`，以周末整块时间为主、工作日零散异步补图；按全职 10 周路线图 `2×` 缩放为 **20 周**，覆盖 `2026-12-19` ～ `2027-05-02`，春节前后额外预留 `1–2` 个周末弹性顺延；因 V2 P0+P1 已于 `2026-12-18` 提前合入，后续剩余工作量可压缩约 `3–4` 个周末）  
> **分发边界**：仅限 **3–8 名熟人/同好极小范围非商用私下试玩**（不公开分发、不上线商店、不开打赏/商业化；本周期不安排历史解包素材 `assets/pvz` 的全量替换）
> **第三批 P2 更新** · 本轮已接入升级四用途、六路线机制圣物、灰烬首领返阳、菌潮追伤 0.9%/360、大嘴花 9 秒、养料 25% 与四组事件调参。实验室采用 35G/150 经验，详见 [P2 实施记录](BALANCE_V2_P2_IMPLEMENTATION.md)。 全量 QA **1,466 项通过、0 失败、0 错误/泄漏**。波次节奏、事件类别权重与 P3 曲线继续保留后续待办。


---

## 1. 决策摘要（TL;DR）

### 1.1 优先「拓展 DLC」还是「完善现有玩法」？
**结论：优先完善现有玩法与核心闭环（约 `70%` 精力） > 盘活已完工的「盘丝洞」作为首个标杆 DLC（约 `30%` 精力） > 暂缓铺开其余未闭环新 DLC。**

核心原因不是“缺新内容”，而是当前已经出现显著的**内容沉没**与**产消失衡**：
1. **已有 `1/3` 僵尸（`15/45`）与 `3/4` 主题不可玩**：`res://dlc/worlds/` 尚未创建，[world_dlc_registry.gd](../scripts/dlc/world_dlc_registry.gd) 的 `get_playable_worlds()`、`get_coming_soon_worlds()` 与 `mount_pck_world()` 在整个 `scripts/` 下零调用，[hero_select_ui.gd](../scripts/ui/hero_select_ui.gd) 将初始主题写死为 `base_world.theme_id`（`day_frontyard`）。
2. **区分“盘活盘丝洞”与“继续扩雨林/园林/白骨岭”**：盘丝洞已具备 `9` 种专属僵尸、地图、主题、Boss 配置与双轨 BGM，开放它等于用最小成本打通世界 DLC 全链路；而继续投入其余 3 个新世界（即便 `inbox/` 已存有 15 张中式园林原图），在入口未通、规则未校平前只会继续堆高沉没库存。
3. **敌强我旧（攻防与信息结构倾斜）**：敌方已扩到 `45` 种，近期增量几乎全在僵尸侧；玩家侧 `35` 种植物中 DLC 专属为 `0`，新接口利用率偏低（`shell` 护盾壳仅 `pumpkin` 1 种、`upgrade_from` 紫卡仅 `gloom_shroom`/`winter_melon` 2 种、抛物线 3 种），且缺少僵尸图鉴与战后植物贡献统计，直接堆新怪只会放大“看不懂机制暴毙”的挫败感。

| 选项 | 短期玩家体感收益 | 沉没成本风险 | 对平衡与架构的影响 | 结论 |
| :--- | :--- | :--- | :--- | :--- |
| **A. 继续全速铺 Batch 3 新 DLC** | 极低（无入口不可玩） | 高（沉没僵尸突破 50%+） | 易撑爆 300 行红线，扰乱平衡归因 | **不推荐** |
| **B. 纯完善玩法，冻结所有 DLC** | 中高（主线体验提升） | 中（已完工的盘丝洞 9 怪继续闲置） | 多世界硬编码与挂载隐患延后暴露 | 次选 |
| **C. 先修规则校平衡，再开放「盘丝洞」作标杆试点，最后按需复制** | **最高**（主线耐玩 + 立刻盘活 9 怪 1 新世界） | **低**（优先兑现存量资产） | 先校尺子再接世界，沉淀零硬编码模板 | **采用本方案** |

### 1.2 平衡性调整与内容扩展：「分步推进」还是「同步进行」？
**结论：主线代码严格执行「门禁式分步推进」，豆包 Seedream 5.5 美术采用「异步缓冲产图」（只落盘 `tmp/素材合集/gemini/inbox/`，严禁在调参期并入代码与 `.tres`）。**

- **主线先校尺子再调参**：[BALANCE_DESIGN_V2.md](BALANCE_DESIGN_V2.md) 已定位 `5` 项尚未写入代码的底层规则差（见第 2.5 节）。规则口径未统一前同步扩新怪或调数值，无法区分胜率变化来自数值问题还是规则误差。
- **利用 `theme_tags` 天然隔离**：[zombie_dlc_catalog.gd](../scripts/zombies/zombie_dlc_catalog.gd) 与 `theme_tags` 已把 `pansidong` 等 DLC 僵尸与主线 `day_frontyard` 隔离。主线平衡收敛并通过 M2 门禁后，盘丝洞可作为独立隔离世界开放与单独调参，不污染主线对照样本。

### 1.3 待确认决策（Phase 3 前拍板）
> **[Phase 3 前拍板] `mist_night`（迷雾夜园）与 `frostbite_cave`（冰河冻土）是否在 Phase 3 与 `pansidong` 一并开放为可选世界？**  
> - **默认推荐**：Phase 3 **先仅开放 `pansidong` 作为独立 DLC 试点**，把有限的周末工时集中在“多世界去硬编码 + 选世界 UI + 盘丝洞 9 怪隔离调参”全链路打通，待流程稳定后再决定是否把 `mist_night` / `frostbite_cave` 纳入独立世界或继续保留在基础三幕轮换中。

---

## 2. 当前版本四维基线（截至 2026-12-18）

### 2.1 内容规模盘点

| 资产/模块维度 | 仓库存量 | 当前玩家可达 | 沉没/待接入明细与关键位置 |
| :--- | :---: | :---: | :--- |
| **植物**（`resources/plants/`） | **35** | 35（受主题/禁用限制） | 绿 14 / 蓝 12 / 紫 7 / 传奇 2；`shell` 仅 1 种（`pumpkin`）、`upgrade_from` 仅 2 种（`gloom_shroom` / `winter_melon`）、抛物线仅 3 种；**DLC 专属植物 0** |
| **僵尸**（`resources/zombies/`） | **45** | 24 主线 + 6 水路（仅无尽运河） | **15 种不可达（占 `33.3%`）**：`pansidong` 9、`rainforest` 2、`chinese_garden` 2、`baiguling` 2 |
| **饰品 / 圣物 / 英雄 / 大脑** | 41 饰品 / 6 英雄 / 10 大脑 | 全部接入 | 另在 [BALANCE_DESIGN_V2.md](BALANCE_DESIGN_V2.md) 登记 17 件首领圣物与 6 路线体系 |
| **主题**（`resources/themes/`） | **4** | **1**（`day_frontyard`） | `mist_night`、`frostbite_cave`、`pansidong` 均标 `is_dlc = true`；`res://dlc/worlds/` 缺失；[world_dlc_registry.gd](../scripts/dlc/world_dlc_registry.gd) 未被选关流程调用 |
| **地图 / 无尽场景** | 5 地图（均 `5×9`）/ 6 场景 | 常规 + 6 无尽场景 | `pansidong_cavern` 未开放；`pool_canal_5row` 仅在 [travel_scene_catalog.gd](../scripts/roguelike/travel/travel_scene_catalog.gd) 中出现 |
| **背景 / 音频 / Shader** | 16 背景 / 27 BGM / 111 SFX / 6 Shader | 音频已接线 | 4 张 DLC 背景、2 张屋顶、2 张 6 行泳池未用；4 组世界 BGM 含 `*_bass.ogg`（全库共 7 组 `*_bass.ogg`）已在 [audio_manager.gd](../scripts/audio/audio_manager.gd) 与 [bgm_layer_controller.gd](../scripts/audio/bgm_layer_controller.gd) 注册 |
| **待入库原图**（`inbox/`） | — | — | 批次 1 修补 **2 张**（`B1-01` 雨林图腾、`B1-02` 铜盔深潜去盔）+ 中式园林 **15 张**（`dlc_props_garden` 3 + `zombies_custom_garden` 12） |

### 2.2 玩法深度现状
- **已建成强骨架**（参见 [ROGUELIKE_PLAYABILITY_ROADMAP_V2.md](ROGUELIKE_PLAYABILITY_ROADMAP_V2.md)）：P0–P3 复玩框架已落地——三幕 8 层平面无交叉 DAG、10 大脑 × 6 专精流派、8 套主题敌人编队、商店第 0 格前瞻对策、18 个去重/条件/跨幕链事件、5 级结构性进阶、60 枚印章、13 项零数值成就、预设/每日挑战与局级种子；P4 旅行无尽已上 6 场景。
- **4 处核心短板**：
  1. **横向构筑钩子偏薄**：双核共振已有 7 组（[duo_synergy_service.gd](../scripts/roguelike/duo_synergy_service.gd) 3 组 + [duo_synergy_effects.gd](../scripts/roguelike/duo_synergy_effects.gd) 4 组，其中弹幕仅 1 组）、单卡铭文仅 3 条、紫卡升级 2 种、护盾壳 1 种，中后期容易滑回纯粹数值堆叠。
  2. **局内/战后可读性不足**：此前仅有 [plant_almanac_overlay.gd](../scripts/ui/plant_almanac_overlay.gd)（W5 已补齐 [zombie_almanac_overlay.gd](../scripts/ui/zombie_almanac_overlay.gd)）；原 V2 设想的「战后植物贡献统计」经 2026-12-18 拍板**取消/不做**，把精力集中到构筑钩子与波次/无尽调优。
  3. **多世界逻辑仍存在硬编码**：[environment_controller.gd](../scripts/maps/environment_controller.gd)、[environment_service.gd](../scripts/maps/environment_service.gd)、[zombie_queue_builder.gd](../scripts/core/zombie_queue_builder.gd)、[travel_run_service.gd](../scripts/roguelike/travel/travel_run_service.gd) 仍直接判断 `mist_night` / `frostbite_cave`；[boss_roster_catalog.gd](../scripts/roguelike/boss_roster_catalog.gd) 也仅按 `1/2/3` 幕映射 6 位首领，尚未按 `theme_id` 分发 `pansidong_queen`。
  4. **动画精致度存在分化**：运河 5 怪与盘丝洞 Wave 2 定制怪受限于单张立绘源图，目前为 4 帧轻晃 + ROI 裁切部件，与 `.reanim` 骨骼僵尸及双帧行走的蛛母存在观感落差（可后续按需补图，不阻塞玩法验证）。

### 2.3 玩家反馈与证据边界
- **无外部真人样本**：仓库与 [BALANCE_DESIGN_V2.md](BALANCE_DESIGN_V2.md) 均明确确认——当前**零真人通关样本、零在线遥测数据**。
- **工具链现状**：[battle_metrics_service.gd](../scripts/roguelike/battle_metrics_service.gd) 仅在内存中保存最近 `30` 场战斗摘要并 `print` 单行日志，不会落盘 JSONL，也不追踪商店/战利品「展示—拿取—跳过」决策；根目录也尚无 `export_presets.cfg`，未能直接导出供熟人试玩的桌面压缩包。
- **已有内部反馈信号**：集中于 UI 可读性（如 `4b2602e` 修复选卡重叠与层级遮挡）、美术透视与比例规范（运河怪体型与白洞、雨林图腾前戴视角、对齐检查图语义标注），以及推荐文案一致性（[deck_advisor.gd](../scripts/roguelike/deck_advisor.gd) 曾误引不存在的“缠绕水草”）。

### 2.4 开发资源与工程水位
- **开发构成与节奏**：`1` 名核心开发者（`FL`）+ AI 辅助编码/策划 + 豆包 Seedream 5.5 异步出图；全库共 `50` 次提交（`2026-09-02` 至今），其中 `2026-12-10` ～ `12-18`（9 天）产出 `33` 次高密度提交。后续按周末业余节奏推进，必须避免高强度冲刺导致返工或倦怠。
- **工程健康度**：
  - ✅ **良好基线**：全脚本零 `TODO/FIXME`；[event_bus.gd](../scripts/core/event_bus.gd) 信号 `11/15`（尚余 4 槽）；最新 `qa_check.ps1` **1,466/1,466 项全通过、0 泄漏**。
  - ⚠️ **高紧绷水位**：`252` 个 `.gd` 脚本（含 [battle_clock.gd](../scripts/core/battle_clock.gd)、W2 拆分 5 Helper、W4 遥测、W5 图鉴/速查卡、天气扩展及第三批 P2 服务类，全库 `≤ 299L`）中 **`36` 个 `≥ 260` 行、`19` 个 `≥ 285` 行**，其中 **`10` 个仍在 `295–299` 行**（[placement_preview.gd](../scripts/ui/placement_preview.gd) 与 [shop_ui_renderer.gd](../scripts/ui/shop_ui_renderer.gd) 为 `299/300`；原 W2 5 个热点已压至 `179–225L`）。
  - ⚠️ **单体测试文件与归档收口**：[test_runner.gd](../tools/tests/test_runner.gd) 已达 `5,700+` 行，新测试统一拆入独立脚本（如 `balance_v2_p0_test.gd`、`balance_v2_p1_test.gd`、`balance_v2_p2_test.gd`、`run_telemetry_test.gd`、`phase1_w5_suite.gd`）；Phase 0–W2 已按专题提交归档。

### 2.5 为何先校尺子再调参（V2 5 项规则差：已于 `v0.5.0-rc1` 落地修复并保留对照）
以下 `5` 项规则差在最初基线评估时尚未合入，**现已于 `2026-12-18`（`v0.5.0-rc1`）落地修复并由 [balance_v2_p0_test.gd](../tools/tests/balance_v2_p0_test.gd)（`BalanceV2P0Test`）回归锁定**，此处保留记录作对照：
1. **金币与经验抽样倍率脱节**：[balance_monte_carlo.gd](../tools/tests/balance_monte_carlo.gd) 仍使用全局层数与旧幕倍率 `1.35/1.65/1.95`（F18 第 4 列普通 B 级算出 `220.35G`，实战 [tower_act_config.gd](../scripts/roguelike/tower_act_config.gd) 为 `65G`）。
2. **首领转阶段分母偏置**：[boss_fsm_controller.gd](../scripts/boss/boss_fsm_controller.gd) 使用基础血甲乘自定义倍率，未计入 `giant` 1.35× 等词缀放大，默认 `65%/30%` 阈值实际落到约 `48.1%/22.2%`。
3. **战斗冷却与缓时倍率混淆**：[build_combat_engine.gd](../scripts/roguelike/build_combat_engine.gd) 与 [build_combat_offense.gd](../scripts/roguelike/build_combat_offense.gd) 的 `1.5s` 冷却按墙钟判定，在 `0.3×` 战术缓时下仅相当于 `0.45` 战斗秒。
4. **事件/经验效果脱钩**：[map_event_catalog_ext.gd](../scripts/roguelike/map_event_catalog_ext.gd) 菌毯残迹写入 `cooldown_reduction = 0.08` 尚无消费处；波次经验预览与结算存在口径差。
5. **不可用的高稀有度候选**：[loot_rarity_helper.gd](../scripts/roguelike/loot_rarity_helper.gd) 自 F8 起放开无底卡传奇，但 [cell_slot_helper.gd](../scripts/maps/cell_slot_helper.gd) 仍要求场上已有前置底卡方可种植。
- **另需隔离无尽曲线**：[travel_difficulty_service.gd](../scripts/roguelike/travel/travel_difficulty_service.gd) 在旅行无尽第 100 轮预算补偿裁剪前倍率已叠加至约 `470.55×`，其独立试验必须与三幕主线彻底拆开。

---

## 3. 20 周分阶段计划（2026-12-19 ～ 2027-05-02 · 周末业余版）

> **节奏约定**：按 **6–10 小时/周**（每周六/日集中推进 + 工作日最多 1–2 次豆包异步生图）排期；每个周末尽量对应可独立验收、可单独 `git commit` 的原子切片；**2027 年初春节前后预留 `1–2` 个周末弹性顺延**。**未通过上一阶段关键门禁，不得进入下一阶段。**（注：由于平衡 V2 P0+P1 已于 `2026-12-18` 提前落地，Phase 1–2 剩余实际工作量可压缩约 `3–4` 个周末——Phase 1 聚焦拆薄 5 个高危脚本 + `RunTelemetryService` 遥测 + 僵尸图鉴；Phase 2 聚焦构筑钩子 + V2 P2/P3 + 熟人封测，已取消「战后植物贡献统计」，详见 [PHASE2_TASKLIST.md](PHASE2_TASKLIST.md)。）

### 3.1 总体路线图总览

| 阶段 | 优先级 | 时间窗口（周次） | 预计投入 | 核心目标 | 里程碑 | 关键放行门禁（Gate） |
| :--- | :---: | :--- | :---: | :--- | :---: | :--- |
| **Phase 0：收口与发包就绪** | **P0** | `12/19 – 12/20`（W1） | 1 周末（4–6h） | 清理 185 项积压并打 tag；拍板 `B1-01`/`B1-02`；跑通 Windows 打包 | **M0** `v0.5.0-rc1` | `git status` 干净；`export_presets.cfg` 导出包启动正常；`inbox/` 园林 15 图冻结 |
| **Phase 1：校尺子与降风险** | **P0** | `12/21 – 01/17`（W2–W5） | 4 周末（24–36h） | 修齐 V2 P0 5 项规则差、JSONL 本地遥测、僵尸图鉴、拆薄 5 个红线脚本 | **M1** `v0.5.1` | 5 项规则差归零；每档 1 万屏非法候选 `= 0`；5 个高危脚本全部 `≤ 250L` |
| **Phase 2：玩法补强、平衡 V2 与熟人首测** | **P0** | `01/18 – 02/28`（W6–W11，含春节缓冲） | 6 周末（36–54h） | 分批调参 P1–P3、构筑钩子扩容、3–8 名熟人首轮私发试玩（[PHASE2_TASKLIST.md](PHASE2_TASKLIST.md)） | **M2** `v0.6.0-beta` | 回收 `≥ 40–80` 局 JSONL（其中 `≥ 15` 局通关）；首进店买得起率 `≥ 80%`；无统治路线 |
| **Phase 3：盘活标杆 DLC「盘丝洞」** | **P1** | `03/01 – 04/04`（W12–W16） | 5 周末（30–45h） | 消除多世界硬编码、接通 `WorldDLCRegistry` 与选世界 UI、盘丝洞隔离调参+二测 | **M3** `v0.7.0` | 沉没僵尸率 `33.3% → 13.3%`；盘丝洞全链路通关/存读档 `0` 崩溃；主线抽样影响 `= 0` |
| **Phase 4：按需复制后续 DLC** | **P2** | `04/05 – 05/02+`（W17–W20+） | 4 周末/首座 | 门禁触发后按模板上「中式园林」（15 图就绪），后续排雨林/白骨岭 | **M4** `v0.8.0+` | 新增世界核心代码硬编码改动 `= 0`；主线胜率波动 `≤ ±3pp` |

### 3.2 分周末切片执行计划

#### Phase 0｜收口与冻结（P0 · W1 · `2026-12-19` – `12-20` · M0 `v0.5.0-rc1`）
- **W1（收口周）**：
  - [x] 分专题拆分提交并发前的运河/雨林图腾修复、盘丝洞 DLC、平衡 V2 P0+P1 与文档，并打 `v0.5.0-rc1` tag（[canal_zombies_lineup.png](images/canal_zombies_lineup.png) 因仍是旧抠图白洞与旧比例，暂不提交待后续重跑刷新）。
  - [x] 目检 `inbox/` 批次 1：`B1-01`（`prop_rainforest_totem.png` 决定暂保留现行前后分层帽檐版，带裂纹且已贴头）与 `B1-02`（`canal_diver_bare.png` 目检合格，下半身像素锁死 `IoU = 0.9696`，顺延至 Phase 2 护甲迭代接线）。
  - [ ] `export_presets.cfg` 已在本地生成（`.gitignore` 忽略），待 Godot 编辑器安装 `4.7.2.stable` 导出模板后完成首次 Windows 打包冒烟。
  - [x] 冻结 `inbox/` 中式园林 `15` 张原图（`dlc_props_garden` 3 + `zombies_custom_garden` 12），暂不进代码。

#### Phase 1｜规则修偏、可观测性与脚本减压（P0 · W2–W5 · `2026-12-21` – `2027-01-17` · M1 `v0.5.1`）
> **铁律**：本阶段**只修规则口径与信息呈现，不动全局数值强度**。（P0 规则修复已提前完成，本阶段重心聚焦拆薄脚本、遥测落盘与图鉴引导。）
- **W2（拆薄红线脚本 + 测试分流 · 已完成）**：
  - [x] 使用 `pvz-refactor` 拆薄 5 个高危脚本并全部压至 `≤ 225` 行：
    - [map_encounter_builder.gd](../scripts/roguelike/map_encounter_builder.gd)（`299L → 194L`）→ 抽离 [map_encounter_text_helper.gd](../scripts/roguelike/map_encounter_text_helper.gd)（`115L`）
    - [brain_trait_runtime.gd](../scripts/roguelike/brain_trait_runtime.gd)（`299L → 221L`）→ 抽离 [brain_trait_ocd_helper.gd](../scripts/roguelike/brain_trait_ocd_helper.gd)（`108L`）
    - [map_event_service.gd](../scripts/roguelike/map_event_service.gd)（`299L → 179L`）→ 抽离 [map_event_reward_helper.gd](../scripts/roguelike/map_event_reward_helper.gd)（`139L`）
    - [tactical_controller.gd](../scripts/core/tactical_controller.gd)（`298L → 225L`）→ 抽离 [tactical_skill_helper.gd](../scripts/core/tactical_skill_helper.gd)（`92L`）
    - [hud.gd](../scripts/ui/hud.gd)（`298L → 219L`）→ 抽离 [hud_widget_helper.gd](../scripts/ui/hud_widget_helper.gd)（`94L`）
  - [x] 已在 [tools/tests/README.md](../tools/tests/README.md) 确立测试拆分约定：禁止继续往 `5,700+` 行的 [test_runner.gd](../tools/tests/test_runner.gd) 追加大段新测试函数，新系统/新 DLC 测试统一新建独立 `tools/tests/*_suite.gd` / `*_test.gd`。
- **W3（平衡 V2 P0.1：统一结算与战斗计时口径 · 已完成）**：
  - [x] 修复 [balance_monte_carlo.gd](../tools/tests/balance_monte_carlo.gd) 与 [tower_act_config.gd](../scripts/roguelike/tower_act_config.gd) 口径一致，并支持地图真实路线抽样模式（`schema = "balance_p3_v2"`，`f18_col4_calm_b = 65G`）。
  - [x] 修复 [boss_fsm_controller.gd](../scripts/boss/boss_fsm_controller.gd) 转阶段分母（词缀生效、首次受伤前锁初始血甲）。
  - [x] 引入 [battle_clock.gd](../scripts/core/battle_clock.gd)，将 [build_combat_engine.gd](../scripts/roguelike/build_combat_engine.gd) 与 [build_combat_offense.gd](../scripts/roguelike/build_combat_offense.gd) 的墙钟 `1.5s` 改为战斗秒累计（暂停不计时）。
  - [x] 接通 [map_event_catalog_ext.gd](../scripts/roguelike/map_event_catalog_ext.gd) 菌毯 `cooldown_reduction = 0.08` 消费链，对齐波次经验预览与实际结算。
- **W4（平衡 V2 P0.2 过滤已完成 · 补齐离线 JSONL 遥测）**：
  - [x] 统一商店与战利品（含刷新与推荐位）对无底卡传奇、满槽、禁产阳、满阶及数值上限的过滤规则，确保零非法选项（已由 `BalanceV2P0Test` 覆盖）。
  - [x] 基于 [battle_metrics_service.gd](../scripts/roguelike/battle_metrics_service.gd) 新增独立 `RunTelemetryService` 与 [run_telemetry_menu_helper.gd](../scripts/ui/run_telemetry_menu_helper.gd)，将每局元信息（版本/种子/大脑/主题/难度/进阶）、每屏**候选/拿取/跳过**、商店余额、事件分支与死前层数追加写入 `user://telemetry/<run_id>.jsonl`，在主菜单左下角新增「打开对局日志目录」。
  - 已接入 [RunTelemetryService](../scripts/roguelike/run_telemetry_service.gd)、主线/旅行存档续写与主菜单日志目录入口，记录范围和分析口径见 [本地对局日志](RUN_TELEMETRY.md)，专项回归见 [run_telemetry_test.gd](../tools/tests/run_telemetry_test.gd)（最新合并 QA **1,466/1,466** 项全通过）。
- **W5（玩家侧可读性补齐 · 代码与抽样已完成，待导出模板实机冒烟）**：
  - [x] 新增「僵尸图鉴」弹窗（[zombie_almanac_overlay.gd](../scripts/ui/zombie_almanac_overlay.gd)，`240L`，全量 45 僵尸立绘与弱点对策，与植物图鉴互切并接入暂停菜单），减少盲打挫败。
  - [x] 补 1 页极简核心机制提示卡（[core_guide_overlay.gd](../scripts/ui/core_guide_overlay.gd)，`98L`，覆盖大脑规则、专精觉醒、地形适应、余阳与动态快捷键及本地日志说明）。
  - [x] 候选与抽样验证已通过（[phase1_w5_suite.gd](../tools/tests/phase1_w5_suite.gd) 400 次轻量非法候选抽样 0 非法，另见 [balance_v2_p2_test.gd](../tools/tests/balance_v2_p2_test.gd) 1 万屏四用途抽样）。
  - [ ] 安装 Godot `4.7.2.stable` 导出模板后完成首个打包导出实机冒烟并打 `v0.5.1` tag。

#### Phase 2｜玩法补强、平衡 V2 调参 & 熟人首轮封测（P0 · W6–W11 · `2027-01-18` – `2027-02-28` · M2 `v0.6.0-beta`）
> **调度策略**：`P1.1` / `P1.2` 与第三批 `P2` 构筑/事件调参已提前落地并由 `BalanceV2P1Test` / `BalanceV2P2Test` 回归锁定；[PHASE2_TASKLIST.md](PHASE2_TASKLIST.md) 的 `B → A(10双核) → C(18轮纯数值封顶) → D(体检去重)` 已全部完成（全量 QA **1,503/1,503** 项通过），单卡铭文扩容与旅行无尽 6 轮额外子系统按精简原则取消；当前剩余焦点为按需补卡与熟人首测。封测回收窗口允许跨越春节（不强行按周赶工，保证反馈样本量）。
- **W6（经济 P1.1 已完成 · 战后植物贡献统计已取消）**：
  - [x] 落地 `P1.1`（雪人递减/上限、利息剥离、守财奴×阳能上限等经济止血改动，见 [balance_v2_p1_test.gd](../tools/tests/balance_v2_p1_test.gd)）。
  - [x] ~~落地 V2 路线图暂缓项「**战后植物贡献统计**」~~（已按 `2026-12-18` 决定取消/不做，见第 5.2 节与 [PHASE2_TASKLIST.md](PHASE2_TASKLIST.md)）。
- **W7（通用强件 P1.2 已完成 · 横向构筑钩子扩充）**：
  - [x] 落地 `P1.2`（香炉、引信盒、锐利尖刺、三线射手、棱镜/露珠等通用强件与花瓣/金杯平衡）。
  - [x] 扩充双核共振（Batch A 精简版，`d4ac4f2` 确认 QA 1,492 项通过）：**+3 组双核共振**（`7 → 10` 组）；单卡铭文扩容已取消/回退并保持现有 `3` 条，详见 [PHASE2_TASKLIST.md](PHASE2_TASKLIST.md)。
- **W8（第三批 P2 构筑/事件已完成 · 剩余节奏与 P3/发包）**：
  - [x] 落地**第三批 P2 构筑与事件调参**（升级四用途、六路线机制圣物、灰烬首领返阳、菌潮追伤、大嘴花 9 秒与四组事件，详见 [BALANCE_V2_P2_IMPLEMENTATION.md](BALANCE_V2_P2_IMPLEMENTATION.md) 与 [balance_v2_p2_test.gd](../tools/tests/balance_v2_p2_test.gd)）。
  - [x] 调优波次节奏与全局事件类别权重（[PHASE2_TASKLIST.md](PHASE2_TASKLIST.md) Batch B · 已完成，`63512d2` 全量 QA **1,479/1,479** 通过）。
  - [x] 落地精简版 Batch C（旅行无尽 18 轮纯数值封顶：普补 `≤ 2.2×`、首领本体 `≤ 1.4×`、基础封顶 `17.46` / 独立 Boss `19.0`，不叠造禁区/周期契约）与 Batch D（困难/进阶体检与休整回血去重），全量 QA **1,503/1,503** 通过（见 [PHASE2_TASKLIST.md](PHASE2_TASKLIST.md) Batch C/D）。
  - [ ] 视需要补齐 1–2 张玩家侧高价值植物（如水路功能卡或 `shell`/`upgrade_from` 卡），可选顺手接通 `canal_diver_bare` 破甲态。
  - [ ] 导出 `v0.6.0-alpha` Windows ZIP，私发 **3–8 名熟人/同好** 并附第 4.2 节 5 问短问卷。
- **W9–W11（春节弹性窗 + 熟人试玩回收与两轮小步热修）**：
  - 预留 3–4 个自然周让熟人零散游玩（含春节假期缓冲），回收 `user://telemetry/*.jsonl` 与文字反馈。
  - 编写 Python 分析脚本汇总卡/饰品拿取率、各幕死亡点与 Wilson 区间；针对最突出的卡关点或断层做 1–2 轮小步调优，最终确认 **M2 `v0.6.0-beta`** 放行。

#### Phase 3｜盘活标杆 DLC「盘丝洞」与世界入口闭环（P1 · W12–W16 · `2027-03-01` – `2027-04-04` · M3 `v0.7.0`）
- **W12（消除多世界硬编码）**：
  - 收敛 [environment_controller.gd](../scripts/maps/environment_controller.gd)、[environment_service.gd](../scripts/maps/environment_service.gd)、[zombie_queue_builder.gd](../scripts/core/zombie_queue_builder.gd)、[travel_run_service.gd](../scripts/roguelike/travel/travel_run_service.gd) 中针对 `mist_night` / `frostbite_cave` 的主题名硬编码，改为读取 `ThemeData` / `BattleMapData` 属性。
  - 为 [boss_roster_catalog.gd](../scripts/roguelike/boss_roster_catalog.gd) 增加按 `theme_id` 查找接口，确保盘丝洞 Boss 正确调度 `pansidong_queen` 及蛛群护卫。
- **W13（世界挂载包 + 选角台世界选择 UI）**：
  - 创建 `res://dlc/worlds/pansidong.tres`（[world_dlc_package.gd](../scripts/dlc/world_dlc_package.gd)），并结合 Phase 3 前拍板决定是否同步开放 `mist_night` / `frostbite_cave`。
  - 新增 `HeroSelectWorldHelper`（保持 [hero_select_ui.gd](../scripts/ui/hero_select_ui.gd) 低于 300 行），接入 `WorldDLCRegistry.get_playable_worlds()` 与 `get_coming_soon_worlds()`（未开放世界灰显预告），实测一次 `user://dlc/worlds/*.pck` 热挂载。
- **W14（盘丝洞玩家侧配套与专属调节）**：
  - 为盘丝洞配套 **1–2 件专属饰品或 1 张强交互植物**（围绕清蛛丝/绕重盾/防悬丝），避免仅堆敌方机制。
  - 单独调校盘丝洞 9 怪（[zombie_pansidong_traits.gd](../scripts/zombies/zombie_pansidong_traits.gd) 中的 `rappler` 悬丝 `Line2D` 与高坚果拦停、`guard` 720 甲绕盾节奏、`shaman` 召唤与回复上限、`queen` 血甲/三阶段曲线）。
- **W15–W16（盘丝洞熟人二测 + M3 收口）**：
  - 向熟人发出 `v0.7.0-rc` 试玩盘丝洞新世界，回收 JSONL 验证通关曲线与存档往返无误后打 **M3 `v0.7.0`**。

#### Phase 4｜按需复制后续 DLC（P2 · W17–W20+ · `2027-04-05` – `2027-05-02+` · M4 `v0.8.0+`）
- **启动门禁**：仅当 M2 与 M3 全部达标，且熟人试玩反馈明显指向“期待更多世界场景”而非“核心手感和平衡仍需返工”时开启。
- **推荐排序（每次仅推 1 个世界 + 1 周隔离调参）**：
  1. **中式园林（`chinese_garden`，W17–W20）**：`inbox/` 已就绪 15 张原图，加已有 `garden_lantern`/`garden_official` 与 `lawn_chinese_garden.jpg` / `world_chinese_garden.ogg`，边际开发成本最低。
  2. **热带雨林（`rainforest`）**：补齐批次 3A 剩余原图后按模板接线。
  3. **白骨岭（`baiguling`）**：先用 1–2 张样图验证 `#FF00FF` 品红抠图 + 去溢色工具链，再整批导入。
- **单世界强制 6 件套标配**：独立 `RefCounted` Trait Helper + `BossRosterCatalog` 专属条目 + **≥ 1–2 个玩家侧新植物/饰品/机制互动** + `WorldDLCPackage` `.tres` + 僵尸图鉴词条 + 独立 `*_suite.gd` 测试文件。

#### 异步美术缓冲线（工作日闲暇 + 豆包 Seedream 5.5）
- 仅在**不挤占周末代码调试窗口**的前提下，用豆包低频补齐 [DOUBAO_ART_PROMPTS.md](DOUBAO_ART_PROMPTS.md) 剩余 `18` 项（`todo=18`）与 Phase 2–3 所需玩家侧新植物/饰品原图。
- **铁律**：全部只保存到 `tmp/素材合集/gemini/inbox/`，由周末代码环节统一按节奏抠图接线，绝不在平衡窗口直接写入 `assets/` 或 `resources/`。

---

## 4. 量化评估指标与熟人封测闭环

### 4.1 核心 KPI 评估表

> 说明：因当前为 3–8 名熟人极小范围试玩，无法凑齐千局真人数据；本表采用 **「离线自动化大样本初筛 + 熟人 40–80 局实玩定量/定性复核」** 双口径，避免对着 2 局个人体验过度调参。

| 分类 | 指标项 | 校验方式 | 目标阈值 / 放行标准 |
| :--- | :--- | :--- | :--- |
| **规则与平衡** | 规则口径一致性 | 固定输入 `F1/4/7/8/11/14/15/18/21` + 倍速回放 | 抽样与实战收益逐项相等；`0.3×/1×/2×` 触发次数差 `= 0` |
| | 非法候选率 | 1 万屏（暗夜/满槽/禁产阳/零底卡）抽样 | 非法候选 `= 0`；空池兜底 100% 可领取 |
| | 经济可达性 | 离线抽样 + JSONL 统计 | 首进店至少买得起 1 件有效商品 `≥ 80%`；P1.1 后高收入 P90 降 `10%–20%`、中位数变动 `≤ 10%` |
| | 路线与卡组分化 | 自动化六路线验证 + 熟人 JSONL 汇总 | 六路线均留存“无指定紫/传卡”通关验证；自由局不出现单路线使用率 `> 35%` 且胜率领先 `> 5pp` |
| | 无尽长线收敛 | 独立无尽脚本 + P3 实测 | 18 轮后普通怪裁剪补偿 `≤ 2.2×`、Boss `≤ 1.4×`；连续两周期 Boss 击杀中位数在 `45–180s` |
| **节奏与深度** | 战斗与单局时长 | `BattleMetricsService` / JSONL | 普通战 `60–100s`、精英战 `100–150s`、Boss 战 `150–220s`、三幕通关 `25–40min` |
| | 构筑成形度 | JSONL Act I 末持卡标签统计 | Act I 结束有明确主路线倾向 `≥ 80%` |
| | 机制可读性 | 熟人 5 问短问卷 | 图鉴上线后“因完全看不懂敌方机制暴毙”的主诉明显下降 |
| **DLC 闭环** | 沉没僵尸消化率 | `resources/zombies/*.tres` 可达比例 | `15/45`（`33.3%`）→ M3 `6/45`（`13.3%`）→ M4 `~0%` |
| | 架构扩展纯净度 | Phase 4 新增世界改动审计 | 核心代码（`core/`、`maps/`、`ui/`）硬编码改动点 `= 0` |
| | 隔离安全性 | 主线固定种子抽样对比 | 接入盘丝洞后 `day_frontyard` 主线抽样/胜率分布变化 `= 0` |
| **工程与质量** | 静态与无头测试 | `.agents/skills/godot-headless-qa/scripts/qa_check.ps1` | 全量 PASS（0 error、0 ObjectDB 泄漏）；`EventBus` 信号 `≤ 15` |
| | 脚本行数健康度 | 脚本行数审计 | 高危 5 脚本 `≤ 250L`；全库零脚本 `> 300L`；`≥ 290L` 数量持续下降 |

### 4.2 熟人封测分发与回收工作流（零服务器、轻量化）
1. **打包分发**：通过 `export_presets.cfg` 导出纯本地绿色压缩包（如 `pvz_rouge_v0.6.0-alpha_win64.zip`），仅点对点私发给熟人/同好并附一句版本号提示。
2. **数据回收**：玩家结束试玩或触发异常后，点击主菜单/设置内的「打开日志目录」（定位到 `user://telemetry/`），将最新的 `.jsonl` 文件直接发回即可；文件只记录局内数值、卡牌选择与战斗耗时，**不采集任何设备/个人信息**。
3. **5 问极简反馈模板**（附在 ZIP 说明里，降低熟人填写负担）：
   - ① 本次玩到印象最深/最爽的一套搭配是什么？
   - ② 哪个僵尸、词缀或 Boss 最让你“莫名其妙就死了 / 看不懂怎么打”？
   - ③ 觉得哪一幕、哪一类节点（普通/精英/事件/商店/Boss）最憋屈或太简单？
   - ④ 一整局三幕下来，节奏觉得太赶、刚好还是太拖？
   - ⑤ 如果明天更新一个小补丁，你最想立刻看到什么改动？

---

## 5. 风险控制、合规边界与质量保证

### 5.1 关键风险登记表

| 风险项 | 当前水位/触发信号 | 预防与缓解措施 | 兜底/回滚手段 |
| :--- | :--- | :--- | :--- |
| **300 行红线连环爆仓** | `41` 个 `≥260L`、`15` 个 `295–299L` | Phase 1 先拆薄 5 个最热脚本；后续新功能全部下沉 `RefCounted` Helper | `qa_check.ps1` 硬拦截，超限禁止合入 |
| **调参期并入新内容导致归因失效** | 同时改公式与上新怪 | 严格 M1→M2→M3 门禁；每个改动包单变量开关、独立 commit | 按 commit / tag 一键对比或回退 |
| **185 项积压与外部并行覆盖** | 工作区 185 项未提交；曾出现外部改动 [canal_zombies_lineup.png](images/canal_zombies_lineup.png) | Phase 0 立即分类 commit + tag；严守「豆包只写 `inbox/`，代码只走 Git」 | 每次 commit 前强制核对 `git diff --cached --name-only` |
| **历史原版解包素材版权边界** | `assets/pvz` 存在历史解包资产（[PROFESSIONAL_REVIEW.md](PROFESSIONAL_REVIEW.md) 第 4 节） | **仅限熟人非商用试玩**：不公开传播、不商业变现；持续更新 [SOURCES.md](../assets/SOURCES.md) 登记新增授权 | 若未来转向公开发布，先触发“资产清权与原创重绘替代”前置里程碑，再对外分发 |
| **周末断档与范围蔓延倦怠** | 单人业余 `6–10h/周` 易被大重构或堆世界拖垮 | 按周末小切片交付；严守第 5.2 节「不做清单」；春节预留缓冲 | 优先顺延 Phase 4（少上几个世界），绝不砍 P0 规则修复与 QA |
| **无头测试看不见视觉与体感 bug** | `test_runner.gd` 5,720L 但不校验穿帮 | 视觉类改动必须目检拼图（叠加对齐检查图显式标明用途）；新测试独立建 `*_suite.gd` | 每个打包里程碑前执行 10 分钟实机冒烟清单 |
| **旧存档/DLC 热挂载兼容崩坏** | 新增 `@export` 或世界字段引发反序列化失败 | 所有新增 `@export` 必带默认值；为 [run_save_service.gd](../scripts/roguelike/run_save_service.gd) 与 [travel_save_service.gd](../scripts/roguelike/travel/travel_save_service.gd) 补旧档兼容测试 | 读档版本不匹配时安全备份旧档并回退新开局，不卡死主菜单 |
| **白骨岭 `#FF00FF` 品红抠图溢色** | 批次 3C 采用品红底色 | Phase 4 先拿 1–2 张样图单测色度键 + 去溢色参数，达标后再批处理 | 溢色顽固时回退改用豆包常规底色或手动二次精修阈值 |

### 5.2 本 20 周明确「不做清单」（守住业余精力边界）
- **不做** `6×9` 泳池网格重构（坚持现有 `5×9`，避免全 UI/网格/坐标回归成本）。
- **不做** 同时上线 3–4 个新 DLC 世界（严控单世界单周期上线 + 隔离平衡）。
- **不做** 联机对战、全球排行榜或在线遥测后端（用零运维的本地 JSONL 足够满足熟人试玩）。
- **不做** 完整 `15` 级高进阶系统（先确保 `5` 级结构性进阶好玩、有区分度）。
- **不做** 全量植物融合体系（先靠双核共振 + 单卡铭文 + 现有紫卡升级满足构筑深度）。
- **不做** 一次性推倒重写 `5,720` 行的 `test_runner.gd`（采用“新测独立建文件，旧测改到哪拆到哪”的渐进策略）。
- **不做** 针对熟人内部试玩的 `assets/pvz` 全量替换（仅在未来决定公开发布时启动）。
- **不做** 战后植物贡献统计（已于 `2026-12-18` 拍板取消，集中精力在构筑钩子与波次/无尽曲线）。
- **不做** 单卡铭文扩容（维持现有 3 条清晰定位，避免 UI 拥挤与属性插件化冗余）。
- **不做** 旅行无尽 6 轮禁区/周期契约扩展（副模式仅做 18 轮纯数值封顶与倍率拆解，不额外堆新系统）。

### 5.3 四层质量保证防线（QA Pyramid）与发包冒烟清单
1. **L1 静态与导入门禁（每次代码/资源提交）**：运行完整 `powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1`（≤300 行、EventBus ≤15、[tmp/.gdignore](../tmp/.gdignore)、`--import`、`validate_data.gd`、主菜单与战斗 180 帧冒烟）。
2. **L2 数值与功能专项回归（每个改动包）**：现有 1,405 项断言 + `balance_p0..p3` + 修复后的 [balance_monte_carlo.gd](../tools/tests/balance_monte_carlo.gd) 固定种子对比 + 新增 `*_suite.gd`（含存读档兼容、遥测 JSONL 格式校验）。
3. **L3 视觉对齐与发包冒烟（每个里程碑 M0–M4）**：
   - 美术入库目检缩放比例、脚线落点与 `die/` 边框零截断；
   - **10 分钟实机手动冒烟清单**：双击导出 exe 启动 → 选角台/世界选择/僵尸图鉴正常打开 → 进战切换 `0.3× / 1× / 2×` 倍速 → 进商店购买与刷新 → 打通或触发 Boss 战后观察结算摘要与奖励 → 中途退出并读档继续 → 确认 `user://telemetry/*.jsonl` 正常落盘且退出无报错弹窗。
4. **L4 熟人试玩复盘（M2 / M3 后）**：按局汇总 JSONL 指标与 5 问反馈，每次迭代重点复盘 3–5 局玩家卡死/暴毙节点，确保每一次数值或机制修改都能在反馈中看到因果闭环。
