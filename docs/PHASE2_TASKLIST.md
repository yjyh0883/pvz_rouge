# pvz_rouge Phase 2 专项实施 Tasklist（周末业余执行版）

> **创建日期**：`2026-12-18` · **基线提交**：`b190289`（`origin/master`，全量 QA **1,466/1,466** 通过）
> **排期口径**：周末/业余节奏（`6–10 小时/周`），按 **`B → A → C → D`** 顺序分批交付与提交（每批独立回归与本地 commit，不与未验证变量混改）。
> **已拍板范围与取舍**：
> - **取消 / 不做**：「战后植物贡献统计」明确移除，不占用本轮周末工时。
> - **Batch A 拍板**：`+3` 组双核共振（`duo_solar_volley` `barrage×solar`、`duo_ember_barrage` `barrage×ash`、`duo_solar_mycelium` `solar×swarm`，总计 **`7 → 10` 组**）+ `+3` 条单卡铭文（`bastion`、`breaker`、`recycle`，总计 **`3 → 6` 条**）。
> - **Batch C 拍板**：采用 **18 轮封顶（选项 2）**——完整保留 R1–18 曲线；R19+ 基础血量封顶于 R18 的 `17.46`、独立 `boss_hp_mult` 封顶于 `19.0`；预算补偿与数量裁剪合并取 `max(budget_comp, trim_comp)` 并封顶（普通怪 `≤ 2.2×`、Boss 本体 `≤ 1.4×`，契约单独计算）；达到上限后每 6 轮通过护卫/天气/禁区/可选契约提供增量挑战。
> - **已前置合入（不重复排期）**：平衡 V2 P0/P1（[battle_clock.gd](../scripts/core/battle_clock.gd)）、第三批 P2（[BALANCE_V2_P2_IMPLEMENTATION.md](BALANCE_V2_P2_IMPLEMENTATION.md)）、W4 离线 JSONL 遥测（[RUN_TELEMETRY.md](RUN_TELEMETRY.md)）及 W5 僵尸图鉴/核心速查卡。

---

## 前置代码校准记录

1. **双核共振当前已是 `7` 组（非 `3` 组）**：[duo_synergy_service.gd](../scripts/roguelike/duo_synergy_service.gd)（3 组）+ [duo_synergy_effects.gd](../scripts/roguelike/duo_synergy_effects.gd)（4 组）= **7 组**；六流派参与数分别为 `control` 4、`fortress` 3、`ash` 2、`solar` 2、`swarm` 2、**`barrage` 仅 1**，15 对组合尚有 8 对空缺。`shop_lab_modal.gd` 第 83 行硬编码了 `"所有 7 组双核共振均已解锁！"`，需同步改为动态计数。
2. **铭文弹窗容量**：[event_plant_picker_helper.gd](../scripts/ui/event_plant_picker_helper.gd) 当前以单行 `HBoxContainer`（宽 `716`）放 `224px` 按钮，扩展到 6 条铭文时必须改为 `GridContainer`（3 列×2 行）防溢出。
3. **300 行红线高危热点（禁止直接叠加逻辑）**：
   - [map_event_chain_helper.gd](../scripts/roguelike/map_event_chain_helper.gd)（**294/300 行**）→ 事件类别权重须新建 `RefCounted` Helper。
   - [build_archetype_service.gd](../scripts/roguelike/build_archetype_service.gd)（**296 行**）、[plant_base.gd](../scripts/plants/plant_base.gd)（**292 行**）、[projectile_base.gd](../scripts/projectiles/projectile_base.gd)（**292 行**）→ 新双核/铭文全部复用既有钩子。
   - [duo_synergy_effects.gd](../scripts/roguelike/duo_synergy_effects.gd)（**165 行**）→ 新双核拆入 `duo_synergy_effects_ext.gd` 避免逼近上限。
   - [tower_act_config.gd](../scripts/roguelike/tower_act_config.gd)（**268 行**）→ 跨幕啃伤过渡逻辑放入 [balance_curve_service.gd](../scripts/roguelike/balance_curve_service.gd)，不动 `TowerActConfig.ACTS` 基础值（锁定兼容 `balance_p1_test.gd`）。
4. **首领与契约既有口径差异**：
   - [boss_skill_config.gd](../scripts/boss/boss_skill_config.gd) 默认 `prepare_duration = 0.75s`，地图模式 Act II+ 须统一保障 `≥ 1.5s` 且仅操作 `duplicate(true)` 副本；不得在 `BossFsmController` 强制覆写（`test_runner.gd` 有 `0.08s` 单元测试）。
   - [zombie_spawner.gd](../scripts/core/zombie_spawner.gd) 中 Boss `custom_hp_mult` 直接乘以 `hp_mult`，Batch C 需拆出 `travel_boss_base_hp_mult` 防止 Boss 吃到 `2.2×` 普通补偿。
   - [travel_enemy_contracts.gd](../scripts/roguelike/travel/travel_enemy_contracts.gd) `iron_will` 仍用 `Time.get_ticks_msec()`、`grave_rise` 用裸 `randf()`，Batch C 一并收敛至 `BattleClock`；[ascension_config.gd](../scripts/roguelike/ascension_config.gd) 的 `get_rest_heal_amount()` 与 [balance_curve_service.gd](../scripts/roguelike/balance_curve_service.gd) 存在双份定义，Batch D 统一委托。

---

## Batch B｜波次节奏与全局事件类别权重（`P0` · 第 1 个周末 · 已完成）

> 对应 [BALANCE_DESIGN_V2.md](BALANCE_DESIGN_V2.md) 第 4 节与第 6.1 节；目标：**稳住主线标准档节奏并校正 21 个事件的幕次分布**。（全量无头 QA **1,479/1,479** 项通过、0 失败、0 错误/泄漏）

- [x] **B1. 跨幕前 2 层啃伤平滑过渡**
  - 在 [balance_curve_service.gd](../scripts/roguelike/balance_curve_service.gd) 新增纯函数 `get_floor_dmg_mult(act_index, global_floor, base_act_dmg)`：F8–9 降至 `1.45`（F10 恢复 `1.65`）、F15–16 降至 `2.15`（F17 恢复 `2.50`），保持零 Autoload 静态引用。
  - 在 [zombie_spawner.gd](../scripts/core/zombie_spawner.gd) 地图模式刷怪分支接入（旅行模式保留 `travel_dmg_mult` 覆写），不修改 `TowerActConfig.ACTS` 基线常数。
- [x] **B2. F17–20 常规战后期波次压缩（带开关与峰值护栏）**
  - 在 [balance_curve_service.gd](../scripts/roguelike/balance_curve_service.gd) 新增 `LATE_NORMAL_WAVE_CAP_ENABLED := true` 与 `adjust_late_normal_pacing()`：F17–20 常规战 `sub_waves` 封顶 `6`，预算同比缩放 `× 6/7`（F18 `~2073`、F20 `~2414`）；F17–20 精英与 F21 Boss（8 小波）保持原样。
  - 在 [map_encounter_builder.gd](../scripts/roguelike/map_encounter_builder.gd) 接入 `adjust_late_normal_pacing()`，并在回归中校验压缩后连续 10s 刷怪威胁峰值增幅 `≤ +10%`。
- [x] **B3. F14 / F21 首领战安全护栏**
  - **F14 预警与防双封路**：[boss_skill_config.gd](../scripts/boss/boss_skill_config.gd) `resolve_for_spawn()` 对地图模式 `act_index >= 2` 强制复制副本并保障 `prepare_duration >= 1.5s`（不脏改 `.tres`）；[map_encounter_builder.gd](../scripts/roguelike/map_encounter_builder.gd) 对 `act=2` 冰面/寒盆 Boss 节点将 `blizzard` 降级为 `snow`，且避免为已含 `bobsled` 护卫的首领重复追加额外雪橇车。
  - **F21 末两波错峰**：[boss_skill_executor.gd](../scripts/boss/boss_skill_executor.gd) 与 [boss_fsm_controller.gd](../scripts/boss/boss_fsm_controller.gd) 增加基于 `BattleClock.now_ms()` 与 `"game_manager"` 组的护栏——Act III 末两小波期间，转阶段即时施法禁止在 `4.0s` 窗口内同时组合 `summon_squad` 与强位移技能（`shockwave_stomp`/`elemental_barrage`）。
- [x] **B4. 拆出全局事件类别权重调度器**
  - 新建 [map_event_weight_helper.gd](../scripts/roguelike/map_event_weight_helper.gd)（`MapEventWeightHelper`，`RefCounted`，零 Autoload 静态引用），将 19 个非链式后续事件按第 I/II/III 幕权重抽取：
    - 补给与经济（`25 / 20 / 15`）：`abandoned_lab`、`lost_cart`、`gold_gambler`
    - 定向强化（`35 / 35 / 40`）：`dave_pod`、`star_sunfield`、`fungal_cellar`、`star_greenhouse`、`gene_anvil`、`gene_mutation`、`fungal_residue`
    - 风险（`15 / 20 / 20`）：`ancient_grave`、`seed_slot_workshop`、`star_align`
    - 条件（`10 / 15 / 15`）：`frozen_chest`、`mech_wreckage`、`moonlit_greenhouse`
    - 互动（`10 / 10 / 10`）：`dave_slot_machine`、`vase_breaker`
    - 神秘古种起点（`5 / 0 / 0`）：`mystery_seed_1`（第 2/3 阶段 `mystery_seed_2`/`mystery_seed_3` 继续走 `chain_pool` 优先，不消耗上表概率）
  - 保留「链优先 → 去重 → 类别加权（空类自动重新归一）→ 类内均匀 → 兜底回退」，在 [map_event_chain_helper.gd](../scripts/roguelike/map_event_chain_helper.gd) 委托调用（守住 `295/300` 行）。
- [x] **B5. 独立回归套件 [phase2_pacing_events_suite.gd](../tools/tests/phase2_pacing_events_suite.gd) 与验收**
  - 在 [test_runner.gd](../tools/tests/test_runner.gd) 仅加 2 行注册；覆盖啃伤阶梯、F17–20 压缩与 `P1-3` 时长仿真、10s 威胁峰值 `≤ +10%` 护栏、F14/F21 首领护栏、19/21 事件全覆盖 + 空类归一 + 链优先 + 固定种子复现 + 每幕 10,000 次抽样偏差 `≤ ±2.5pp`。

**Batch B 复核补齐**：第二幕起始终返回独立首领配置副本，原前摇已达 1.5s 时同样隔离共享资源。末两波错峰护栏仅作用于主线 F21，排除其他层及旅行模式。专项套件新增共享配置隔离与场景分组范围回归，完整五阶段 QA 通过。

*Batch B 明确暂缓项（待遥测/试玩样本支持后再做）*：精英变体数值微调（`el_iron_guard`、`el_swarm_vanguard`、`el_swift_raider`）、首领变体微调，以及 §6.1 剩余单个事件数值（黑市 `95→85G`、工坊去 `20G`、三条件事件降附赠、摇奖机/砸罐子、古种结尾）。

---

## Batch A｜+3 组双核共振与 +3 条单卡铭文（`P1` · 第 2 个周末 · 已完成）

> 扩充横向构筑钩子至 **10 组双核共振 + 6 条单卡铭文**，全部复用既有战斗钩子与 `BattleClock` ICD，禁止递归触发与修改主控脚本上限。

- [x] **A1. 新建 `duo_synergy_effects_ext.gd` 实装 3 组新双核（`7 → 10` 组）**
  - `duo_solar_volley`（**耀斑齐射** · `barrage × solar`）：每累计拾取 `75☀` 充能 1 层（上限 2 层），下次暴击或穿透弹道命中时消耗 1 层对 `95px` 内造成 `45%` 火焰溅射（单目标 `0.6s` `BattleClock` ICD，直接火焰伤不回流 `on_projectile_hit`）。
  - `duo_ember_barrage`（**余烬连射** · `barrage × ash`）：灰烬引爆后 `4.0s` 内全队弹道命中附带 `18%` 火焰追伤（Boss 减半，单目标 `0.5s` ICD）。
  - `duo_solar_mycelium`（**光合菌潮** · `solar × swarm`）：友方植物被啃死（`by_combat == true`）时返还 `15☀`（每波上限 `5` 次）并标记下一次拾取阳光触发对最低血敌人 `1.2s` 减速 + `65` 伤害。
  - 在 [duo_synergy_service.gd](../scripts/roguelike/duo_synergy_service.gd) `get_all_duos()` 并入并由 [duo_synergy_effects.gd](../scripts/roguelike/duo_synergy_effects.gd) 转发钩子与波次计数器清理；修复 [shop_lab_modal.gd](../scripts/ui/shop_lab_modal.gd) 第 83 行硬编码 `"7 组"` 文案。
- [x] **A2. 扩展 [card_inscription_service.gd](../scripts/roguelike/card_inscription_service.gd) 至 6 条通用铭文**
  - `bastion`（**壁垒** · `壁`）：部署在 3–6 列（`x in [2, 5]`）时最大生命 `×1.30`，被啃死时对 `110px` 敌人施加 `2.0s` 减速。
  - `breaker`（**破甲** · `破`）：弹道对护甲伤害倍率提升至至少 `1.35×`（原倍率已 `≥ 1.35×` 则额外 `×1.12`）。
  - `recycle`（**回流** · `回`）：仅被啃死（`by_combat == true`）且 `sun_cost > 0` 时返还 `45%` 阳光（上限 `75☀`）。
- [x] **A3. 铭文选择弹窗改为 3×2 网格布局**
  - 修改 [event_plant_picker_helper.gd](../scripts/ui/event_plant_picker_helper.gd) `show_inscription_picker()` 为 3 列 `GridContainer`（2 行共 6 项无溢出），确保 `RunTelemetryService` 继续记录完整展示/选择。
- [x] **A4. 独立回归测试 `tools/tests/phase2_synergy_inscription_suite.gd`**
  - 覆盖 10 组双核计数与资格/实验室价格、ICD 冷却与防递归、`by_combat` 门控与每波 5 次上限、6 条铭文位置/数值边界与 UI 弹窗无溢出实例化。

**Batch A 验收记录**：已接入 10 组共振、6 条铭文、动态实验室计数与 3×2 弹窗。完整五阶段 QA **1,496 项通过、0 失败、0 错误/泄漏**，弹窗已渲染目检。新增 [phase2_synergy_inscription_suite.gd](../tools/tests/phase2_synergy_inscription_suite.gd) 覆盖资格与价格、冷却/递归、真实部署与死亡、六选项实际刻录及遥测。

**本批数值口径**：新增减速幅度统一为 50%。回流按植物基础 `PlantData.sun_cost` 的 45% 四舍五入、最多 75☀。光合菌潮和回流使用非拾取返阳入口，避免自身返阳消耗下一次拾阳标记或触发连锁，余额/HUD/统计同步更新。光合菌潮的待触发标记不叠层，选取当前生命值最低的存活敌人，场上没有敌人时保留标记。耀斑超过两层的整层充能不储存，保留不足 75☀ 的余数。

---

## Batch C｜旅行无尽 18 轮封顶与 6 轮轮换（`P1` · 第 3 个周末）

> 对应 [BALANCE_DESIGN_V2.md](BALANCE_DESIGN_V2.md) 附录，采用 **选项 2（R18 全面封顶 + 6 轮机制轮换）**。

- [ ] **C1. R18 曲线封顶与补偿口径合并**
  - 修改 [travel_difficulty_service.gd](../scripts/roguelike/travel/travel_difficulty_service.gd)：R1–18 数值完全不变；R19+ `base_hp` 封顶于 `17.46`、`boss_hp_mult` 封顶于 `19.0`，拆分输出 `base_hp_mult`、`budget_comp`、`contract_hp_mult`、`boss_hp_mult`。
  - 修改 [travel_round_director.gd](../scripts/roguelike/travel/travel_round_director.gd) 与 [zombie_spawner.gd](../scripts/core/zombie_spawner.gd)：R19+ 合并为 `normal_comp = minf(2.2, maxf(budget_comp, trim_comp))` 与 `boss_body_comp = minf(1.4, maxf(budget_comp, trim_comp))`，Boss 独立读取 `travel_boss_base_hp_mult` 不再继承 `2.2×`。
- [ ] **C2. R19+ 每 6 轮轮换机制**
  - 新建 `scripts/roguelike/travel/travel_cycle_rotation_helper.gd`：按 `cycle >= 4`（R19+）确定性轮换**护卫编队、周期天气覆层、2–3 格禁区（开战复原前将格上植物安全转入 `pending_relocation` 托盘，不销毁玩家植物）与每 6 轮可跳过周期加压契约**，存入 `run_modifiers["travel"]` 保持存档 `version = 1` 零迁移成本。
- [ ] **C3. 营地展示拆分与契约时钟统一**
  - 更新 [travel_round_director.gd](../scripts/roguelike/travel/travel_round_director.gd) 与 [travel_hub_ui.gd](../scripts/ui/travel_hub_ui.gd) 展示拆分倍率（基础 / 普通补偿 / 首领本体补偿 / 契约 / 独立首领倍率）及当前轮换词条；将 [travel_enemy_contracts.gd](../scripts/roguelike/travel/travel_enemy_contracts.gd) 的 `iron_will` 迁至 `BattleClock.now_ms()`、`grave_rise` 去裸随机。
- [ ] **C4. 独立回归测试 `tools/tests/phase2_travel_cap_suite.gd`**
  - 快照校验 R1/6/18/19/24/36/100（`normal` & `nightmare`）、Boss 不吃 `2.2×`、6 轮周期一致性、禁区既有植物转入托盘无丢失、存档读写往返。

---

## Batch D｜困难 / 进阶曲线 P3 调校（`P1` · 第 4 个周末）

> 遵循 V2 原则：保持 `casual` / `normal` 与 `A0` 基线冻结，先核对叠乘与双份实现，再收敛结构性难度梯度。

- [ ] **D1. 困难 / 噩梦叠乘与双扣审计**
  - 审计 [difficulty_config.gd](../scripts/roguelike/difficulty_config.gd) 中 `hard`（`1.42×` 有效血量、`-25☀`、3 命）与 `nightmare`（`1.96×`、`-25☀`、`-10G`、3 命），核查 [economy_service.gd](../scripts/roguelike/economy_service.gd) 与 `brain_trait_service.gd` 开局预算偏移是否重复扣减，以及叠加 `A4/A5` 拆推车后的最小可玩底线。
- [ ] **D2. 统一 `AscensionConfig` 单一事实源**
  - 将 [ascension_config.gd](../scripts/roguelike/ascension_config.gd) `get_rest_heal_amount()` 委托给 `BalanceCurveService.get_rest_heal()`，消除双份逻辑；核查 A2 夜化叠加永夜怀表与旅行模式继承 A3 的边界。
- [ ] **D3. 定向调参并同步文案**
  - 按审计结论微调 [difficulty_config.gd](../scripts/roguelike/difficulty_config.gd) / [ascension_config.gd](../scripts/roguelike/ascension_config.gd)（坚持 A1–A5 **纯结构性**，不堆纯血量通胀）并同步说明文案。
- [ ] **D4. 独立回归测试 `tools/tests/phase2_difficulty_ascension_suite.gd`**
  - 校验 4 档严格单调且 `normal` 冻结、A0–A5 边界、单源休整回血一致性。

---

## 跨批次工程门禁与顺手收口

- **独立提交**：每批完成后独立提交（`Batch B` / `Batch A` / `Batch C` / `Batch D`），保持 `docs/images/canal_zombies_lineup.png` 不被误暂存。
- **全量 QA**：每批改动后运行完整 `powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1`（新增 `class_name` 时禁用 `-SkipImport`），确认全库脚本 `≤ 300` 行、`EventBus` 信号 `≤ 15`、`validate_data.gd` 0 错、`test_runner.tscn` 全绿、0 ObjectDB 泄漏。
- **顺手收口清单（可合并入收尾 commit）**：
  - [ ] 修复 [SOURCES.md](../assets/SOURCES.md) 连续重复的 `## 16` 标题。
  - [ ] 熟人首轮私发压缩包前：在 Godot 编辑器安装 `4.7.2.stable` 导出模板并核实 `project.godot` 是否保留/关闭 `CheatPanel`。
