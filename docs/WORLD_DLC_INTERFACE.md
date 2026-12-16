# PvZ2 风格「世界 DLC」扩展接口说明

为保证当前主线模式专注、简洁且易于上手，当前版本主线默认开放 **经典草坪（`day_frontyard`）**，同时在底层完整预留了类似《植物大战僵尸2》多时空/多世界的模块化 **世界 DLC（World DLC）** 热插拔接口，后续可在**不改动核心代码**的前提下以外部 `.tres` 或 `.pck` 形式无侵入接入新世界。

## 1. 核心架构与类职责

| 模块 | 路径 | 职责 |
|---|---|---|
| `ThemeData` | `scripts/resources_data/theme_data.gd` | 世界配置 `.tres`，新增 `is_dlc`、`dlc_pack_id`、`dlc_version`、`unlock_condition_text`、`env_hazard_weights`、`bgm_id`、`boss_bgm_id` |
| `WorldDLCPackage` | `scripts/dlc/world_dlc_package.gd` | 世界扩展包清单资源，声明该世界的 `ThemeData`、`bgm_id`/`boss_bgm_id`、地图、专属植物/僵尸/饰品路径与自定义环境气候 |
| `WorldDLCRegistry` | `scripts/dlc/world_dlc_registry.gd` | 扫描 `res://dlc/worlds` 与 `user://dlc/worlds`，支持 `mount_pck_world(pck_path)` 动态加载 `.pck` 扩展包 |
| `DataRegistry` | `scripts/core/data_registry.gd` | 提供 `register_dlc_package(pkg)` 与 `get_custom_env_hazards()`，热注册新内容并融入波次/商店池 |
| `EnvironmentService` | `scripts/maps/environment_service.gd` | 支持读取 `theme.env_hazard_weights` 与 DLC 注入的 `custom_env_hazards` 按波次随机抽取 |

## 2. 如何新增一个世界 DLC 扩展包

1. 创建世界的 `ThemeData`（设置 `is_dlc = true` 与唯一 `dlc_pack_id`）和 `BattleMapData` `.tres`。
2. 准备该世界专属的植物/僵尸/饰品 `.tres` 及对应 `.tscn`（路径需满足 `scenes/plants/{id}.tscn` 与 `scenes/zombies/{id}.tscn`）。
3. 创建一份 `WorldDLCPackage` `.tres`，放入 `res://dlc/worlds/` 或随 `.pck` 放入 `user://dlc/worlds/`：
   - 填写 `pack_id`、`world_name`、`theme_resource_path`
   - 填入 `battle_map_paths`、`extra_plant_paths`、`extra_zombie_paths`、`extra_item_paths`
   - （可选）在 `custom_env_hazards` 注册该世界特有的气候干扰（如 `sandstorm`、`blizzard`）
4. 启动时 `DataRegistry._ready()` 会自动调用 `WorldDLCRegistry.scan_and_mount_installed_dlcs()`；若为热更新 `.pck`，调用 `WorldDLCRegistry.mount_pck_world("user://dlc/egypt.pck")` 即可立刻解锁并出现在选关界面中。

## 3. 预置独立世界 BGM 与动态高潮对轨（`BgmLayerController`）

`assets/audio/bgm/` 已预置 10 首独立世界 BGM，其中 7 组配有同步 `*_bass.ogg` 高潮音轨，在旗帜波 / 最终波自动叠轨增强：

- 现有世界：`mist_night`（+ `mist_night_bass`）、`frostbite_cave`
- 夜战/墓地变奏：`twilight_terror`（+ `twilight_terror_bass`）、`woody_tombstone`（+ `woody_tombstone_bass`）
- 未来 DLC 世界储备：`world_rainforest`（+ `_bass` & `world_rainforest_boss`）、`world_baiguling`（+ `_bass`）、`world_pansidong`（+ `_bass`）、`world_chinese_garden`（+ `_bass`）、`world_west_boss`

DLC 世界只需在 `ThemeData` / `WorldDLCPackage` 中填写 `bgm_id`（或同时放入同名 `*_bass.ogg`），战斗内即自动启用旗帜/最终波叠轨。

## 4. 进阶内容扩展接口（多槽位 / 抛物线投掷 / 分层 FSM Boss）

- **格子多槽位与紫卡升级（`PlantData` + `CellSlotHelper`）**：
  - `cell_slot`：`"main"`（默认主体）/ `"carrier"`（底部睡莲/花盆）/ `"shell"`（外层护盾壳，啃食优先承伤，铲除时先拆内层保留壳）。
  - `upgrade_from`：填写前置 `plant_id` 即为紫卡升级（需场上已有前置植物方可覆盖升级）。
  - `terrain_mask`：8 位地形位掩码（草地/水域/冰面/墓碑/能量砖/阳光砖/岩浆块/载体）；未配置（`0`）时完全兼容既有逻辑。
  - `lobbed_projectile = true`：启用三次贝塞尔拱形抛物线弹道（`"lob"` 伤害穿透正面铁门护甲）。
- **水陆选行亲和（`ZombieData.lane_affinity`）**：
  - 支持 `"land"` / `"water"` / `"both"`，由 `RowSpawnSelector` 结合双历史间隔平滑算法过滤并分配刷新行。
- **分层 FSM 真 Boss（`BossFsmController` + `BossSkillConfig`）**：
  - `ThemeData` / `WorldDLCPackage` 新增 `boss_skill_config_path`，可挂载自定义 `BossSkillConfig` `.tres` 定制三阶段阈值、召唤列表、践踏伤害与元素模式。
