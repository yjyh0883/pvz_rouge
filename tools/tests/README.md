# 自动化测试套件（无头 / Headless）

基于 **Godot 4.7** 无头（headless）模式的自动化 QA 与回归测试体系，全程无窗口后台运行。

当前规模：`tools/tests/test_runner.gd`（约 8,500 行）共注册 **149 项 `_run_suite` 套件**，其中包含 **104 个独立 `*_suite.gd` / `*_test.gd` 脚本模块**。

---

## 快速运行

### 方式一：统一 5 步 QA 门禁脚本（推荐）

```powershell
# 1. 增量回归：根据 git diff 自动映射最小套件（涉及核心公共代码或 >10 文件时回退 -Mode fast）
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Changed

# 2. 日常快速回归：跳过 slow 标签套件，复用内置 scene_smoke，并行执行数据校验与测试
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode fast

# 3. 精准筛选：按套件名子串或标签运行（逗号分隔，不区分大小写）
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Suite ui,map

# 4. 里程碑全量验收：含 slow 套件与独立 game.tscn / main_menu.tscn 冷启动冒烟
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -Mode full
```

常用开关参数：

| 参数 | 作用 |
| --- | --- |
| `-Changed` | 按当前改动文件自动推导最小 `-Suite` |
| `-Mode fast\|full` | `fast` 跳过 `slow` 套件并使用内置 `scene_smoke`；`full`（默认）执行全量验收 |
| `-Suite "<csv>"` | 仅运行名称或标签匹配项；默认跳过导入/数据校验/独立冒烟（可加 `-ForceImport`） |
| `-ForceImport` / `-SkipImport` | 强制或强制跳过无头 `--import` |
| `-StandaloneSmoke` / `-SkipSmoke` | 强制或跳过独立 `game.tscn` 与 `main_menu.tscn` 冷启动冒烟 |
| `-SkipTests` | 仅运行静态红线、导入、`validate_data.gd` 与冒烟检查 |
| `-TimeoutSec <sec>` | 覆盖单步超时看门狗（默认：import 90s / validate 60s / smoke 45s / suite 90s / fast 120s / full 240s） |
| `-GodotBin "<path>"` | 显式指定 Godot 控制台可执行文件路径（默认读取 `$env:GODOT_BIN` 或回退安装路径） |

### 方式二：批处理快捷入口 / 直接 CLI 调用

```powershell
# 快捷运行完整 test_runner.tscn
.\tools\tests\run_tests.cmd

# 直接调用 Godot 控制台版（用户参数需放在 -- 之后）
godot_console --headless --path . --fixed-fps 60 res://tools/tests/test_runner.tscn -- --fast
godot_console --headless --path . --fixed-fps 60 res://tools/tests/test_runner.tscn -- --suite=ui,map
godot_console --headless --path . --fixed-fps 60 res://tools/tests/test_runner.tscn -- --parse-only
```

- `--headless`：不创建渲染窗口，纯命令行运行。
- `--fixed-fps 60`：固定 60 帧步长高速推进。
- 退出码：`0` 全部通过，`1` 存在失败。

---

## `qa_check.ps1` 五阶段门禁与通过标准

1. **`[1/5]` 静态约束**：`scripts/**/*.gd` 单文件 `≤ 300` 行（`285..300` 输出 `[WARN]`）；`EventBus` 信号数 `1..15`；存在 `tmp/` 时必须有 `tmp/.gdignore`。
2. **`[2/5]` 智能资源导入（`--headless --import`）**：当 `.godot/imported` 存在且 `git status` 无新增/改动素材或缺失 `.uid` 时自动跳过。
3. **`[3/5]` 独立数据校验（`tools/validate_data.gd`，与 `[5/5]` 并行）**：零 Autoload 静态依赖校验全部植物/僵尸/流派/道具/主题/地图资源与场景引用，要求输出 `[validate_data] PASS` 且零报错。
4. **`[4/5]` 独立场景冒烟（`-Mode full` 或 `-StandaloneSmoke`）**：并行冷启动 `scenes/game.tscn --quit` 与 `scenes/main_menu.tscn --quit-after 30`，零脚本错误。
5. **`[5/5]` 回归测试运行器（与 `[3/5]` 并行）**：每 `150ms` 嗅探 stderr，遇 `Parse Error:` / `Compile Error:` / `Failed to load script` 立即早停；最终要求退出码 `0`、零 `[FAIL]`、零 `SCRIPT ERROR:`、零 `ObjectDB instances leaked` / `RID allocations` 泄漏。

---

## 标签筛选与现行覆盖矩阵

`_should_run_suite(sname, tags)` 会对 `-Suite` / `--suite=` 的每个词同时匹配**套件名子串**与**标签名**（不区分大小写）。

### 高频标签分布（按 `test_runner.gd` 注册统计）

| 标签 | 注册数 | 主要覆盖方向 |
| --- | ---: | --- |
| `combat` | 66 | 战斗网格、植物/僵尸技能、弹道、水域/洪涝/冰湖、药水、控制抗性、压测 |
| `ui` | 52 | 场景冒烟、HUD、商店布局、文案锁定、战内提示、堆叠血条与统一详情卡 |
| `roguelike` | 41 | 卡组构筑、大脑特质、双核共振、基因铭文、结局路线、进阶 A0–A15、旅行无尽 |
| `data` | 29 | `.tres` 合法性、图鉴解锁、结局印记、旧档兼容、本地遥测与历史记录 |
| `balance` | 23 | 第 2–6 轮及 V2 平衡基线、大脑首轮增强、经济/节奏曲线校验 |
| `map` | 11 | 地图拓扑、生态/天气/节日、水域地形、水上乐园传送带、洪涝与冰湖 |
| `shop` | 10 | 商店货位、购买刷新、促销、回收保底、杀戮尖塔化商店流程 |
| `izombie` | 7 | 「我是僵尸」肉鸽模式（MVP、卡牌、药剂、路线、爬塔、V2-A、V2-B） |
| `boss_behavior` | 5 | Boss 行为、控制流、巡游机制与演出特效 |
| `mobile` | 5 | Android 移动端适配、高频阅读字号、HUD/药水可读性与跨端存档 |
| `hero` | 5 | 流派英雄与大脑特质矩阵 |
| `slow` | 3 | `campaign`、`stress`、`soak`（`-Mode fast` 自动跳过） |

### 核心功能域覆盖速览
- **基础数据与场景**：`data`、`scene_smoke`、`ui_smoke`、`save`、`legacy_run_compat`、`run_telemetry`、`run_history`、`almanac_unlocks`、`ending_relics`。
- **肉鸽与构筑系统**：`build_archetypes`、`brain_traits`、`brain_buff_round1`、`tactician_rework`、`phase2_synergy_inscription`、`phase2_pacing_events`、`phase2_travel_cap`、`phase2_difficulty_ascension`（四档难度与 **A0–A15** 进阶）、`sts_overhaul_b1_b2` / `b3` / `b4`、`power_curse_items`、`vitality_*`、`heavy_ordnance`、`zen_garden_items`。
- **生态、天气与地形**：`terrain`、`weather_ecology_phase1`、`weather_trinkets`、`biome_env`、`water_terrain`、`waterpark_conveyor`、`flood_weather`、`frozen_lake`、`time_laststand`、`map_fallback_inherit`、`natural_pool`。
- **Boss、控制与自定义僵尸**：`boss_behavior_p0` / `p1`、`boss_control_flow`、`boss_patrol_deep`、`boss_cinematic_fx`、`boss_hp_bar_replace`、`cc_resistance`、`early_boss_v2`、`queen_runtime`、`marshal_runtime`、`lord_runtime`、`red_eye_tyrant_*`、`zomboss_runtime`、`canal_*`、`garden_death`、`duck_tube`、`zombotany`、`new_mechanic_zombies`。
- **战斗体验、UI 与双端适配**：`battle`、`plants`、`pvz12_plants`、`doom_shroom_crater`、`bowling_nuts`、`chaos_shovel`、`stacked_plant_hp`、`battle_zombie_intel`、`shop_ui_layout`、`ui_copy_lock`、`visual_hud_potion_polish`、`android_mobile`、`mobile_reading`、`mobile_save`。
- **「我是僵尸」独立模式**：`izombie_mvp`、`izombie_cards`、`izombie_tower`、`izombie_potions`、`izombie_routes`、`izombie_v2a`、`izombie_v2b`。
- **长时压测与泄漏**：`campaign`、`stress`、`soak`（归入 `slow` 标签）。

---

## 存档备份与测试隔离

`test_runner.gd` 启动时会备份并在退出时还原以下 **8 份本地文件**，不会污染真实试玩进度：
- `user://pvz_brotato_save.cfg`
- `user://zombie_natural_pool.cfg`
- `user://pvz_active_run.json`
- `user://pvz_travel_run.json`
- `user://pvz_travel_records.cfg`
- `RunHistoryService.DEFAULT_PATH`（对局历史文件）
- `IZombieSaveService.SAVE_FILE` 与其 `.tmp` 临时文件

此外，运行期间自动执行：
- 关闭 `RunTelemetryService.enabled` 与 `RunHistoryService.enabled`（`run_telemetry_test.gd` 使用独立临时目录并在完成后清理）；
- 开启 `UnlockService.bypass_for_test = true`；
- 设置 `ZombieNaturalPool.set_test_override(1)` 以便覆盖扩展僵尸池用例。

---

## 新增测试与维护约定

1. **禁止继续往 `test_runner.gd` 追加大段新测试函数**：
   - 新增玩法、平衡或 bugfix 专项回归时，在 `tools/tests/` 下新建独立 `*_suite.gd` 或 `*_test.gd`（`extends RefCounted`，暴露 `static func run(r: Node) -> void`，可参考 `p4_test_suite.gd`、`stacked_plant_hp_suite.gd`）。
   - 在 `test_runner.gd` 中仅添加 1 行 `await _run_suite("name", ["tag1", "tag2"], Callable(preload("res://tools/tests/xxx_suite.gd"), "run").bind(self))`。
   - 既有内联用例遵循「改到哪拆到哪」渐进迁出。
2. **帧时序与泄漏纪律**：
   - Godot 4 中 `await get_tree().process_frame` 会在当帧 `_process()` **之前**恢复执行；若需观测 `_process()` 产生的状态变化，至少等待两帧 `process_frame`。
   - 新增场景/节点测试结束后应及时 `queue_free()` 并避免留下 `RefCounted` 循环引用，防止退出报 `ObjectDB instances leaked`。
3. **测试隔离边界**：`assets/` 中已入库资源随仓库分发，测试运行不依赖 `tmp/`。

---

## 配套诊断工具与移动端画板

- **`tools/validate_data.gd`**：独立无 Autoload 资源完整性校验脚本（`godot_console --headless --path . --script res://tools/validate_data.gd`）。
- **`tools/campaign_bot.tscn`**：自动战役运行机器人场景。
- **`tools/tests/*_probe.tscn` / `*_shot.tscn`**：专项探针与抓图工具（如 `imitater_probe.tscn`、`node_wave_probe.tscn`、`map_shot.tscn`、`zombie_fx_shot.tscn`、`wave_clear_repro.tscn`、`wave_flow_harness.tscn`）。
- **`tools/android_board/`**：配合 `.agents/skills/pvz-android-artboard` 使用的离线安卓真机画板场景脚本（产出写入 `tmp/android_board/`，不污染 Git）。
