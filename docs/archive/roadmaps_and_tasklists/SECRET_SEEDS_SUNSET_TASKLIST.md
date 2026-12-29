# pvz_rouge 彩蛋种子退役与水域主线化专项 Tasklist（锁版执行版）

> **创建日期**：`2026-12-28`
> **执行顺序**：**`阶段 1（冻结与拆离）→ 阶段 2（移除独立彩蛋模式）→ 阶段 3（水域生态进主线）→ 阶段 4（选择性回收其余玩法）`**
> **核心决策**：取消独立彩蛋种子模式（`6+1` 玩法及 `DAVECHAOS` 混沌组合）与逐僵尸外挂穿戴贴图系统；保留普通数字/文本地图种子功能；完整拆离并保留水世界地图、连续水域渲染与屋顶滑道资产，以「**暴雨内涝**动态天气 / **洪水后院**独立地图 / **戴夫的屋顶水上乐园**特殊节点」三种形态转入主线；旧彩蛋进行中存档安全备份拦截、历史战绩只读保留；阶段 4 择机回收血月、周年大促与脆甲词缀。
> **规范约束**：严格遵守 [AGENTS.md](../AGENTS.md)（脚本 `≤ 300` 行、`EventBus` 信号 `≤ 15`、独立 `--script` 工具零 Autoload 静态引用、显式 GDScript 类型、`TintCompositor` / `FactorComposer` / `"battle_camera"` 统一入口、确定性 `RunRngService` 随机）。
> **新增长期美术红线**：**全局机制严禁依赖为所有僵尸逐帧手工校准的外挂穿戴贴图**；状态表现优先使用 `TintCompositor` 染色、通用状态图标、脚底光环、全局滤镜或独立粒子，仅对少数专属单位/Boss 制作独立完整序列帧。

### 非目标与工作区保护

- **不触碰无关未提交改动**：严禁修改、移动或回退工作区既有主线改动（如 `giga_gargantuar`、`red_eye_tyrant`、植物 `.tres`/平衡数值调整、战役模拟 Bot 脚本与 `android/.build_version`）。
- **不破坏主线已有玩法**：保留传送带坚果保龄球（[bowling_minigame_helper.gd](../scripts/core/bowling_minigame_helper.gd)）与主线植物僵尸遭遇（[zombotany_encounters.gd](../scripts/roguelike/zombotany_encounters.gd)）的正常伤害与结算逻辑。
- **不在移除批次混入新规则**：阶段 1–2 只做资产拆离、退役清理与兼容保护；阶段 3 独立推进水域主线化；阶段 4 独立排期回收其余玩法，确保每阶段可单独验收回溯。

---

## 前置工作区与代码校准记录

### 300 行红线高危热点（改动时优先拆入独立 `RefCounted` Helper，严禁直接膨胀）

| 当前行数 | 脚本 | 处理策略 |
| --- | --- | --- |
| **299 / 300** | [map_event_chain_helper.gd](../scripts/roguelike/map_event_chain_helper.gd)、[zombie_base.gd](../scripts/zombies/zombie_base.gd)、[tower_act_config.gd](../scripts/roguelike/tower_act_config.gd) | 阶段 2 仅删除彩蛋钩子并转委托；阶段 3 节点注册抽入独立 Helper |
| **298 / 300** | [placement_preview.gd](../scripts/ui/placement_preview.gd)、[plant_base.gd](../scripts/plants/plant_base.gd)、[weather_catalog.gd](../scripts/maps/weather_catalog.gd) | 阶段 3 新天气逻辑拆入 `flood_weather_service.gd` |
| **297 / 300** | [weather_adaptability.gd](../scripts/maps/weather_adaptability.gd) | 暴雨内涝适配逻辑经新 Helper 分发，不直扩本脚本 |
| **296 / 300** | [hero_select_ui.gd](../scripts/ui/hero_select_ui.gd)、[zombie_zombotany.gd](../scripts/zombies/zombie_zombotany.gd) | 移除彩蛋调用并保留普通种子输入与主线弹道 |
| **295 / 300** | [grid_manager.gd](../scripts/grid/grid_manager.gd) | 将 `SecretSeedWaterworld.apply_water_terrain` 原位替换为 `FloodTerrainService` |
| **291–292** | [mobile_hud_layout_helper.gd](../scripts/ui/mobile_hud_layout_helper.gd)（292）、[stat_pipeline.gd](../scripts/roguelike/stat_pipeline.gd)（292）、[run_save_service.gd](../scripts/roguelike/run_save_service.gd)（291）、[zombie_traits.gd](../scripts/zombies/zombie_traits.gd)（291） | 旧彩蛋存档兼容抽入 `legacy_run_compat_service.gd`；其余仅做钩子替换/清理 |
| **286–290** | [map_encounter_builder.gd](../scripts/roguelike/map_encounter_builder.gd)（290）、[save_service.gd](../scripts/roguelike/save_service.gd)（290）、[map_generator.gd](../scripts/roguelike/map_generator.gd)（289）、[hud.gd](../scripts/ui/hud.gd)（287）、[tool_tray_style_helper.gd](../scripts/ui/tool_tray_style_helper.gd)（286）、[weather_fx_helper.gd](../scripts/maps/weather_fx_helper.gd)（286） | 移除彩蛋分支与冗余独立载体工具栏，统一复用既有 `MapFallbackHelper` 兜底 |
| **281–284** | [achievements_overlay.gd](../scripts/ui/achievements_overlay.gd)（284）、[game_manager.gd](../scripts/core/game_manager.gd)（283）、[weather_almanac_overlay.gd](../scripts/ui/weather_almanac_overlay.gd)（282）、[main_menu.gd](../scripts/ui/main_menu.gd)（281）、[meta_progression_service.gd](../scripts/roguelike/meta_progression_service.gd)（281）、[run_history_service.gd](../scripts/roguelike/run_history_service.gd)（281） | 主菜单旧存档弹窗与历史标签映射保持极简，严守 `≤ 295` 行 |

### 未提交/未追踪关键资产清单（阶段 2 删除前必须先备份保护）

- **保留并继续服役（严禁误删）**：
  - 未追踪水域脚本：[water_slide_conveyor_helper.gd](../scripts/grid/water_slide_conveyor_helper.gd)、[waterpark_left_edge_helper.gd](../scripts/grid/waterpark_left_edge_helper.gd)、[waterpark_outlet_helper.gd](../scripts/grid/waterpark_outlet_helper.gd)
  - 已修改水域脚本：[water_lane_layer.gd](../scripts/grid/water_lane_layer.gd)、[water_roof_cascade_helper.gd](../scripts/grid/water_roof_cascade_helper.gd)、[water_unit_visual_helper.gd](../scripts/grid/water_unit_visual_helper.gd)
  - 已修改水乐园背景：[lawn_roof_waterpark_day.jpg](../assets/backgrounds/lawn_roof_waterpark_day.jpg)、[lawn_roof_waterpark_night.jpg](../assets/backgrounds/lawn_roof_waterpark_night.jpg)
  - 待迁出水世界小素材：[waterpark_rubber_duck.png](../assets/secret_seeds/waterpark_rubber_duck.png)（随 `pool_cleaner.png`、`drift_bottle.png` 一并迁出至 `assets/tiles/`）
- **删除前归档备份至 `tmp/archive_secret_seeds_sunset/`**（利用既有 `tmp/.gdignore` 隔离，不入 Git）：
  - 未追踪穿戴数据与脚本：[costume_anchors.json](../assets/secret_seeds/costume_anchors.json)（280 KB / 9,884 条逐帧偏移）、[eye_regions.json](../assets/secret_seeds/eye_regions.json)、[secret_seed_costume_follower.gd](../scripts/secret_seeds/secret_seed_costume_follower.gd)
  - 其余 `assets/secret_seeds/*.png`（`vampire_*.png`、`painful_*.png`、`party_*.png`）
  - 已修改彩蛋脚本：`scripts/secret_seeds/*.gd` 与 `scripts/ui/secret_seeds/*.gd`

### 资产处置与目标目录结构

| 类别 | 处置决策 | 涉及范围 |
| --- | --- | --- |
| 独立彩蛋系统 | **移除** | `scripts/secret_seeds/`（12 个脚本）、`scripts/ui/secret_seeds/`（4 个脚本）、[secret_seeds_suite.gd](../tools/tests/secret_seeds_suite.gd) |
| 僵尸穿戴与逐帧锚点 | **停止维护并退役** | `assets/secret_seeds/` 全目录（迁出 3 张水世界通用小素材后删除） |
| 4 张水世界背景 + 6 张水面瓦片 + 着色器 | **全部保留** | `lawn_flooded_yard_day/night.jpg`、`lawn_roof_waterpark_day/night.jpg`、`assets/tiles/water_*.png`、[water_lane_caustics.gdshader](../assets/shaders/water_lane_caustics.gdshader) |
| 7 个连续水域/滑道渲染脚本 | **全部保留并中性化命名** | [water_lane_layer.gd](../scripts/grid/water_lane_layer.gd)、[water_lane_style_helper.gd](../scripts/grid/water_lane_style_helper.gd)、[water_roof_cascade_helper.gd](../scripts/grid/water_roof_cascade_helper.gd)、[water_unit_visual_helper.gd](../scripts/grid/water_unit_visual_helper.gd)、[water_slide_conveyor_helper.gd](../scripts/grid/water_slide_conveyor_helper.gd)、[waterpark_left_edge_helper.gd](../scripts/grid/waterpark_left_edge_helper.gd)、[waterpark_outlet_helper.gd](../scripts/grid/waterpark_outlet_helper.gd) |
| 水世界战斗核心 | **抽离转正（去冗余工具栏）** | `scripts/maps/flood_terrain_service.gd`（新建）、`scripts/maps/flood_spawn_helper.gd`（新建）、`scripts/maps/waterpark_map_service.gd`（新建）、`scripts/roguelike/water_event_service.gd`（新建）；**取消并移除 `TerrainSupportTray`**（改用 `MapFallbackHelper` + 漂流瓶直铺空水格） |
| 主线植物僵尸与传送带保龄球 | **原样保留** | [zombotany_encounters.gd](../scripts/roguelike/zombotany_encounters.gd)、[bowling_minigame_helper.gd](../scripts/core/bowling_minigame_helper.gd) |
| 旧彩蛋存档与历史战绩 | **安全兼容，不直接删除** | `scripts/roguelike/legacy_run_compat_service.gd`（新建）、[run_history_service.gd](../scripts/roguelike/run_history_service.gd)、[run_history_overlay.gd](../scripts/ui/run_history_overlay.gd) |

目标模块布局（新建文件均以 `RefCounted` 零 Autoload 静态引用为原则，单文件 `≤ 250` 行）：

```text
scripts/
├── grid/
│   ├── water_lane_layer.gd
│   ├── water_lane_style_helper.gd
│   ├── water_roof_cascade_helper.gd
│   ├── water_unit_visual_helper.gd
│   ├── water_slide_conveyor_helper.gd
│   ├── waterpark_left_edge_helper.gd
│   └── waterpark_outlet_helper.gd
├── maps/
│   ├── flood_terrain_service.gd        # 新建（阶段 1）
│   ├── flood_spawn_helper.gd           # 新建（阶段 1）
│   └── waterpark_map_service.gd        # 新建（阶段 1）
└── roguelike/
    ├── water_event_service.gd          # 新建（阶段 1）
    ├── legacy_run_compat_service.gd    # 新建（阶段 2）
    └── flood_weather_service.gd        # 新建（阶段 3）

tools/tests/
├── water_terrain_suite.gd              # 新建（阶段 1）
├── waterpark_conveyor_suite.gd         # 新建（阶段 1）
├── legacy_run_compat_suite.gd          # 新建（阶段 2）
└── flood_weather_suite.gd              # 新建（阶段 3）
```

---

## 阶段 1｜冻结与拆离（P0 · 保资产、解耦水域核心与测试）

> 目标：在不动删任何彩蛋模式入口的前提下，完成未提交成果备份、通用水素材迁出、水域核心服务抽离（接确定性 RNG）与独立水域回归测试迁移。

- [x] **1.1 冻结穿戴适配并备份未提交彩蛋资产**
  - 停止任何新的面具/礼帽/红眼/锅具/披风校准工作；
  - 核查 `tmp/.gdignore` 完整有效，将 `assets/secret_seeds/costume_anchors.json`、`assets/secret_seeds/eye_regions.json`、[secret_seed_costume_follower.gd](../scripts/secret_seeds/secret_seed_costume_follower.gd)、全部 `assets/secret_seeds/*.png` 及已修改的 `scripts/secret_seeds/*.gd`、`scripts/ui/secret_seeds/*.gd` 归档复制至 `tmp/archive_secret_seeds_sunset/`；
  - 核对未触碰 `giga_gargantuar`、`red_eye_tyrant`、植物平衡 `.tres` 等无关改动。
- [x] **1.2 迁出 3 项水世界通用小素材出 `assets/secret_seeds/`**
  - 将 [pool_cleaner.png](../assets/secret_seeds/pool_cleaner.png)、[waterpark_rubber_duck.png](../assets/secret_seeds/waterpark_rubber_duck.png)、[drift_bottle.png](../assets/secret_seeds/drift_bottle.png) 统一迁至 `assets/tiles/`（避免资源分散）；
  - 同步更新 [water_roof_cascade_helper.gd](../scripts/grid/water_roof_cascade_helper.gd#L7) 常量路径及过渡期引用，执行无头导入刷新 `.import`。
- [x] **1.3 解耦 7 个 `scripts/grid/water*.gd` 残留彩蛋命名**
  - 将 [water_lane_style_helper.gd](../scripts/grid/water_lane_style_helper.gd#L39) 的 `waterworld_full_pool` 与 [water_unit_visual_helper.gd](../scripts/grid/water_unit_visual_helper.gd#L7) 的 `waterworld_roof_waterpark` 改为中性地形元键（`flood_full_pool`、`roof_waterpark_active`）；
  - 阶段 1 过渡期保留双键兼容读写，阶段 2 清除旧键。
- [x] **1.4 从 [secret_seed_waterworld.gd](../scripts/secret_seeds/secret_seed_waterworld.gd)（279L）完整抽离 12 项核心能力至中性服务**
  - 新建 `scripts/maps/flood_terrain_service.gd`：迁入 `apply_water_terrain`、`sync_water_background`、`spawn_opening_lilies`、`place_free_lily`、`tint_pool_cleaners`，并从 [secret_seed_visuals.gd](../scripts/secret_seeds/secret_seed_visuals.gd) 迁出清洁船帧构造与浮动表现 `apply_pool_cleaner_visual`；
  - 新建 `scripts/maps/flood_spawn_helper.gd`：迁入 `sanitize_spawn_entry`、水路僵尸分级池与 Boss 浮台标记；**将原逻辑里的裸 `randi()` 改造为接入 `RunRngService` 确定性随机**（支持传入种子/节点上下文与兼容兜底）；
  - 新建 `scripts/maps/waterpark_map_service.gd`：收口屋顶水上乐园背景切换、滑道重置、推车站位/倾角与入场提示横幅接口；
  - 新建 `scripts/roguelike/water_event_service.gd`：迁入漂流瓶掉落（默认每场上限 `6` 个；50% `+25☀` / 30% `+5G` / 20% 免费睡莲）与「漂流商船」事件定义；
  - ~~新建 `scripts/ui/terrain_support_tray.gd`~~（**已按 2026-12-28 架构简化移除**：独立载体工具栏与正牌睡莲形成双荷叶/双冷却冲突、架空「折叠栽培篮」饰品并与 `MapFallbackHelper` 重复且挤占移动端 HUD；统一改用 `FloodTerrainService.spawn_opening_lilies` + `MapFallbackHelper` 全水木筏兜底 + `WaterEventService` 漂流瓶直铺空水格，满场退回 `+25☀`）；
  - 阶段 1 内让旧 `SecretSeedWaterworld` 暂时委托调用新服务，验证行为零回归。
- [x] **1.5 抽离并注册水域独立测试套件**
  - 新建 `tools/tests/water_terrain_suite.gd`：迁出 [secret_seeds_suite.gd](../tools/tests/secret_seeds_suite.gd) 中的 `SS-7`、`SS-7b`、`SS-14`（双泳道 / 五行全水 / `WaterLaneLayer` 合并与隐藏旧砖块 / 睡莲 `15☀` 费用与退出恢复 / 刷怪替换确定性 / 睡莲工具坞布局与防遮挡）；
  - 新建 `tools/tests/waterpark_conveyor_suite.gd`：迁出 `SS-15`、`SS-16`（顺流漂移 / 三层整栈级联 / 冲浪加速 / 网缚免疫 / 坚果筑坝 / 折角缓漂 / 合页滤水闸 / 右端 U 型围栏裁剪 / 推车倾角 / 橡皮鸭漂流）；
  - 在 [test_runner.gd](../tools/tests/test_runner.gd) 注册两套新测试。

**阶段 1 验收门禁**：运行 `powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -ForceImport`；要求原 `secret_seeds` 套件与 2 套新水域套件同步全绿，0 parse error、0 脚本错误、0 ObjectDB 泄漏。

> 2026-12-28 阶段 1 实施记录：58 份归档文件 SHA-256 核对通过（三项水域 PNG 迁至 `assets/tiles/`）；中性服务与旧模式过渡委托已接入；`secret_seeds,water_terrain,waterpark_conveyor` 专项 26/26 通过，0 脚本错误、0 ObjectDB 泄漏。静态约束、无头导入通过。全量 QA 的静态、导入、资源校验、游戏/主菜单冒烟均通过；第 5 步失败 27 项（与当日 09:54 已有测试日志的失败项一致），涉及平衡、稀有度、饰品标签、自然池等。全量运行另发现 `RoofLayoutHelper.is_roof_active` 将独立格子的空属性强转 bool 触发 5 次脚本错误，已改为严格布尔判断；追加 `dream_architecture_upgrades` 的四套专项复验 38/38、0 脚本错误、0 ObjectDB 泄漏。全量门禁暂未通过，保留旧模式与存档入口，阶段 2 未开始；不修改无关平衡或 Bot。

---

## 阶段 2｜移除独立彩蛋模式、穿戴系统与主线侵入钩子（P0 · 一次性清债）

> 目标：彻底卸载 `6+1` 彩蛋模式与外挂穿戴体系，清理 45 个主线脚本中的 95 处耦合引用，同时确保普通种子、主线保龄球/植物僵尸及旧存档/历史战绩安全无损。

- [x] **2.1 实装旧彩蛋存档安全兼容与历史记录只读保留（严禁抹标直转普通局）**
  - 新建 `scripts/roguelike/legacy_run_compat_service.gd`：检测 `user://pvz_active_run.json` 是否包含 `run_modifiers.has("secret_seed")` 或 `mode_id == "secret_seed"`；命中时自动复制备份至 `user://pvz_legacy_secret_seed_backup.json` 保留原档并标记为已退役模式，阻止 [run_save_service.gd](../scripts/roguelike/run_save_service.gd) `load_into_run_data` 按普通局恢复；
  - 在 [main_menu.gd](../scripts/ui/main_menu.gd#L160-L227) 接入兼容提示：遇到旧彩蛋进行中存档时弹窗说明「彩蛋种子模式已停止支持，旧存档已备份保护，请开启新局」并提供清理进行中旧档并开新局的入口（普通爬塔 / 每日挑战 / 预设挑战 / 无尽旅行存档 100% 照常读取）；
  - 在 [run_history_service.gd](../scripts/roguelike/run_history_service.gd) 与 [run_history_overlay.gd](../scripts/ui/run_history_overlay.gd) 保留历史 `secret_seed` 战绩的只读展示与标签（移除对 `SecretSeedCatalog` / `SecretSeedService` 的依赖，改用轻量静态只读映射表，历史记录不丢失）；
  - 保留 `user://pvz_brotato_save.cfg` 中既有 `[secret_seeds]` 数据不清空，但移除 [achievements_overlay.gd](../scripts/ui/achievements_overlay.gd#L72-L114) 第 4 页签「彩蛋贴纸」。
- [x] **2.2 清理 45 个主线脚本中的全部 95 处 `SecretSeed*` 引用**（含阶段 1.2 已处理路径的 [water_roof_cascade_helper.gd](../scripts/grid/water_roof_cascade_helper.gd)）：
  - **核心战斗与地形（6 文件）**：
    - [game_manager.gd](../scripts/core/game_manager.gd)（5 处）
    - [battle_placement_helper.gd](../scripts/core/battle_placement_helper.gd)（2 处）
    - [zombie_spawner.gd](../scripts/core/zombie_spawner.gd)（2 处，水路置换改接 `FloodSpawnHelper`）
    - [grid_manager.gd](../scripts/grid/grid_manager.gd)（1 处，地形应用改接 `FloodTerrainService`）
    - [map_fallback_helper.gd](../scripts/maps/map_fallback_helper.gd)（1 处，改接中性全水地图判定）
    - [izombie_potion_combat.gd](../scripts/izombie/izombie_potion_combat.gd)（1 处）
  - **植物与僵尸战斗（10 文件）**：
    - [plant_base.gd](../scripts/plants/plant_base.gd)（1 处，保留 `WaterSlideConveyorHelper.get_surf_speed_mult` 与中性水域增益钩子）
    - [wallnut.gd](../scripts/plants/wallnut.gd)（2 处）、[explode_o_nut.gd](../scripts/plants/explode_o_nut.gd)（3 处）、[giant_wallnut.gd](../scripts/plants/giant_wallnut.gd)（2 处）——保留坚果滚动与传送带保龄球正常结算
    - [garlic.gd](../scripts/plants/garlic.gd)（1 处）、[plantern.gd](../scripts/plants/plantern.gd)（1 处）、[magnet_shroom.gd](../scripts/plants/magnet_shroom.gd)（3 处）
    - [zombie_base.gd](../scripts/zombies/zombie_base.gd)（1 处）、[zombie_traits.gd](../scripts/zombies/zombie_traits.gd)（5 处）
    - [zombie_zombotany.gd](../scripts/zombies/zombie_zombotany.gd)（3 处）——保留主线植物僵尸遭遇弹道与伤害结算
  - **肉鸽地图 / 经济 / 管线 / 存档（13 文件）**：
    - [run_data.gd](../scripts/roguelike/run_data.gd)（1 处）
    - [stat_pipeline.gd](../scripts/roguelike/stat_pipeline.gd)（4 处，睡莲费率/冷却改接中性水域地图判定）
    - [economy_service.gd](../scripts/roguelike/economy_service.gd)（2 处）、[loot_rarity_helper.gd](../scripts/roguelike/loot_rarity_helper.gd)（2 处）
    - [map_encounter_builder.gd](../scripts/roguelike/map_encounter_builder.gd)（5 处，水路僵尸池改接中性地图/天气判定）
    - [map_event_chain_helper.gd](../scripts/roguelike/map_event_chain_helper.gd)（4 处，漂流商船改接 `WaterEventService`）
    - [map_generator.gd](../scripts/roguelike/map_generator.gd)（2 处）、[zombie_natural_pool.gd](../scripts/roguelike/zombie_natural_pool.gd)（1 处）
    - [starter_draft_service.gd](../scripts/roguelike/starter_draft_service.gd)（1 处）
    - [meta_progression_service.gd](../scripts/roguelike/meta_progression_service.gd)（2 处）、[save_service.gd](../scripts/roguelike/save_service.gd)（2 处）
    - [run_save_service.gd](../scripts/roguelike/run_save_service.gd)（1 处，改接 `LegacyRunCompatService`）
    - [run_history_service.gd](../scripts/roguelike/run_history_service.gd)（4 处，移除 `SecretSeedCatalog` / `SecretSeedService` 依赖并保留只读兼容）
  - **UI / 选人 / 图鉴 / HUD（15 文件）**：
    - [hero_select_ui.gd](../scripts/ui/hero_select_ui.gd)（2 处）、[hero_select_meta_helper.gd](../scripts/ui/hero_select_meta_helper.gd)（1 处）——保留普通数字/文本地图种子输入与 `RunRngService.parse_seed`
    - [hud.gd](../scripts/ui/hud.gd)（2 处）、[hud_layout_helper.gd](../scripts/ui/hud_layout_helper.gd)（1 处）、[mobile_hud_layout_helper.gd](../scripts/ui/mobile_hud_layout_helper.gd)（1 处）、[placement_preview.gd](../scripts/ui/placement_preview.gd)（1 处）、[tool_tray_style_helper.gd](../scripts/ui/tool_tray_style_helper.gd)（1 处）——**已彻底移除 `TerrainSupportTray` 挂钩**（无冗余载体工具栏）
    - [shop_ui.gd](../scripts/ui/shop_ui.gd)（4 处）、[map_chrome_helper.gd](../scripts/ui/map_chrome_helper.gd)（6 处）、[map_post_battle_controller.gd](../scripts/ui/map_post_battle_controller.gd)（3 处）
    - [achievements_overlay.gd](../scripts/ui/achievements_overlay.gd)（2 处）、[plant_almanac_overlay.gd](../scripts/ui/plant_almanac_overlay.gd)（1 处）、[starter_almanac_panel.gd](../scripts/ui/starter_almanac_panel.gd)（1 处）
    - [run_history_overlay.gd](../scripts/ui/run_history_overlay.gd)（2 处，仅保留历史标签兼容）
    - [weather_hud_pill.gd](../scripts/ui/weather_hud_pill.gd)（1 处，改接中性水域天气/地图判断）
  - 同时移除阶段 1.3 过渡期留下的旧元键（`waterworld_full_pool`、`waterworld_roof_waterpark`）。
- [x] **2.3 删除退役目录与测试并补齐兼容回归**
  - 清理 [mobile_reading_suite.gd](../tools/tests/mobile_reading_suite.gd#L410) 与第 468 行对 `SecretSeedChoiceOverlay._create` 的 2 处直接构造；
  - 从 [test_runner.gd](../tools/tests/test_runner.gd#L234) 移除 `secret_seeds_suite.gd` 注册，删除 [secret_seeds_suite.gd](../tools/tests/secret_seeds_suite.gd) 及对应 `.uid`；
  - 删除 `scripts/secret_seeds/`（12 个脚本 + `.uid`）、`scripts/ui/secret_seeds/`（4 个脚本 + `.uid`）及 `assets/secret_seeds/` 全部残留文件（`vampire_*.png`、`painful_*.png`、`party_*.png`、`costume_anchors.json`、`eye_regions.json` 及 `.import`）；
  - 新建 `tools/tests/legacy_run_compat_suite.gd` 并注册至 `test_runner.gd`：验证普通/每日/挑战/旅行存档正常读档、旧彩蛋进行中存档被拦截并生成备份（绝不误入普通爬塔）、历史 `secret_seed` 战绩只读加载展示、普通数字/文本地图种子解析正常。
- [x] **2.4 将长期美术开发原则写入 [AGENTS.md](../AGENTS.md)**
  - 在 [AGENTS.md](../AGENTS.md) 新增约定：全局机制严禁依赖为所有僵尸逐帧手工校准的外挂穿戴贴图；状态表现优先使用 `TintCompositor` 染色、通用状态图标、脚底光环、全局滤镜或独立粒子；仅对少数专属单位/Boss 制作独立完整序列帧。

> 2026-12-28 实施记录：用户确认以阶段 1 已知 27 项失败为基线，禁止新增失败、脚本错误或对象泄漏。保留旧 `user://` 存档与 `[secret_seeds]` 数据；退役内容已二次归档并逐文件验证（52 文件）。主线旧类引用归零，兼容键集中在 LegacyRunCompatService 及专项套件。13 套专项 143/143 通过；移动端种子与工具互斥实测通过；首轮全量新增 UL-5（原生旧档弹窗）已换成 PvZ 木质弹窗并复验通过，最终全量五步验收：前四步通过，第五步运行 135 套件，27 项失败与既有基线逐项一致（0 新失败、0 缺失失败、0 SCRIPT ERROR、0 ObjectDB 泄漏）；另有既有无效存档检测引发的 JSON/Base64/解压错误信息。按用户授权的既有失败基线，阶段 2 验收完成；并非原始全绿。额外故障注入专项 10/10 通过：备份路径写入失败时木质提示隐藏清理选项，禁止读档/清理，旧档内容逐字节保持，未启动新局。未启用阶段 3 地图、天气。

**阶段 2 验收门禁**：
- 执行 `git grep -E "SecretSeed|secret_seed" -- scripts/ scenes/ resources/ tools/`，确认残留仅限 `LegacyRunCompatService` 识别键、`run_history_*` 历史只读兼容键及 `legacy_run_compat_suite.gd`；
- 执行 `powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -ForceImport`，要求全部 5 步全绿（0 失败、0 脚本错误、0 ObjectDB 泄漏、全部脚本 `≤ 300` 行）。

---

## 阶段 3｜水域生态正式进入主线（P1 · “一拆三”产品化与专项平衡验收）

> 目标：把阶段 1 保留的高价值水域与滑道资产拆分为三个边界清晰、可独立控频控难的正式内容，让所有玩家在主线流程中自然体验。

- [x] **3.1 新动态天气「暴雨内涝（`flood_rain`）」**
  - 新建 `scripts/roguelike/flood_weather_service.gd`（避免膨胀 298L 的 [weather_catalog.gd](../scripts/maps/weather_catalog.gd) 与 297L 的 [weather_adaptability.gd](../scripts/maps/weather_adaptability.gd)）；
  - 分幕数值口径：
    - Act I：最早 `F7`，深水道 `0～1` 行、浅水坑 `2～3` 格、水路怪 `10%`、水生攻速 `+10%`（禁与高强度精英/特殊墓碑同出）；
    - Act II：最早 `F13`，深水道 `1` 行、浅水坑 `3～5` 格、水路怪 `15%`、水生攻速 `+10%`；
    - Act III：最早 `F25`，深水道 `1～2` 行、浅水坑 `4～6` 格、水路怪 `20%`、水生攻速 `+15%`；
  - 安全限制：深水道战前确定并预告；战斗中绝不把已种植陆地植物的格位变为深水；雨中新增浅水坑保留 2 秒蓝色水圈预警，不弹说明浮字；每条深水道开局预铺 `1` 片免费睡莲 + 未带正牌睡莲时由 [map_fallback_helper.gd](../scripts/maps/map_fallback_helper.gd) 自动补临时木筏（不强迫战前永久购买睡莲，也不新增独立载体工具栏）；
  - 接入 [map_weather_intel_helper.gd](../scripts/ui/map_weather_intel_helper.gd)、[battle_weather_detail_overlay.gd](../scripts/ui/battle_weather_detail_overlay.gd)、[weather_almanac_overlay.gd](../scripts/ui/weather_almanac_overlay.gd)、[weather_hud_pill.gd](../scripts/ui/weather_hud_pill.gd) 与商店水生对策前瞻。
- [x] **3.2 独立特殊水域地图「洪水后院（`flooded_yard`）」**
  - 注册地图预设（复用 [lawn_flooded_yard_day.jpg](../assets/backgrounds/lawn_flooded_yard_day.jpg)、[lawn_flooded_yard_night.jpg](../assets/backgrounds/lawn_flooded_yard_night.jpg) + `WaterLaneLayer` 5 条深水泳道 + 泳池清洁船 `pool_cleaner.png`）；
  - 参数：Act II～III 出现、每幕最多 `1` 次、暂不用于幕末 Boss 战；每行预铺 `1` 片免费睡莲 + 未带正牌睡莲时由 [map_fallback_helper.gd](../scripts/maps/map_fallback_helper.gd) 提供全水木筏兜底（开局 `5` 片、每旗帜波补 `3` 片、场上上限 `8` 片）；水生植物攻速 `+15%`；保留漂流瓶（50% `+25☀` / 30% `+5G` / 20% 直接在空水格生成免费睡莲，满场退回 `+25☀`，每场上限 `6` 个）；
  - 防卡死保护：节点提前标明全水域标记、地图生成器优先提供可绕行路线、未带水生植物亦可正常开局；同步排查并确认消除特殊地图「整场零种植」异常。
- [x] **3.3 特殊战斗节点「戴夫的屋顶水上乐园（`roof_waterpark`）」**
  - 在 Act II 后半段与 Act III 注册为特殊战斗节点（节点图标：小黄鸭 + 滑梯，复用 [lawn_roof_waterpark_day.jpg](../assets/backgrounds/lawn_roof_waterpark_day.jpg)、[lawn_roof_waterpark_night.jpg](../assets/backgrounds/lawn_roof_waterpark_night.jpg)）；
  - 规则：第 2、4 行为滑水道（随水左移 + 坚果/高坚果筑坝 + 左端合页滤水闸 + 喷水管/小黄鸭表现），第 1、3、5 行为陆地；
  - 战前/主动查看规则：「**屋顶水上乐园**：滑道上的植物会随水流向左漂移。利用坚果筑坝，可以稳定你的水上防线。」；战中仅保留水流箭头、浪花及音效，不自动弹说明文字；战后发放额外金币或水系饰品三选一奖励。
> 阶段 3 实施记录（2026-12-28）：三类水域内容通过真实 GameManager 路径验收；以最新任务口径取消独立睡莲工具栏，改自动木筏及漂流瓶直铺。专项 90/90 通过；首轮全量的 7 项新增回归已经修复（预算、物种上限、同层非强机制战斗备用、合法深水行、内涝图鉴提示），复跑交叉 100 通过、1 项既有失败。最终全量 136 套件，前四步通过，第五步仅同一批 27 项既有失败，新增失败/脚本错误/ObjectDB 泄漏均为 0。最终战役模拟（休闲、真菌流、631–634）4 局 3 通关，58 场战斗每场至少种植17株，零种植异常 0；真实遇内涝及屋顶水上乐园，分别种植34/20株。洪水后院另由真实战斗专项验证自动木筏和正常种植，本轮 Bot 未走入该节点。对照阶段 2 的同种子 631、632 均通关，阶段 3 的631止步F21屋顶、632仍通关；631未带花盆/睡莲且蘑菇短射程，虽非卡死，仍建议关注水上乐园难度，不将少量样本宣称为全流派平衡完成。金币与实际轨迹已归档。按既有失败基线，阶段 3 功能及回归验收完成。

- [x] **3.4 阶段 3 独立测试与战役模拟验收**
  - 新建 `tools/tests/flood_weather_suite.gd` 并注册：覆盖暴雨内涝分幕门槛/不覆写已种陆地格/浅水坑预警、洪水后院 5 行全水/绕行保障/漂流瓶 6 上限/零卡死、屋顶水上乐园节点生成/提示/奖励，以及三地图种植合法性与确定性出怪；
  - 执行全量 `qa_check.ps1` + 定向 [run_campaign_bot.py](../tools/run_campaign_bot.py) 模拟，确认零「整场零种植」异常，经济与胜率处于健康区间。

- [x] **3.5 水域视觉反馈与天气兼容修正（2026-12-28 审查反馈）**
  - 战场不再弹「积水预警」浮字、内涝首次说明卡以及滑道说明 Toast；保留 2 秒水圈、水流箭头、浪花音效、地图预告与主动查看说明；天气图鉴仍正常解锁。
  - 普通液态水域（泳池、运河、洪水后院、屋顶水上乐园，以及暴雨内涝方案）禁止雪、暴雪、冰雹；冲突天气确定性改为阴天，整条天气序列、预告、战斗及读档兼容统一处理，原有陆地寒冷生态不变。
  - 验收：天气/水域等专项 92/92；修订旧「泳池暴雪」测试为陆地暴雪并另验水域互斥，41/41 复验通过；全量 136 套件与原 27 项既有失败逐条一致，新增 0，脚本错误及 ObjectDB 泄漏 0。实际本地导入无错误，三张移动布局实机引擎截图确认水圈无浮字、水域雪花权重为 0。


---

## 阶段 4｜选择性回收其余高价值机制（P2 · 独立排期，不阻塞阶段 1–3）

> 按实际体验收益逐项排期落地，全部遵循新美术红线（零逐僵尸外挂穿戴贴图）。

- [ ] **4.1 稀有夜间天气「血月（`blood_moon`）」**
  - Act II 起夜间稀有出现；部分僵尸获实际啃咬伤害 `50%～75%` 吸血；大蒜禁疗 `8s`、路灯花光照压制吸血、火焰额外伤；
  - 视觉仅使用暗红月亮 + 全局滤镜 + `TintCompositor` 染色 + 通用血滴图标与粒子。
- [ ] **4.2 特殊商店奇遇「疯狂戴夫的周年大促」**
  - 每局出现上限 `1` 次：6 件商品 + `1` 次免费刷新 + 保底 `1` 件史诗 + 传奇权重 `1.5×` + 随机 `2` 件八折，作为中后期金币积压消费出口。
- [ ] **4.3 精英词缀「脆甲」**（择机合入，避免过早增加主线复杂度）
  - 额外获得基础生命 `50%` 护甲、护甲期间减伤 `15%`、破甲后 `6s` 易伤 `+60%`；使用通用护盾图标与碎裂效果，联动磁力菇/重装/EMP 破甲核心。
- [ ] **4.4 主线植物僵尸遭遇与传送带保龄球强化评估**
  - 单独评估将保护伞弹反敌弹、坚果连撞阶梯赏金作为对应主线小游戏或特殊遭遇的专属趣味强化。

---

- [ ] **4.5 独立冰封水域与破冰（设计候选，暂未实现）**
  - 仅困难战斗或特殊事件可提供「冰封湖面」独立地形；不与液态泳池/滑道随机叠加。战前标注冰层与可绕行路线，限制每幕出现频率。
  - 冰面可承载陆地单位，独立冰层耐久建议初值 3；巨型僵尸重击、冰车碾压或火焰融冰削减耐久，裂痕由浅至深，破冰前 2 秒仅视觉预警。冰面碎裂后变为真实水格，再启用睡莲、水生单位及水道寻路。
  - 禁止无预警直接删除已种植物；占用格暂缓破冰或提供限定的紧急载体/手套移栽窗口，并明确空格、载体、僵尸落水与冰面恢复规则。必须在独立测试中验收可破冰/路径/生存、无必带卡死局、冰层特效及困难节点的难度收益。冰层机制未完成前禁止任何含水地图随机下雪。

---

## 执行护栏与验收总表

| 阶段 | 核心产出 | 必过验收命令 / 判据 |
| --- | --- | --- |
| **阶段 1：冻结与拆离** | `tmp/archive_secret_seeds_sunset/` 备份；3 素材迁出；4 个水域服务（已移除冗余 `TerrainSupportTray`）；`water_terrain_suite.gd` + `waterpark_conveyor_suite.gd` | `qa_check.ps1 -ForceImport`（原彩蛋套件与 2 套新水域套件全绿，零泄漏） |
| **阶段 2：移除彩蛋系统** | 移除 16 个彩蛋脚本、穿戴资源与 95 处耦合；实装 `LegacyRunCompatService` + 历史只读保留 + `legacy_run_compat_suite.gd`；更新 [AGENTS.md](../AGENTS.md) | `git grep -E "SecretSeed|secret_seed"` 仅剩兼容键与测试；`qa_check.ps1 -ForceImport` 全 5 步全绿，全部脚本 `≤ 300` 行 |
| **阶段 3：水域进主线** | 「暴雨内涝」天气 + 「洪水后院」地图 + 「戴夫的屋顶水上乐园」节点；`flood_weather_suite.gd` | `qa_check.ps1` 全绿 + 定向 `run_campaign_bot.py` 零「整场零种植」异常、经济/胜率健康 |
| **阶段 4：选择性回收** | 按需独立交付血月天气、周年大促奇遇、脆甲词缀与主线小游戏强化 | 每项单独回归 + `qa_check.ps1` 验收（严守新美术红线） |
