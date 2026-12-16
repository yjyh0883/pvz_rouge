# pvz_rouge 架构地图与重构契约

所有路径相对于包含 `project.godot` 的项目根目录。定位模块后请直接核对最新源码。

## 1. Autoload 单例（`project.godot`）

| 名称 | 脚本路径 | 职责与约束 |
| --- | --- | --- |
| `EventBus` | `scripts/core/event_bus.gd` | 全局事件总线；硬上限 `<= 15` 个 `signal`（当前 11 个）。 |
| `DataRegistry` | `scripts/core/data_registry.gd` | 自动扫描加载 `resources/` 与 DLC 植物/僵尸/道具/地图/主题。 |
| `RunData` | `scripts/roguelike/run_data.gd` | 单局肉鸽状态、卡牌/饰品/大脑倾向与全局生命。 |
| `CheatPanel` | `scripts/debug/cheat_panel.gd` | 调试作弊面板。 |
| `AudioManager` | `scripts/audio/audio_manager.gd` | BGM 分轨、SFX 调度与音量控制。 |

## 2. 场景树 Group 解耦契约

跨模块禁止向上遍历 `get_parent()` 查找兄弟管理器，统一通过 Group 或信号获取：

- **单例控制器**：`"game_manager"`、`"grid_manager"`、`"battle_camera"`、`"zombie_spawner"`、`"tactical_controller"`、`"environment_controller"`、`"brain_trait_runtime"`、`"hud"`。
- **实体与场内对象**：`"plants"`、`"zombies"`、`"projectiles"`、`"gold_coins"`、`"garden_rake"`。

## 3. 核心模块入口

| 目录 | 关键脚本与契约要点 |
| --- | --- |
| `scripts/core/` | `game_manager.gd`、`zombie_spawner.gd`、`tactical_controller.gd`、`node_wave_director.gd`、`level_manager.gd`、`battle_camera.gd`、`factor_composer.gd`、`focus_fire_helper.gd`、`row_spawn_selector.gd`、`lawn_mower.gd`、`garden_rake.gd`。 |
| `scripts/grid/` | `grid_manager.gd`、`cell.gd`（管理 `main` / `carrier` / `shell` 多槽位及 `_sync_slot_layout()` 层级）。 |
| `scripts/maps/` | `environment_controller.gd`、`environment_service.gd`、`weather_adaptability.gd`、`weather_catalog.gd`、`weather_fx_helper.gd`、`weather_strike_helper.gd`、`weather_trinket_helper.gd`、`soil_ecology_service.gd`、`terrain_rule.gd`、`carrier_helper.gd`、`cell_slot_helper.gd`、`eco_aura_helper.gd`、`fog_renderer.gd`。 |
| `scripts/plants/` | `plant_base.gd`、各植物脚本与 `plant_damage_visuals.gd`；场景文件名必须与 `plant_id` 一致：`scenes/plants/<plant_id>.tscn`。 |
| `scripts/zombies/` | `zombie_base.gd`、`zombie_traits.gd`、`zombie_special_traits.gd`、`zombie_extended_traits.gd`、`zombie_siege_traits.gd`、`zombie_digger_traits.gd`、`zombie_gadget_helper.gd`、`zombie_basketball.gd`、`zombie_affix.gd`、`zombie_visual_assets.gd`、`zombie_cc_visuals.gd`、`zombie_damage_visuals.gd`、`zombie_death_fx.gd`、`yeti_treasure.gd`。场景命名契约：`scenes/zombies/<zombie_id>.tscn`（非 `<zombie_id>_zombie.tscn`）。 |
| `scripts/projectiles/` | `projectile_base.gd`、`lob_projectile.gd`、`lobbed_trajectory_helper.gd`、`pea.gd`、`ice_pea.gd`、`fume_wave.gd`、`star_projectile.gd`、`cattail_spike.gd`。 |
| `scripts/boss/` | `boss_fsm_controller.gd`、`boss_state_machine.gd`（`_exit_tree()` 必须调用 `dispose()` 断开引用环）、`boss_state.gd`、`boss_composite_state.gd`、`boss_skill_executor.gd`、`boss_skill_config.gd`。 |
| `scripts/roguelike/` | `run_data.gd`、`stat_pipeline.gd`、`economy_service.gd`、`shop_service.gd`、`starter_shop_service.gd`、`loadout_service.gd`、`plant_growth_service.gd`、`build_archetype_service.gd`、`build_combat_engine.gd`、`build_combat_offense.gd`、`brain_trait_*.gd`、`map_generator.gd`、`map_encounter_builder.gd`、`map_event_*.gd`、`tower_act_config.gd`、`difficulty_config.gd`、`deck_advisor.gd`、`reward_system.gd`、`save_service.gd`、`run_save_service.gd`。 |
| `scripts/ui/` | `hud.gd`、`shop_ui.gd`、`level_select_ui.gd`、`hero_select_ui.gd`、`placement_preview.gd`、`main_menu.gd` 及各拆分渲染器/辅助脚本（`*_renderer.gd`、`*_helper.gd`、`*_overlay.gd`）。 |
| `scripts/effects/` / `audio/` / `dlc/` / `resources_data/` | `tint_compositor.gd`、`body_shader_helper.gd`、`audio_manager.gd`、`bgm_layer_controller.gd`、`world_dlc_package.gd`、`world_dlc_registry.gd`、`plant_data.gd`、`zombie_data.gd`、`item_data.gd`、`theme_data.gd`、`battle_map_data.gd`、`hero_preset_data.gd`、`upgrade_data.gd`。 |

## 4. 不可破坏的架构契约

1. **`--script tools/validate_data.gd` 无 Autoload 编译边界**
   - 编译链路：`validate_data.gd` -> `PlantData` / `ZombieData` -> `StatPipeline` -> `WeatherAdaptability`；此外 `RunSaveService` 也显式规避 Autoload 静态依赖。
   - 任何被上述链路静态引用的 `RefCounted` 类或工具，**严禁静态引用** `EventBus`、`DataRegistry`、`RunData`、`AudioManager`、`CheatPanel` 或间接依赖它们的实体基类。
2. **统一运行时状态入口**
   - 多源染色与受击闪白：走实体 `TintCompositor`（`tint_comp`），禁止直接覆盖 `modulate`；自定义 `.gdshader` 需保留 `COLOR` / `v_modulate` 乘法链路。
   - 暂停 / 倍速 / 移速：走 `FactorComposer`（`set_pause_factor`、`set_time_scale_factor`、`speed_factors`），禁止直接写 `get_tree().paused` 或 `Engine.time_scale`。
   - 震屏与相机平移：走 `"battle_camera"` 组（`BattleCamera` / `FeedbackFX.shake_node()`）。
3. **全局战斗渲染层级（`scenes/game.tscn` + `cell.gd` + `pumpkin.gd`）**
   - `Background (-10)` < `GridManager / Cell / GroundEco (-5)` < `Pumpkin.shadow_sprite (-3)` < `carrier_plant (-2)` < `Pumpkin._back_shell (-1)` < `current_plant (0)` < `Pumpkin front shell (1)` < `ZombieBase (2)` < `ProjectileBase (3)` < `LawnMower (4)` < `ZombieBasketball (6)` < `EnvironmentController (40)`。
4. **存档与只读配置契约**
   - `SaveService` 读写 `user://pvz_brotato_save.cfg`（键位、音量、图鉴/地形记录）；`RunSaveService` 读写 `user://pvz_active_run.json`（`version == 1` 整备存档）。
   - `resources/` 下 `.tres` 运行时严格只读，重构不得引入运行时原地改写。

## 5. 300 行高风险热点脚本（优先拆出 Target）

以下脚本均已接近 300 行硬上限，任何新增或清理重构应先拆出独立的 `RefCounted` Helper/Service：

- **295–300 行**：`hud.gd` (300)、`shop_ui.gd` (299)、`game_manager.gd` (299)、`zombie_traits.gd` (298)、`brain_trait_runtime.gd` (298)、`weather_adaptability.gd` (298)、`tactical_controller.gd` (298)、`run_data.gd` (297)、`weather_fx_helper.gd` (297)、`level_select_ui.gd` (296)、`zombie_spawner.gd` (296)、`zombie_base.gd` (295)、`shop_service.gd` (295)
- **284–294 行**：`placement_preview.gd` (293)、`zombie_death_fx.gd` (290)、`plant_growth_service.gd` (290)、`soil_ecology_service.gd` (290)、`projectile_base.gd` (289)、`weather_catalog.gd` (288)、`map_generator.gd` (285)、`run_save_service.gd` (284)
