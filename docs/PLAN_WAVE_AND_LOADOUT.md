# 方案：单关多小波 + 后期强化 + 原版式战前选卡

> 状态：待确认（未动代码）
> 决策依据：单关小波按楼层递增 2→6；后期"数值曲线 + 新特殊僵尸"；卡槽改原版式战前选卡；扩槽只走饰品渠道。

---

## 0. 现状体检（改前事实）

| 项目 | 现状 | 位置 |
|---|---|---|
| 单关波数 | **1 波**。`game_manager` 用 `start_node_wave()` 一次性把 `node.spawn_entries` 全喷出来，清场即结算 | `scripts/core/game_manager.gd:111` |
| `sub_waves` 字段 | 已算好 2/3/4，但**没有任何消费者**（纯显示用） | `scripts/roguelike/map_encounter_builder.gd:118` |
| 出怪预算 | `LAYER_BUDGETS = [0,95,130,165,210,265,285,290]`，末尾趋平，第 6/7 层几乎不涨 | 同上 `:48` |
| 幕倍率 | hp 1.00/1.34/1.70，speed 1.00/1.08/1.14，budget 1.00/1.28/1.58 | `scripts/roguelike/tower_act_config.gd:9` |
| 层内成长 | hp ×(0.86+0.085×(w-1))，最小出怪间隔 1.45s | `scripts/core/zombie_spawner.gd:85-87` |
| 僵尸种类 | 9 种，且 `filter_act_zombie_pool` 已做幕/层限制 | `resources/zombies/` |
| 未使用素材 | `assets/pvz/zombies/` 里 football / polevault / screendoor / jackinthebox / zomboni **美术齐全但没接进游戏** | `assets/pvz/zombies/` |
| 卡槽 | `MAX_DECK_SIZE = 6` 写死；买卡直接进卡槽，满 6 张只能替换 | `scripts/roguelike/run_data.gd:6` |
| 卡组消费点 | battle 种子栏、种植校验、DeckAdvisor、商店面板，都读 `RunData.deck` | `game_manager:245`、`hud:186`、`placement_preview:169` |
| 行数约束 | `scripts/**.gd` 单文件 ≤300 行；`zombie_base.gd` 已 **292 行** | `tools/tests/test_runner.gd` |

关键结论：**不是"后期太弱"，而是层内预算曲线尾巴压平 + 一关只有一波**。玩家在幕 2/3 感受到的是"一大波秒清、然后立刻结算"，所以又短又软。

---

## 1. 目标数值

### 1.1 单关小波（按楼层递增）

| 楼层 col | 1 | 2 | 3 | 4 | 5 | 6 | 7(BOSS) |
|---|---|---|---|---|---|---|---|
| 小波数 | 2 | 2 | 3 | 4 | 5 | 6 | 6 |
| 精英节点 | +1（封顶 6） | | | | | | |

- 单关总僵尸量按 `threat` 预算切分，**总和 = 原节点预算 ×1.0**，不缩水；小波权重 `1, 1.2, 1.4, …` 递增，最后一波最重（原版"最后一波僵尸总攻"手感）。
- 小波间隔：清场后 3.0s（BOSS 4.0s）播报 `第 x/N 波`，最后一波清场才结算。
- 预期单关时长：幕 1 前段 ~2 分钟 → 幕 3 后段 ~5 分钟。

### 1.2 后期强化

幕倍率上调（保守档，先按此值，实测后再调）：

| 幕 | hp_mult | speed_mult | budget_mult |
|---|---|---|---|
| I | 1.00 → 1.00 | 1.00 → 1.00 | 1.00 → 1.00 |
| II | 1.34 → **1.55** | 1.08 → **1.10** | 1.28 → **1.45** |
| III | 1.70 → **2.30** | 1.14 → **1.20** | 1.58 → **2.00** |

层内曲线：`LAYER_BUDGETS` → `[0, 100, 140, 190, 250, 330, 420, 460]`；hp 层内系数 `0.86+0.085w` → `0.85+0.11w`；出怪间隔下限 1.45 → 1.25s；BOSS 血量系数 2.6 → 3.2，精英 ×1.10 → ×1.25。

### 1.3 新增特殊僵尸（素材现成）

| id | 名称 | 机制 | 实现成本 |
|---|---|---|---|
| `football` | 橄榄球僵尸 | 高速 + 头盔护甲，血厚 | 纯数据 |
| `screendoor` | 铁闸门僵尸 | 高护甲铁门，破门后正常速度 | 纯数据 |
| `polevault` | 撑杆跳僵尸 | 跳过**第一株**植物后弃杆 | 行为钩子 |
| `zomboni` | 冰车僵尸 | 碾压沿途植物、留下冰道 | 行为钩子 |
| `jack_in_the_box` | 玩偶匣僵尸 | 死亡原地爆炸，伤及周围植物 | 行为钩子 |

出现节奏：幕 1 第 3 层起解锁 football/screendoor；幕 2 起 polevault；幕 2 第 4 层起 zomboni；幕 3 起 jack_in_the_box。全部走 `threat_cost` 预算，不额外加数量。

### 1.4 卡槽：原版式战前选卡

- **卡池（collection）**：买到的植物全部进这里，可无限积累，带星级与经验。
- **上场卡组（loadout）**：每场战斗前从卡池挑，长度 = 槽位容量。
- **槽位容量** = `6 + Σ饰品加成`，硬上限 **12**。
- 扩容渠道：只做饰品 —— `种子袋`（+1，common）、`大号种子袋`（+1，rare），可叠加到 12。

---

## 2. 原子化改动清单

每项独立成一次提交，可单独 revert。

### 提交 1 · feat(wave): 单关拆成多小波

| 文件 | 动作 |
|---|---|
| `scripts/core/node_wave_director.gd` | **新增**。纯 static：`split_entries(entries, sub_waves, rng)` 按 threat 权重切批；`weights_for(n)` |
| `scripts/core/game_manager.gd` | `_setup` 改为向 director 取第一批；`_on_all_zombies_defeated` 增加"还有下一批 → 延迟 3s 续喷 + 播报，不切场景"；新增 `_current_sub_wave` |
| `scripts/core/zombie_spawner.gd` | 新增 `feed_batch(entries)`（复用现有三段式编排，不改 `start_node_wave` 逻辑） |
| `scripts/ui/hud.gd` | 波次显示改为 `第 x/N 小波`（N 来自 node.sub_waves） |
| `scripts/roguelike/map_encounter_builder.gd` | `sub_waves` 改按上表计算（精英 +1，BOSS 6） |

验收：一关能连续打 N 波、波间有播报、最后一波才进商店；`wave_clear_repro` 不回归。

### 提交 2 · feat(zombie): 后期数值曲线拉陡

| 文件 | 动作 |
|---|---|
| `scripts/roguelike/tower_act_config.gd` | 幕倍率按 1.2 表改 |
| `scripts/roguelike/map_encounter_builder.gd` | `LAYER_BUDGETS` 换新表 |
| `scripts/core/zombie_spawner.gd` | 层内 hp 系数、间隔下限、BOSS/精英系数 |

验收：压测脚本输出"每关僵尸数/总血量"，幕 3 第 7 层应比改前 ≥2.2 倍。

### 提交 3 · feat(zombie): 橄榄球 + 铁闸门（纯数值）

`resources/zombies/football_zombie.tres`、`screendoor_zombie.tres`（新），`scenes/zombies/football.tscn`、`screendoor.tscn`（复制 basic.tscn 改 resource），`visual_assets.gd` 的 `ZOMBIE_SPRITE_ALIAS` 映射到 `assets/pvz/zombies/{football,screendoor}`，`map_encounter_builder.gd` 补预览标签，`tower_act_config.filter_act_zombie_pool` 补解锁条件。

### 提交 4 · feat(zombie): 撑杆跳 / 冰车 / 玩偶匣（行为）

| 文件 | 动作 |
|---|---|
| `scripts/zombies/zombie_special_moves.gd` | **新增**。static：`try_vault()`（跳跃位移 + 弃杆标记）、`try_crush()`（碾压前方植物）、`explode_on_death()` |
| `scripts/zombies/zombie_base.gd` | 只加 **≤6 行**调用（`_check_plant_collision` 前问一次 vault/crush，`die()` 里问一次 explode）；同时把 `_update_health_bar`、`_hit_flash` 两个短函数抽到 `zombie_visual_fx.gd`，把行数压回 ~270，守住 300 行约束 |
| 新增 3 组 .tres/.tscn | 同上模式 |

降级预案：若某行为在压测里不稳定，该僵尸退化为"纯数值变体"（例如撑杆跳退化为高机动轻甲），提交 3 的形态即可覆盖，不影响其他僵尸。

### 提交 5 · feat(deck): 卡池 / 上场卡组分离 + 容量 6→12

| 文件 | 动作 |
|---|---|
| `scripts/roguelike/run_data.gd` | 新增 `collection`、`BASE_SLOT_CAP=6`、`MAX_SLOT_CAP=12`、`get_slot_capacity()`、`deploy_loadout(indices)`；`add_plant_card` 改为写 collection；`MAX_DECK_SIZE` 保留为兼容别名 |
| `scripts/roguelike/run_save_service.gd` | 存档增加 `collection` + `save_version`；读到旧档自动 `collection = deck 副本` |
| `scripts/roguelike/shop_service.gd` / `shop_ui.gd` | 买卡/升星/分解作用于 collection；"满槽替换"流程删除（不再需要） |
| `scripts/roguelike/stat_pipeline.gd` | 汇总饰品 `deck_slots` 加成 → `get_slot_capacity()` 读它 |
| `resources/items/seed_bag.tres`、`seed_bag_large.tres` | **新增**饰品 |

验收：容量 6→12、超选被拒、饰品 +1 立刻生效、旧档能读。

### 提交 6 · feat(ui): 战前选卡界面

| 文件 | 动作 |
|---|---|
| `scenes/ui/choose_seeds.tscn` + `scripts/ui/choose_seeds_ui.gd` | **新增**。左卡池网格（按流派/星级排序）→ 右上场槽（`x/12`）；按钮：`上次阵容`、`推荐阵容`（复用 DeckAdvisor）、`开战`；非战斗节点不拦 |
| `scripts/ui/choose_seeds_renderer.gd` | 卡片渲染（沿用 shop 卡片样式，12 槽两行排布） |
| `scripts/ui/level_select_ui.gd` | `_launch_node` 对战斗节点先切选卡场景，选卡完成再进 battle |
| `scripts/roguelike/run_save_service.gd` | 记录 `last_loadout`，供"上次阵容" |

注意 `level_select_ui.gd` 现在 297 行（上限 300），**只允许 +3 行**：入口改动应封装成 `NodeLaunchFlow.open_if_combat(node)` 放在新文件里。

### 提交 7 · test + docs

- `tools/tests/node_wave_director_test.gd`：切批总量守恒、N 与楼层对应、波间推进不重复喷。
- `tools/tests/loadout_test.gd`：容量上限、饰品叠加、超选拒绝、存档往返。
- `tools/tests/zombie_pool_test.gd`：新僵尸在正确幕/层出现，幕 1 前两层不出现。
- `tools/tests/pacing_harness.gd`：跑满一关记录"总僵尸/总血量/游戏时长"，输出基线表。
- `tools/tests/ui_shot.tscn`（扩展 `map_shot`）：抓选卡界面截图。
- `docs/ROGUELIKE_EXPANSION_PLAN.md` 追加"波次与卡组 2.0"章节。

---

## 3. 验证方法

1. `--headless --import` → `test_runner.tscn`，基线 440 项必须全绿、stderr 为空（新增用例后总数上升）。
2. 三个新测试 + pacing harness 输出数值表，和改前基线对比（僵尸数 / 总血 / 单关时长）。
3. 离屏截图（`--position 4000,-4000`，不打扰桌面）：选卡界面、12 槽卡池、波次播报、新僵尸出场。
4. 手动冒烟（可选）：只跑一关，确认"最后一波清完才进商店"、选卡能跳过、旧存档能续。

---

## 4. 风险与回滚

| 风险 | 处理 |
|---|---|
| 多小波导致"清不干净卡住" | director 以 `wave_cleared` 事件驱动 + 15s 无怪兜底强制推进；`wave_clear_repro` 回归 |
| 选卡改动破坏存档 | 加 `save_version` + 旧档自动迁移；提交 5 附带存档往返测试 |
| 数值拉陡把前两幕变难 | 先给保守档（幕 2/3 各 +15%/ +35%），实测后单独调一个提交 |
| 行为型僵尸引入 bug | 每只僵尸一个独立开关；异常时退化为纯数值变体，不必回滚提交 4 全部 |
| 行数约束踩线 | `zombie_base.gd` 292→先抽函数到新文件；`level_select_ui.gd` 297→入口逻辑外置 |

回滚粒度：任一提交 `git revert <sha>` 即可，三项功能互不依赖（波次 / 数值 / 卡组）。

---

## 5. 工作量估计

- 提交 1–2（波次 + 数值）：约 0.5 天，改动集中在 3 个文件。
- 提交 3（纯数值僵尸）：约 0.3 天。
- 提交 4（行为僵尸）：约 0.8 天，最大不确定性在此。
- 提交 5–6（卡池 + 选卡界面）：约 1 天，涉及存档与 UI。
- 提交 7（测试/文档）：约 0.4 天。

建议顺序：1 → 2（先解决"短和软"）→ 5 → 6（再做卡槽）→ 3 → 4（最后加怪）。