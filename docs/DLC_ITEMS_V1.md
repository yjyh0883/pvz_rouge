# 高协同 DLC 饰品设计说明（6 件扩展 · v1）

> 相关资源：`resources/items/{anchor_amulet,spore_bell,lotus_cradle,amber_lure,lucky_dice,hail_anvil}.tres`
> 效果核心：`scripts/roguelike/dlc_item_effects.gd`（`DlcItemEffects`）
> 抠图脚本：`tools/process_items_dlc.py`
> 来源索引：`assets/SOURCES.md` §18

---

## 1. 设计背景与卡池分布变化

本批 6 件饰品严格遵循「**1 条正面属性 + 1 条负面代价 + 1 条局内强反馈机制 + `synergy_tags` 严格为 2 个**」（满足 `balance_p0_test.gd` 校验上限），精准补齐 `mushroom`、`aquatic`、`carrier`、`homing` 等低频流派标签，并联动运河泳池僵尸（`pool_canal`）与天气冰雹机制。

- **饰品总量**：`41 → 47`（`+6`）
- **稀有度分布与定价梯度**：
  - `common`（白 · `28G`）：`16 → 18`（`+2`）
  - `rare`（蓝 · `36G`）：`16 → 18`（`+2`）
  - `epic`（紫 · `46G`）：`9 → 11`（`+2`）

### `synergy_tags` 前后计数对比

| 标签 | 原数量 | 扩展后 | 变化 | 新增贡献饰品 |
|---|---:|---:|---:|---|
| `mushroom` | 3 | 4 | `+1` | `spore_bell` |
| `aquatic` | 2 | 3 | `+1` | `anchor_amulet` |
| `carrier` | 2 | 3 | `+1` | `lotus_cradle` |
| `homing` | 2 | 3 | `+1` | `amber_lure` |
| `hardy` | 4 | 5 | `+1` | `hail_anvil` |
| `frost` | 6 | 7 | `+1` | `hail_anvil` |
| `support` | 7 | 9 | `+2` | `spore_bell`, `lucky_dice` |
| `producer` | 10 | 12 | `+2` | `lotus_cradle`, `lucky_dice` |
| `defender` | 12 | 13 | `+1` | `anchor_amulet` |
| `shooter` | 15 | 16 | `+1` | `amber_lure` |
| `bomber` | 8 | 8 | `0` | — |

---

## 2. 6 件饰品总览

| ID | 名称 | 稀有度 | 价格 | `theme_tags` | `synergy_tags` | `stat_mods` | 游戏内描述 |
|---|---|---|---:|---|---|---|---|
| `anchor_amulet` | 镇海船锚符 | `common` | 28 | `["common"]` | `["aquatic", "defender"]` | `{"attack_speed_pct": -0.05, "plant_hp_pct": 0.18}` | 生命+18% / 攻速-5% · 对水路/水坑僵尸伤+18%，受撒网/震停等攻击延迟-50% |
| `spore_bell` | 唤菌铜铃 | `common` | 28 | `["common", "mist_night"]` | `["mushroom", "support"]` | `{"harvesting": 12.0, "plant_hp_pct": -0.06}` | 脑收益+12 / 生命-6% · 每战首株菌菇返还+25☀，每3株菌菇全队暴击+3%(上限+18%) |
| `lotus_cradle` | 浮翠莲座 | `rare` | 36 | `["common"]` | `["carrier", "producer"]` | `{"plant_hp_pct": -0.08, "sun_efficiency": 0.14}` | 产阳+14% / 生命-8% · 载体或南瓜壳内植物伤+20%/速+12%，种下载体返还+10☀ |
| `amber_lure` | 琥珀诱蜂哨 | `rare` | 36 | `["common"]` | `["homing", "shooter"]` | `{"crit_chance": 0.10, "plant_hp_pct": -0.08}` | 暴击+10% / 生命-8% · 追踪/杨桃对最近僵尸伤+22%，暴击20%追加30穿刺伤 |
| `lucky_dice` | 戴夫的灌铅骰子 | `epic` | 46 | `["common"]` | `["support", "producer"]` | `{"crit_chance": 0.12, "harvesting": 15.0, "plant_hp_pct": -0.10}` | 暴击+12%/脑收益+15/血-10% · 每战结算掷1–6点：1-2得25☀、3-4得18G、5本幕速+4%、6大吉(+50☀/+25G/随机卡+1EXP) |
| `hail_anvil` | 寒霜锻铁砧 | `epic` | 46 | `["common", "frostbite_cave"]` | `["frost", "hardy"]` | `{"damage_pct": 0.10, "plant_hp_pct": 0.25, "sun_efficiency": -0.10}` | 生命+25%/伤+10%/阳-10% · 植物免疫冰雹砸伤；全队每累计承伤250在最近僵尸头顶召冰雹(35冰伤+减速) |

> 资源 `uid` 遵循 `uid://item_<id>`，图标路径为 `res://assets/items/generated/<id>.png`。

---

## 3. 单体机制与精确数值

### 3.1 `anchor_amulet` · 镇海船锚符
- **水路/积水易伤**：通过 `DlcItemEffects.get_anchor_vuln_mult(zombie)` 接入 `WeatherTrinketHelper.get_zombie_vuln_mult(zombie)`；当僵尸位于 `TerrainRule.TerrainType.WATER` 水格或 `puddle_level >= 1` 的水坑格时，承受伤害倍率乘以 `1.18`（与 `storm_copper_bell` 的 `1.12` 可叠乘）。
- **延迟抗性**：通过 `DlcItemEffects.get_delay_resist_mult()` 接入 `scripts/zombies/zombie_dlc_traits.gd` 的 4 处 `attack_timer` 延迟（`net_bind` `+2.0`、`totem_spore` `+0.9`、`anchor_break` `+1.0`、`bone_chill` `+1.0`），持有时统一乘以 `0.5`。

### 3.2 `spore_bell` · 唤菌铜铃
- **首株菌菇返阳**：波次重置时 `wave_spore_bell_used = false`；在 `BattlePlacementHelper` 放置植物后触发 `DlcItemEffects.on_plant_placed`，本战首次种下含 `"mushroom"` 标签植物时置 `wave_spore_bell_used = true`、返还 `+25☀`，并飘字 `🍄 +25☀ 唤菌`。
- **菌菇集群暴击**：`StatPipeline.get_total_stats()` 累加 `DlcItemEffects.get_spore_bell_crit_bonus(rd)`；扫描 `grid_manager.get_all_plants()` 中 `is_active` 且含 `"mushroom"` 标签的数量 `cnt`，全队暴击率增加 `minf(0.18, float(int(floorf(float(cnt) / 3.0))) * 0.03)`（即每 `3` 株 `+3%`，封顶 `+18%`）。

### 3.3 `lotus_cradle` · 浮翠莲座
- **载体内植物增益**：`PlantBase.get_effective_stat(stat)` 乘法链末尾接入 `DlcItemEffects.get_lotus_cradle_mult(self, stat)`；当所在格满足 `has_carrier() and carrier_plant != plant` 或 `has_shell() and shell_plant != plant` 时（载体与南瓜壳本体不自增益）：
  - `attack_damage` / `explosion_damage`：`× 1.20`
  - `attack_cooldown`：`× (1.0 / 1.12)`
- **种下载体返阳**：放置含 `"carrier"` 标签或 `cell_slot == "carrier"` 的植物时返还 `+10☀` 并飘字 `🪷 +10☀ 莲座`（当前 `lily_pad`、`flower_pot` 与 `pumpkin` 均带有 `"carrier"` 标签）。

### 3.4 `amber_lure` · 琥珀诱蜂哨
- **追踪子弹打标**：在 `CardInscriptionService.apply_to_projectile(plant, proj)` 中先调用 `DlcItemEffects.tag_projectile(plant, proj)`，凡 `plant_data.tags` 含 `"homing"`（如 `cattail`）或 `plant_id == "starfruit"` 的子弹均写入 `proj.set_meta("amber_lure_homing", true)`。
- **最左目标压制**：`ProjectileBase._hit_zombie()` 计算 `final_dmg` 时乘以 `DlcItemEffects.get_amber_lure_dmg_mult(self, zombie)`；查找 `"zombies"` 组中最左活跃僵尸 `min_x`，若目标满足 `position.x <= min_x + 24.0` 则伤害 `× 1.22`，否则 `1.0`。
- **暴击追加穿刺伤**：`BuildCombatOffense.on_projectile_hit()` 调用 `DlcItemEffects.on_projectile_hit(proj, z2d, is_crit)`；暴击时有 `20%` 概率对目标额外调用 `take_damage(30.0, "fume")`（穿透正面盾甲），未隐雾时飘字 `🐝 +30`。

### 3.5 `lucky_dice` · 戴夫的灌铅骰子
- **波次结算掷骰**：`GameManager._on_all_zombies_defeated()` 在发出 `EventBus.wave_cleared` 后调用 `DlcItemEffects.on_wave_cleared(self, RunData)`，通过 `RunRngService.next_for_run(r, "lucky_dice", current_wave).randi_range(1, 6)` 掷骰：
  - `1–2`：`+25☀`
  - `3–4`：`+18G`
  - `5`：写入 `RunModifierHelper` 本幕攻速加成 `lucky_dice_act_spd`（跨幕通过 `lucky_dice_act_idx` 对比后先归零），每次 `+0.04`，上限 `0.24`；由 `StatPipeline.get_total_stats()` 读取 `get_lucky_dice_speed_bonus(rd)` 注入 `attack_speed_pct`
  - `6`：`+50☀`、`+25G`，并从 `RunData.deck` 中随机抽取 1 株 `star < MAX_TIER`（4 阶）的卡牌调用 `add_plant_card(picked, 1, true)` 额外增加 `1` 点经验
  - 若 `gm.hud` 支持 `show_toast`，使用 `Color(1.0, 0.90, 0.35)` 弹出本轮掷骰结果提示。

### 3.6 `hail_anvil` · 寒霜锻铁砧
- **冰雹砸伤免疫**：`WeatherStrikeHelper.drop_hail_impact()` 通过 `not DlcItemEffects.is_hail_immune()` 使全队植物免疫随机冰雹砸伤。
- **承伤召冰雹反击**：`BuildCombatEngine.on_plant_bitten()` 开头调用 `DlcItemEffects.on_plant_damaged(plant, amount)`；全队累计承伤 `wave_hail_anvil_dmg >= 250.0` 时（波次重置归零），锁定距受击植物最近的活跃僵尸（若场上无活跃僵尸则暂存 `250.0` 等有敌再发）：
  - 扣除 `250.0`（余数上限保留 `249.0`）；
  - 对目标造成 `35.0` `"ice"` 伤害，若仍存活施加 `apply_slow(0.35, 1.5)`；
  - 通过 `environment_controller._fx` 播放 `spawn_hail_impact(bpos)` 并在未隐雾时飘字 `🧊 铁砧冰雹! 35`。

---

## 4. 代码架构与 11 处钩子落点

`DlcItemEffects`（`scripts/roguelike/dlc_item_effects.gd`）继承 `RefCounted`，**零静态引用** `RunData` / `DataRegistry` / `EventBus` / `GameManager` / `AudioManager` / `PlantBase` / `ZombieBase`，统一以 `Engine.get_main_loop()`、`ItemRelicBonusHelper.has_item()`、Group（`"grid_manager"` / `"environment_controller"` / `"zombies"`）及动态 `call`/`get` 解耦，确保 `tools/validate_data.gd --script` 在无 Autoload 环境下通过编译。

1. `scripts/roguelike/build_combat_engine.gd`：`reset_wave_counters()` 与 `on_plant_bitten()`
2. `scripts/maps/weather_trinket_helper.gd`：`get_zombie_vuln_mult()`
3. `scripts/zombies/zombie_dlc_traits.gd`：`net_bind`、`totem_spore`、`anchor_break`、`bone_chill` 4 处 `attack_timer` 增量
4. `scripts/core/battle_placement_helper.gd`：`on_plant_placed`
5. `scripts/plants/plant_base.gd`：`get_effective_stat()`
6. `scripts/roguelike/card_inscription_service.gd`：`apply_to_projectile()`
7. `scripts/projectiles/projectile_base.gd`：`_hit_zombie()` 伤害倍率链
8. `scripts/roguelike/build_combat_offense.gd`：`on_projectile_hit()`
9. `scripts/roguelike/stat_pipeline.gd`：`get_total_stats()`（`attack_speed_pct` 与 `crit_raw`）
10. `scripts/core/game_manager.gd`：`_on_all_zombies_defeated()`
11. `scripts/maps/weather_strike_helper.gd`：`drop_hail_impact()` 免疫判定

---

## 5. 图标抠图与全部 6 件内孔（`punch_ring_holes`）说明

- **批处理参数**：复用 `.agents/skills/pvz-gemini-art-pipeline/scripts/ingest_gemini_batch.py` 的 `remove_white_background(threshold=236, sat_max=28, max_work_dim=800, punch_ring_holes=...)` → `fit_canvas((128, 128), pad=8)`（内容最大 `112×112`），原图（`1536×1536` RGB 纯白底）归档至 `assets/generated_raw/items_dlc_batch/`（不入 Git）。

| 饰品 ID | `punch_ring_holes` | 内孔说明与高光保护策略 |
|---|---|---|
| `anchor_amulet` | `True` | 抠透顶部青铜圆环内部及天蓝色粗麻绳与锚杆夹缝处的封闭白底孔洞；中央海蓝宝石带蓝色饱和度，受 `mean_sat` 阈值保护不被误挖 |
| `amber_lure` | `True` | 抠透顶部黄铜小口哨吊环及红绳结处的封闭白底环孔；暖金琥珀与内部小金蜂呈高饱和琥珀色，不受影响 |
| `spore_bell` | `False` | 封闭实体铃铛造型，无贯穿式白底环孔；关闭内孔清理以保护铃舌荧光紫孢子高光点与紫红伞盖上的淡黄圆斑 |
| `lotus_cradle` | `False` | 双层翡翠玉雕实体莲盘，无贯穿式白底孔洞；关闭内孔清理以保护玉叶反光与中央暖金阳光晨露的亮白高光点 |
| `lucky_dice` | `False` | 封闭实心六面体骰子，无任何穿透内孔；关闭以保护暖奶黄/象牙米色骰面及钢片补丁高光（注：原图可见面点数为左 `3` / 顶 `5` / 右 `5`，作为“灌铅老千骰”视觉彩蛋保留） |
| `hail_anvil` | `False` | 厚重铸铁铁砧与冰晶实体，无贯穿式白底孔洞；关闭以保护铁砧侧沿寒霜结晶与顶部多面体冰晶的亮白高光 |

---

## 6. 测试与验收

- `tools/tests/balance_p1_test.gd`：已将饰品稀有度总数断言由 `16 / 16 / 9` 更新为 `18 / 18 / 11`。
- `tools/tests/test_runner.gd`：新增 `_suite_dlc_items_batch()`，校验 6 件新饰品注册、`synergy_tags.size() == 2`、`128×128` 图标加载、总数 `47`，并实测 6 条局内机制与零 ObjectDB 泄漏清理。
- 全量无头验收 `powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1`：`RESULT: PASS`（Steps 1–5 全部 PASS，**通过 1516 项，失败 0 项，0 stderr errors / 0 leaks**）。
