# 稀世爽剧饰品与 Boss 临终诅咒系统设计方案 V1

> 状态：V1.0 已接入本地开发版。11 件资源、战斗效果、黑市、商店 / 营地净化与加冕入口已接线。  
> 定稿日期：2026-12-21  
> 关联设计：[DLC_ITEMS_V1.md](file:///e:/workspace/pvz_rouge/docs/DLC_ITEMS_V1.md) · [FEATURED_CONTENT_PACK_V1.md](file:///e:/workspace/pvz_rouge/docs/FEATURED_CONTENT_PACK_V1.md) · [MULTI_MAP_TIME_LASTSTAND_V1.md](file:///e:/workspace/pvz_rouge/docs/MULTI_MAP_TIME_LASTSTAND_V1.md)  
> 约束：严守 `AGENTS.md` 硬红线（脚本 ≤ 300 行、`EventBus` ≤ 15 信号、共享 `.tres` 运行时只读、独立 `--script` 零 Autoload 静态引用、UI 文案精简）与 `balance_p0_test.gd` 校验契约

---

## 一、设计定位与「爽剧 ↔ 诅咒」双向闭环

本扩展包引入 **6 件稀世爽剧引擎饰品 + 5 件高压诅咒饰品**，并彻底移除“开局菜单自选挂载诅咒”的冗杂入口，改为更具戏剧张力的 **「黑市契约 + 高难度击败阶段 Boss 遭其临终施咒」** 双通道机制：

- **爽剧引擎（Power）**：将玩家局内已有的**金币、卡组规模/星阶、溢出暴击、累计击杀、饰品藏品数、溢出阳光**全部转化为肉眼可见的质变缩放（加特林攻速、零 CD 狂拍、超级红暴溅射、太阳轨道炮）；
- **高压诅咒（Curse）**：在高难度击败阶段 Boss 后立刻施加专属临终诅咒，打破“刚拿完传奇圣物就平推到底”的疲软感；
- **反杀与逆转**：支持在商店/休整营地净化，也支持带咒硬扛赢取**「逆境加冕」**（高额金币 + 脑细胞 + 保底刷稀世爽剧饰品），甚至配合 **万宝博物冠** 将诅咒直接转化为双倍珍宝膨胀！

```mermaid
flowchart TD
    A["推进幕次与常规发育"] --> B{"遭遇黑市/恶魔契约?"}
    B -- "签契约" --> C["免费豪取稀世爽剧饰品 + 挂载1道随机诅咒"]
    B -- "继续战斗" --> D["迎战本幕阶段 Boss"]
    C --> D
    D --> E["击败 Boss: 选 3 选 1 传奇圣物"]
    E --> F{"是否带咒通关?"}
    F -- "是" --> G["触发逆境加冕: +60G/脑细胞+25%/保底刷稀世饰品"]
    F -- "否" --> H{"难度为 hard / nightmare / Asc>=5?"}
    G --> H
    H -- "是" --> I["触发 Boss 专属临终诅咒 (去重抽取)"]
    H -- "否" --> J["进入下一幕"]
    I --> K["生成受诅咒影响的新幕 DAG 地图"]
    K --> L{"应对策略"}
    L -- "商店60G / 营地净化" --> M["移除诅咒求稳推进"]
    L -- "保留 / 万宝博物冠反转" --> N["诅咒当2件珍宝叠伤 + 冲下次加冕"]
    M --> A
    N --> A
    J --> A
```

---

## 二、稀世强势饰品设计（6 件 · 爽剧引擎）

> 获取定位：高价稀世商店池（`56G–68G`，受权重与门槛控制）、精英/秘藏低概率大奖、逆境加冕保底刷新、或黑市/恶魔契约换取。所有成长缩放均带**高上限软封顶**，兼顾割草爽感与数值稳定性。

### 1. 参数总览表

| `item_id` | 名称 | 稀有度 | 商店价 | `theme_tags` | `synergy_tags` | 核心缩放上限 | 游戏内精简描述 |
| --- | --- | --- | ---: | --- | --- | --- | --- |
| `gilded_metronome` | 黄金节拍器 | `legend` | 64 | `["common"]` | `["producer", "shooter"]` | 攻速 `+140%` | 每10G攻速+3.5%(上限+140%)；≥150G每5发必爆黄金弹掉+1G(战限30G) |
| `botanist_codex` | 植物学全书 | `legend` | 66 | `["common"]` | `["support", "producer"]` | 伤 `+72%` / CD `-36%` | 每携带1张不同卡伤+6%；总星阶每3阶全卡CD-4%(上限-36%)；≥3张4阶全卡-15☀ |
| `overdrive_prism` | 溢爆光棱镜 | `legend` | 62 | `["common"]` | `["shooter", "homing"]` | 无硬顶（按暴击溢出） | 暴击+25%；暴击超100%每1%转+2.5%暴伤并触发超级红暴(1.2格40%溅射) |
| `reaper_sickle` | 狂宴收割镰 | `epic` | 56 | `["common"]` | `["bomber", "shooter"]` | 永久伤 `+90%` | 每累计击杀20僵伤+2%(上限+90%)；1.5s连杀3僵触发4s攻速+35%并+15☀(冷6s) |
| `collector_crown` | 万宝博物冠 | `legend` | 68 | `["common"]` | `["support", "defender"]` | 伤`+80%`/速`+60%`/血`+100%` | 每件其他饰品或圣物伤+4%/速+3%/血+5%(计20件)；每件诅咒按2件计 |
| `sun_supernova` | 超新星聚阳核 | `epic` | 58 | `["common"]` | `["producer", "bomber"]` | 每 `50☀` 触发 1 发 | ≥300☀时每收50☀(满阳也计)，于最高血僵头顶降220真伤耀斑+3s灼烧 |

### 2. 单体机制、爽点与美术抠图预判

1. **`gilded_metronome` · 黄金节拍器（金币 → 攻速）**
   - **缩放公式**：`bonus_spd = minf(1.40, float(int(gold / 10)) * 0.035)`（`400G` 拉满，普通豌豆直接变加特林）。
   - **高潮彩蛋**：当 `gold >= 150` 时，每第 `5` 发子弹进化为 `1.5×` 伤害必爆「黄金子弹」，命中爆 `+1G`（`wave_gold_bullet_cap = 30`）。
   - **博弈与协同**：花钱会即时降速，与囤钱升息（`relic_greed_chalice`）形成绝佳正循环；天敌为 `curse_tax_collector`。
   - **美术 / 抠图**：黄铜发条节拍器摆锤顶嵌闪亮金币 · `punch_ring_holes = True`（抠透摆杆两侧镂空）。

2. **`botanist_codex` · 植物学全书（卡组数据 → 伤害 + 减 CD + 降费）**
   - **博采众长**：统计 `RunData.deck` 中去重后 `plant_id` 数量 `n`，`bonus_dmg = float(n) * 0.06`（12 卡槽满编 **`+72%`**）。
   - **炉火纯青**：统计全卡组 `sum(star)`，`cd_reduction = minf(0.36, float(int(total_stars / 3)) * 0.04)`。
   - **大师批注**：`tier4_count >= 3` 时全卡种植费用固定 **`-15☀`**（保底 `25☀`）。
   - **最佳拍档**：`dave_toolbox`（`+2` 卡槽）+ `relic_botanical_belt`。
   - **美术 / 抠图**：烫金皮革植物厚典带翡翠书签 · `punch_ring_holes = False`。

3. **`overdrive_prism` · 溢爆光棱镜（暴击溢出 → 超级红暴核弹）**
   - **机制**：基础暴击 `+25%`；若汇总暴击率 `crit_raw > 1.0`，实际暴击锁 `100%`，溢出 `overflow = crit_raw - 1.0` 转化为 `overflow * 2.5` 暴击伤害倍率，并触发大字号红金「超级红暴」，向目标周围 `1.2` 格溅射 `40%` 冲击波伤害。
   - **美术 / 抠图**：悬浮金色棱镜折射赤红光束 · `punch_ring_holes = False`。

4. **`reaper_sickle` · 狂宴收割镰（击杀滚雪球 → 永久叠伤 + 连杀狂热）**
   - **机制**：读取 `RunData.total_zombies_killed`，`perm_dmg = minf(0.90, float(int(kills / 20)) * 0.02)`；维护 `1.5s` 击杀时间窗，达 `3` 杀即触发 `4s` 狂热（攻速 `+35%`）并喷 `+15☀`（内置冷却 `6s`）。
   - **美术 / 抠图**：暗银弯月镰刃缠绕绯红藤蔓 · `punch_ring_holes = False`。

5. **`collector_crown` · 万宝博物冠（收藏数 → 全维数值怪 + 诅咒养蛊反转）**
   - **缩放公式**：`score = min(20, other_items_and_relics + curse_count * 2)`；分别提供 `dmg = score * 0.04`、`spd = score * 0.03`、`hp = score * 0.05`（最高 `+80%伤 / +60%速 / +100%血`）。
   - **核心反转**：别人避之不及的 Boss 临终诅咒，在持有万宝冠后直接成为**双倍属性养料**。
   - **美术 / 抠图**：镶满各色微型宝石的卡通黄金王冠 · `punch_ring_holes = True`（酌情保留宝石饱和度）。

6. **`sun_supernova` · 超新星聚阳核（溢出阳光 → 太阳轨道炮）**
   - **机制**：当 `current_sun >= 300` 时，每次收集阳光（即使达到 `max_sun` 上限）累计 `supernova_pool`；每满 `50` 立即在场上当前血量最高僵尸头顶降下「耀斑天罚」，造成 **`220` 范围真伤 + `3s` 灼烧 + 微震屏**（经 `"battle_camera"` 组统一触发）。
   - **美术 / 抠图**：燃烧金日核外环绕发光白炽轨道圈 · `punch_ring_holes = False`。

---

## 三、高压诅咒饰品设计（5 件 · `is_curse = true`）

> 隔离红线：全部诅咒资源标记 `is_curse = true`，**绝不进入普通商店货架、秘藏宝箱或常规精英随机池**；`synergy_tags` 留空且不占常规饰品羁绊位。

| `item_id` | 名称 | 核心诅咒规则 | 迫使玩家做出的战术应变 | 图标美术 / 抠图预判 |
| --- | --- | --- | --- | --- |
| `curse_iron_carapace` | 铁壁冥甲咒 | 无甲僵尸额外生成 **`120` 临时骨甲**；有甲僵尸护甲值 **`×1.50`**；非穿透直射对护甲伤 **`-15%`** | 逼迫转型穿透流（大喷菇/日晷月刃/折光棱镜草）、磁力破甲或高爆灰烬 | 裂纹暗铁冥盾缠紫黑锁链 · `False` |
| `curse_warlord_horn` | 血战号角咒 | 下一幕大地图**精英节点 `+3`**（对接 `opts["extra_elites"]`）；普通战旗帜波 **`60%`** 概率额外空降 **`1` 只精英头领怪** | 极大提升防线压力；成型爽剧构筑可借此高频刷精英雪球 | 暗铜沾血战角裂纹发光 · `False` |
| `curse_tax_collector` | 贪婪税吏契 | 每战开局阳光 **`-50☀`**（保底 `50☀`）；商店商品与刷新涨价 **`+25%`**；战后强制扣缴持有金币 **`12%`** | 精准狙击囤钱流（黄金节拍器天敌），倒逼每关及时花钱转战力 | 封蜡黑皮税账夹暗紫算盘 · `False` |
| `curse_frost_shackle` | 寒枷滞冷咒 | 全卡冷却 **`+25%`**、首波准备 **`-2.5s`**；场上有植物阵亡时，对应卡槽额外冰封 **`4s`** | 严禁随意卖炮灰，极度考验护盾壳（南瓜头/荆棘琥珀壳）与减 CD 引擎 | 结霜黑铁脚镣悬蓝紫咒印 · `True` |
| `curse_chaos_eclipse` | 蚀月狂潮咒 | 僵尸移速 **`+15%`**；战斗中取消晴朗天气，必定进入高危气象（雷暴/暴雪/浓雾/酷暑权重翻倍且加速切换） | 把 `WeatherCatalog` 拉成修罗场，强迫配齐照明、火炬与抗候对策卡 | 被紫影吞噬的血月日食徽记 · `False` |

---

## 四、诅咒获取、Boss 临终施咒与净化 / 加冕规则

### 1. 两大获取途径（已移除开局自选挂载菜单）

1. **黑市 / 恶魔契约奇遇事件（全难度可遇）**：
   - 免费任选 1 件「稀世爽剧饰品」或巨额补给，代价是强制塞入 `1` 道随机未拥有诅咒。
2. **高难度击败阶段 Boss 触发「Boss 临终诅咒」（对接 [difficulty_config.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/difficulty_config.gd) 与 `AscensionConfig`）**：

| 难度条件 | 是否触发 Boss 临终诅咒 | 净化限制 | 定位 |
| --- | --- | --- | --- |
| `casual`（休闲） / `normal`（标准） | **不触发** | 商店 `60G` 或营地净化 | 保持轻松割草与标准平衡 |
| `hard`（困难） | **触发**：击败第 I / II 幕 Boss（及通往第 IV 幕时的第 III 幕 Boss）必受 **1 道专属临终诅咒** | 商店 `60G` 或休整营地 1 次行动 | 花钱解咒 vs 带咒加冕博弈 |
| `nightmare`（噩梦）或 `Ascension ≥ 5` | **强化触发**：必受专属临终诅咒 | **禁止普通商店直接买断**，仅可在休整营地净化或带咒硬扛 | 极限高压挑战 / 双倍加冕 |

### 2. 9 位阶段 Boss → 专属临终诅咒精准映射表

完全对接 [boss_roster_catalog.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/boss_roster_catalog.gd#L6-L85) 的 `ACT_BOSSES` 目录：

| 幕次 | 首领（`variant_id`） | 专属临终诅咒 | 机制契合点 |
| --- | --- | --- | --- |
| 第 I 幕 | `a1_football_captain` · 狂锋橄榄球长 | `curse_warlord_horn`（血战号角咒） | 哨声召集精英特训营 |
| 第 I 幕 | `a1_catapult_siege` · 攻城投石巨匠 | `curse_tax_collector`（贪婪税吏契） | 呼应其台词“砸碎你的阳光经济” |
| 第 I 幕 | `a1_disco_duke` · 炫彩舞王大公 | `curse_chaos_eclipse`（蚀月狂潮咒） | 聚光灯狂热失控、扰乱天象 |
| 第 II 幕 | `a2_zomboni_emperor` · 霜碾冰车巨霸 | `curse_frost_shackle`（寒枷滞冷咒） | 寒霜冰封卡槽、延缓布阵 |
| 第 II 幕 | `a2_spider_queen` · 盘丝蛛母 | `curse_iron_carapace`（铁壁冥甲咒） | 蛛甲结茧硬化全军 |
| 第 II 幕 | `a2_jack_overlord` · 爆裂玩偶领主 | `curse_chaos_eclipse`（蚀月狂潮咒） | 魔音暴走加速全军 |
| 第 III 幕 *(进第 IV 幕/无尽)* | `a3_gargantuar_king` · 红眼巨人霸主 | `curse_iron_carapace`（铁壁冥甲咒） | 巨力重甲压境 |
| 第 III 幕 *(进第 IV 幕/无尽)* | `a3_baiguling_marshal` · 白骨旗主 | `curse_warlord_horn`（血战号角咒） | 呼应其台词“号角倾巢而出” |
| 第 III 幕 *(进第 IV 幕/无尽)* | `a3_dancing_duke` · 永夜舞王统帅 | `curse_frost_shackle`（寒枷滞冷咒） | 永夜华尔兹滞缓出卡节奏 |

- **防重复兜底**：若玩家已持有该 Boss 对应诅咒（如黑市已签过），按局内确定性 RNG（`RunRngService`）从尚未持有的诅咒池中抽取 1 道；5 道全部持有时不再重复叠层（改转发给下一幕敌人生命 `+10%` 提示）。

### 3. 结算时序、净化与「逆境加冕」
- **Boss 战后时序**：击败阶段 Boss → 先进行常规 `3 选 1 传奇圣物` → 若**带咒击破**先结算「逆境加冕」奖励 → 切入下一幕前弹出简洁的 **「Boss 临终诅咒」** 印记提示（首领头像 + 诅咒图标）→ 调用 `MapGenerator` 生成受新诅咒影响的大地图（如 `curse_warlord_horn` 立即让新幕精英 `+3`）。
- **净化规则**：诅咒**不可直接丢弃**；`hard` 及以下可在商店花 `60G` 或休整营地耗 1 次行动净化（移除指定 1 道）；`nightmare` / `Asc ≥ 5` 仅限休整营地净化。
- **逆境加冕（风险回报）**：每带着 `1` 道诅咒击破阶段 Boss，结算：
  - 立即获得 **`+60G`**（`nightmare` / `Asc ≥ 5` 翻倍为 **`+120G`**）；
  - 本幕战后脑细胞奖励倍率 **`+25%`**（多道可累加）；
  - 下一幕首个商店或秘藏宝箱**保底刷新 1 件未拥有的稀世爽剧饰品**。

---

## 五、工程落地架构与现有模块接线清单

### 1. 新增纯静态 `RefCounted` 服务（严守 ≤ 300 行与零 Autoload 静态引用）

| 新增脚本路径 | 类名 | 预计行数 | 核心职责与建议 API |
| --- | --- | --- | --- |
| `scripts/roguelike/power_curse_item_effects.gd` | `PowerCurseItemEffects` | ~210 | 集中承载 6 稀世 + 5 诅咒计算与钩子：`get_stat_bonuses(rd)`、`get_card_cd_mult(rd)`、`get_card_sun_cost_delta(rd)`、`is_gold_bullet_shot(gm)`、`on_crit_overdrive(proj, z, overflow)`、`on_zombie_killed(gm, z)`、`on_sun_collected(gm, amount)`、`apply_iron_carapace(zombie)`、`should_spawn_horn_elite(rng)`、`on_plant_died_shackle(gm, plant_id)`、`apply_tax_after_wave(rd)` |
| `scripts/roguelike/boss_curse_service.gd` | `BossCurseService` | ~110 | `should_apply_boss_curse(rd)`、`can_shop_purify(rd)`、`resolve_curse_for_boss(variant_id, owned_items, rng)`、`apply_post_boss_transition(rd, boss_variant_id, rng)`、`purify_curse(rd, curse_id)`、`get_owned_curses(rd)`、`compute_coronation_reward(rd)` |

### 2. 数据契约与零改动存档设计
- [item_data.gd](file:///e:/workspace/pvz_rouge/scripts/resources_data/item_data.gd)（当前 26 行）新增向后兼容字段：
  ```gdscript
  @export var is_curse: bool = false
  ```
- 普通商店、秘藏宝箱与随机饰品池统一过滤 `not it.is_curse`；
- 所有局内瞬态计数（如 `supernova_pool`、`gold_bullet_count`、`coronation_rare_guaranteed`）统一存入 `RunData.run_modifiers`，**零改动已达 300/300 行的 `run_save_service.gd`**，旧存档 100% 向后兼容；
- `EventBus` 维持 `11/15` 信号（**0 新增信号**）。

### 3. 现有模块最小接线表

| 现有文件 | 接线改动 | 红线提醒 |
| --- | --- | --- |
| [item_data.gd](file:///e:/workspace/pvz_rouge/scripts/resources_data/item_data.gd) | 新增 `@export var is_curse: bool = false` | 保持共享 `.tres` 只读 |
| [stat_pipeline.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/stat_pipeline.gd) | 汇总处累加 `PowerCurseItemEffects.get_stat_bonuses(rd)` 并处理 `overdrive_prism` 暴击溢出返回 | 新增 ≤ 8 行 |
| [map_generator.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/map_generator.gd#L69) | 传入 `extra_elites += 3`（当持有 `curse_warlord_horn`） | 新增 ≤ 4 行 |
| [shop_service.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/shop_service.gd) | 过滤 `is_curse`；叠加 `curse_tax_collector` 涨价 `+25%`；支持 `60G` 净化入口（非噩梦）与加冕保底稀世刷新 | 严守 ≤ 300 行 |
| `scripts/core/game_manager.gd` | 挂接 `sun_supernova` 收阳计数、`curse_tax_collector` 开局扣阳与战后扣税、`reaper_sickle` 连杀狂热 | 委托 Helper，禁止堆逻辑 |
| `scripts/zombies/zombie_spawner.gd` & `zombie_base.gd` | `curse_iron_carapace` 骨甲/护甲 `×1.5` 与非穿透减伤；`curse_warlord_horn` 旗帜波混编精英；`curse_chaos_eclipse` 移速 `+15%` | 不直接覆写 `Engine.time_scale` |
| `scripts/maps/weather_catalog.gd` | 若持有 `curse_chaos_eclipse` 则取消 `clear` 仅选高危气象 | 当前 295+ 行！**仅加 2 行委托调用** |
| `scripts/roguelike/tower_act_config.gd` | Boss 战跨幕推进处调用 `BossCurseService.apply_post_boss_transition()` | 仅加 ≤ 6 行委托 |
| `scripts/roguelike/map_event_catalog.gd` / `map_event_service.gd` | 新增黑市/恶魔契约事件及休整营地「净化诅咒」条件选项（仅持咒时显示） | 按钮仅保留核心动作短名，禁括号解释 |

### 4. UI 精简规范（严守 `AGENTS.md` 第 4 节）
- 诅咒饰品在持有栏与图鉴统一使用**暗紫裂纹边框**区别于普通饰品；
- 净化按钮仅保留 `净化诅咒`（附价格 `60G` 或无价），禁用 `净化诅咒（移除 1 个负面效果）` 式括号解释；
- Boss 临终诅咒弹出条仅展示首领头像、诅咒图标与紧凑名称/数值，详情置入 `tooltip_text`。

---

## 六、分阶段实施排期与自动化验收清单

### Phase P0：数据契约、稀世引擎与 Boss 临终诅咒闭环
- [ ] `ItemData` 新增 `is_curse: bool = false`
- [ ] 创建 6 件稀世 + 5 件诅咒 `.tres` 资源文件
- [ ] 实现 `PowerCurseItemEffects` 与 `BossCurseService`
- [ ] 接线 `StatPipeline`、`MapGenerator`、`ZombieSpawner`、`GameManager`、`TowerActConfig`

### Phase P1：净化入口、黑市事件与 UI 表现
- [ ] `ShopService` 接入池隔离、`curse_tax_collector` 涨价、加冕稀世保底及 `hard` 级 `60G` 净化
- [ ] 休整营地与奇遇事件接入「净化诅咒」与「黑市恶魔契约」
- [ ] 持有栏诅咒暗紫框、Boss 临终诅咒简短演出与超级红暴飘字反馈

### Phase P2：美术图标入库与图鉴整合
- [ ] 按 `pvz-gemini-art-pipeline` 批量生成 11 件 `128×128` 透明图标（按上表设置 `punch_ring_holes`）
- [ ] 登记 `assets/SOURCES.md` 并纳入饰品图鉴筛选分组

### 自动化验收与门禁标准
新增专项测试套件 `tools/tests/power_curse_items_suite.gd` 并注册进 `tools/tests/test_runner.gd`，断言覆盖：
- **PC-1**：`gilded_metronome` 金币→攻速缩放与 `+140%` 上限封顶、黄金子弹每战 `30G` 封顶；
- **PC-2**：`botanist_codex` 按卡组去重数加伤、总星阶减 CD（上限 `-36%`）、3 张 4 阶减 `15☀`（保底 `25☀`）；
- **PC-3**：`overdrive_prism` 暴击率 `> 100%` 溢出转暴伤与溅射，`collector_crown` 诅咒双倍计入且封顶 20 件；
- **PC-4**：`reaper_sickle` 击杀叠伤封顶 `+90%` 与连杀狂热 `6s` 内置冷却；`sun_supernova` `≥ 300☀` 每 `50☀` 触发耀斑天罚；
- **PC-5**：`is_curse = true` 饰品 100% 隔离出普通商店/宝箱池，且 `balance_p0_test.gd` 全量通过；
- **PC-6**：5 道诅咒各自核心效果验证（骨甲/护甲 `×1.5`、精英节点 `+3`、初阳保底 `50☀` 与扣税 `12%`、阵亡冰封卡槽 `4s`、取消晴朗天气）；
- **PC-7**：`BossCurseService` 在 `casual/normal` 不触发、`hard` 必触发且允许商店净化、`nightmare/Asc>=5` 禁商店净化且加冕金币翻倍，以及 Boss 专属映射与防重复兜底正确；
- **PC-8**：`collector_crown` + Boss 诅咒联动计为 `2` 件珍宝；旧存档无诅咒键时加载零报错。

交付前必须通过项目无头全量验收脚本：
```powershell
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
```
