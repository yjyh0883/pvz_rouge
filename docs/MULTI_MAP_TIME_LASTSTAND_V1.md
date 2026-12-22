# 多地图抽取、现实时间映射与重伤机制设计方案 V1

> 状态：V1.0 定稿，P0 / P1 / P2 已实现  
> 定稿日期：2026-12-21  
> 约束：严守 `AGENTS.md` 硬红线（脚本 ≤ 300 行、`EventBus` ≤ 15 信号、共享 `.tres` 运行时只读、独立 `--script` 零 Autoload 静态引用、UI 文案精简与 `LockIcon` 视觉规范）

---

## 一、设计目标与核心决策闭环

### 1. 现状痛点与设计取舍
在当前版本中，[map_encounter_builder.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/map_encounter_builder.gd#L23-L26) 与 [tower_act_config.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/tower_act_config.gd#L121-L147) 对节点的 `time_of_day` 与 `terrain_preset` 采用**逐点独立随机**生成；同时 [run_data.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/run_data.gd) 中的 `run_lives` 在 `5♥` 与 `1♥` 之间没有任何战斗体验差异，休整营地也偏向单一回血或练卡。

相比额外引入一根需要长期维护的「疲劳条」，本方案直接移除疲劳系统，改为盘活游戏已有的 `run_lives`（与卖血奇遇、铲子、禅境手套、昼夜生态天然互通），构建零额外心智负担的三轴闭环：

> **选路（季节地图 + 节点耗时） → 推动 24h 现实时间与季节气象 → 血量博弈（主动卖血或残局触发 `1♥`「重伤」：肾上腺素爆发 + 急放手抖） ↔ 休整营地（回血退出重伤 vs 扎营候时切换昼夜 vs 残血高收益成长）**。

---

## 二、多地图抽取与推进机制（定稿：方案 C）

### 1. 抽取模式对比与选型

| 方案 | 抽取方式 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A. 每层纯随机抽池** | 每层 2–4 个节点从全部 7 张地图中随机抽取 | 新鲜度高、分路差异大 | 生态割裂；缺睡莲/花盆时易遇泳池/屋顶导致软锁 | 不推荐 |
| **B. 纯按时间顺序固定推进** | 按幕/天数锁死单一地图 | 叙事连贯、构筑预期稳 | 同幕 12 关地形单调，肉鸽重玩变数偏低 | 不推荐 |
| **C. 季节主骨架 + 加权地图袋 + 同层互斥（定稿）** | 幕 = 季节主生态，每幕构建加权地图袋，同层多分支互斥抽图 | 兼顾季节推进感、分路博弈与构筑可控性，天然兼容现有 7 张地图与 DLC 扩展 | 需对强机制地形补齐反软锁护栏 | **采用** |

### 2. 四季地图袋配比与现有资源映射

基于 `resources/maps/*.tres` 现有 7 张 `BattleMapData` 资源（`frontyard_standard`、`frontyard_sod3row`、`pool_canal_5row`、`roof_standard`、`frost_lanes`、`night_graveyard`、`pansidong_cavern`）及 [scene_background_catalog.gd](file:///e:/workspace/pvz_rouge/scripts/maps/scene_background_catalog.gd)，每幕按 **50% 主场生态 + 35% 关联变体 + 15% 客串奇观** 构建本幕地图袋（Weighted Bag）：

| 季节 | 主场生态（50%） | 关联变体（35%） | 客串奇观（15%） | 生态特色 |
| --- | --- | --- | --- | --- |
| **春（`season=0`）** | `frontyard_standard`、`frontyard_sod3row`（搭配 `power_tiles`、`sun_ruins`） | `pool_canal_5row`（春汛运河，中后段出现） | `roof_standard` | 节奏友好，阳光充足 |
| **夏（`season=1`）** | `pool_canal_5row`、暴雨前院（`lava_rift`） | `roof_standard`（高温屋顶） | `pansidong_cavern`（避暑溶洞，荫蔽无酷暑） | 酷暑/雷暴与水路感电 |
| **秋（`season=2`）** | `night_graveyard`（`graves`、`cursed_crypt`）、`roof_standard` | `pansidong_cavern` | `pool_canal_5row`（秋雾运河） | 迷雾与夜战叠加 |
| **冬（`season=3`）** | `frost_lanes`（`ice_lanes`、`frost_basin`） | `night_graveyard`、`roof_standard`（寒夜高地） | `lava_rift`（地热温泉裂谷） | 严寒与冰道加速 |

### 3. 主线季节映射策略（低风险平滑过渡）
- **V1 默认映射**：保持现有 **3 幕主线** 结构不拆改——`Act 1 = 春`（阳光前院）、`Act 2 = 冬`（霜裂冰原）、`Act 3 = 秋夜`（永夜荒墓）；**隐藏第 IV 幕与无尽旅行**进入 `春 → 夏（运河酷暑） → 秋（荒墓迷雾） → 冬（霜裂冰原）` 完整四季循环。
- **可扩展预留**：在 `SeasonMapDirector` 中配置显式 `season_schedule` 映射表，后续若将主线扩为 4 幕完整四季，仅需改表配置即可零重构切换。

### 4. 抽袋规则与反软锁护栏
1. **同层互斥**：同一层存在 ≥ 2 个战斗节点时，强制至少抽取 **2 种不同 `map_id` / `terrain_preset`**，保证分叉路线具备真实选图博弈。
2. **连出衰减**：若上一层全部父节点均为某地图 `M`，本层抽取 `M` 的权重乘以 **`0.35`**，避免连续 3 关重复同地形。
3. **分路必留兼容线**：同层刷出强机制地形（`pool_canal_5row` 需水生/睡莲，或 `roof_standard` 需花盆/投掷）时，同层另一条可达路径保底为常规陆地地形（草坪/墓阵/冰道），除非玩家当前卡组已持有对应载具卡。
4. **前瞻 3 层商店预警**：扩展 [map_generator.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/map_generator.gd#L197-L229) 的 `get_upcoming_counter_tags()`，加入 `"pool"` 与 `"roof"` 标签；前方 3 层内存在水路或屋顶节点时，商店与选卡池自动抬升睡莲/花盆/投手权重。

---

## 三、游戏内时间 ↔ 现实时间映射模型

### 1. 尺度校准说明（对齐 12 层/幕架构）

当前 [tower_act_config.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/tower_act_config.gd#L6-L7) 与 [balance_curve_service.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/balance_curve_service.gd) 设定每幕固定 **12 层**（第 1–11 层推进，第 11 层必为 `REST`，第 12 层为 `BOSS`）。统一时钟内核支持两套耗时配置表：

| 模式 | 耗时配置表 `node_hour_costs` | 单幕（12 层）总耗时 | 昼夜体验 | 适用范围 |
| --- | --- | --- | --- | --- |
| **方案 1：`weighted`（主线默认定稿）** | 常规战 / 商店 / 奇遇 / 宝箱 = **`1h`**；精英战 / Boss 战 = **`2h`**；营地修复防线 = **`2h`**；营地扎营候时 = **`6h`**；深度冥想 / 园丁特训 = **`1h`** | 约 **18–24h（≈ 1 整天）** | 单幕自然完整走完 **白昼→黄昏→黑夜→次日黎明** | 主线 3 幕（及隐藏第 IV 幕）爬塔 |
| **方案 2：`fixed_1h`（无尽等比）** | 所有常规节点统一 **`1h`**；营地扎营候时 = **`6h`**；跨幕/跨轮连续累计不重置 | 常规推进 `12h`（候时 `+6h`） | 完整 24 关 ≈ 1 天；可按每 24h 或每 6 轮循环四季 | 无尽旅行模式（18 轮封顶） |

### 2. 三级时间轴数学定义

系统维护单调递增的整数小时时钟 `total_hours: int`（开局固定为 **`8`**，即 **Day 1 · 08:00**，确保首战处于晴朗白昼）：

- **当前天数**：`day_index = int(total_hours / 24) + 1`
- **当前钟点**：`hour_of_day = posmod(total_hours, 24)`（取值 `0..23`）
- **当前季节**：
  - 主线模式：查 `SeasonMapDirector.resolve_season_for_act(act_index)`；
  - 无尽模式：按 `posmod(int(total_hours / 24), 4)` 或每 6 轮切换一季。
- **跨幕换季对齐**：击败本幕 Boss 晋升下一幕时，`total_hours` 向上对齐到下一个清晨 `08:00`。

### 3. 24 小时昼夜四时段映射

| 现实钟点 | 时段 ID | 展示名 | 天降阳光间隔（兼容现有基线） | 视觉与生态规则 |
| --- | --- | --- | --- | --- |
| `05:00–07:59` | `dawn` | 黎明 | `11.5s` | 暖金微光 tint，晨雾概率提升，菌菇仍保持苏醒 |
| `08:00–16:59` | `day` | 白昼 | `10.5s` | 标准明亮底图，向日葵稳定发挥，`heatwave` 仅此时段可触发 |
| `17:00–19:59` | `dusk` | 黄昏 | `12.5s` | 橙红余晖 tint（沿用 `Color(1.0, 0.80, 0.64)`），雷暴转化率上升 |
| `20:00–04:59` | `night` | 黑夜 | `17.0s` | 切换夜景底图，菌菇免唤醒活跃，战后脑细胞 **`+15%`**，解锁 `night_sprinter` |

### 4. 四季 × 气象状态机联动

直接对接 [weather_catalog.gd](file:///e:/workspace/pvz_rouge/scripts/maps/weather_catalog.gd) 的 `PRIMARY_DEFS`、`temp_day` / `temp_night` 与 `VALID_TRANSITIONS`，季节权重表统一置于 `SeasonMapDirector`：

| 季节 | 温度偏移 | 优势气象权重 | 特色生态影响 |
| --- | --- | --- | --- |
| **春** | `0°C` | `clear`(45%) / `overcast`(25%) / `rain`(25%) / `haze_fog`(5%) | 天降阳光频率 `+5%`，发育友好 |
| **夏** | `+6°C` | `heatwave`(30%) / `clear`(25%) / `rain`(20%) / `thunderstorm`(25%) | 白昼易酷暑，黄昏/夜易雷暴，联动水路感电 |
| **秋** | `-3°C` | `overcast`(30%) / `haze_fog`·`dense_fog`(35%) / `rain`(20%) / `thunderstorm`(15%) | 迷雾与夜战叠加，提升视野/照明植物价值 |
| **冬** | `-12°C` | `snow`(40%) / `blizzard`(20%) / `hail`(20%) / `overcast`(20%) | 严寒与冰道联动，提升火炬/熔岩/耐寒植物地位 |

### 5. 架构解耦契约：静态地形蓝图 vs 动态抵达昼夜

因不同路径耗时不同且营地扎营候时会推进 `+6h`，同一未来节点在实际抵达时可能处于不同昼夜：

1. **静态蓝图（DAG 生成时固定）**：`map_id`、`terrain_preset`、波次预算、`wave_mod`、基础僵尸编队。
2. **动态环境（预览时预测 / 入战时按实时 `total_hours` 结算）**：
   - 大地图悬停节点时调用 `RunTimeService.estimate_arrival_hour()` 预测抵达时刻与昼夜；
   - 进入战斗前按实时 `total_hours` 覆写 `time_of_day`、更新温差/夜行怪补丁，并通过 [scene_background_catalog.gd](file:///e:/workspace/pvz_rouge/scripts/maps/scene_background_catalog.gd) 解析对应底图与 tint。
3. **视觉锁定特例**：地下洞穴（`pansidong_cavern`）及持有 `relic_eternal_night`（【永夜怀表】）时，仅锁定视觉底图与无天阳规则，**后台 `total_hours` 时钟照常推进**。

---

## 四、重伤（`run_lives == 1`）与休整节点联动机制

### 1. 触发契约（纯无状态判定，零新增存档字段）
- **触发条件**：`int(RunData.run_lives) == 1`。
- **锁存时机**：入战初始化瞬间判定一次并锁存当场生效态，避免战中表现闪烁；
- **自然退出与再进入**：跨幕默认在 [run_data.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/run_data.gd#L200) 执行 `heal_run_lives(1)` 拉回 `2♥` 自动退出重伤；玩家在奇遇事件中主动卖血至 `1♥` 可再次进入。

### 2. 重伤 Buff：肾上腺素爆发

不惩罚输出与发育，将 `1♥` 残局转化为**高爆发、强节奏、高回报**的翻盘体验：

| 词条 | 数值 | 设计意图 |
| --- | --- | --- |
| **重伤火力** | 全植物伤害 **`+22%`**、暴击率 **`+10%`** | 赋予濒死局清场翻盘的高光时刻 |
| **急中生智** | 全卡冷却 **`-15%`** | 加快残局成阵与救急节奏 |
| **决死赏金** | 战后金币与脑细胞 **`+20%`** | 鼓励高手主动在事件卖血控 `1♥` 走精英线博高收益 |

### 3. 重伤 Debuff：紧张手抖（定稿：方案 1 · 急放手抖 + `0.45s` 屏息稳手）

取消原「前排脆化 / 禁余阳结转」，**仅保留「紧张手抖」一项极具临场感的交互负面**（叠加 `1♥` 天然零容错，保持词条简明好记）：

- **核心规则**：
  - 处于 `1♥` 重伤时，玩家选卡并悬停（或移动端拖拽按住）目标格的前 **`0.45s`** 为**「手抖态」**：预览虚影高频微颤，周围可偏移的合法邻格显示淡色虚框；
  - 若玩家在 `< 0.45s` 内**仓促落子**，植物将向相邻合法格**随机偏移 1 格**；
  - 若玩家顶着尸潮压力在目标格**悬停稳住 ≥ `0.45s`**，微颤收敛且稳手进度环满、边框转绿，落子即可**精准种植**。
- **4 条防劝退红线**：
  1. **只偏到合法空格，绝不吞卡/吞阳**：偏移候选集必须通过 `MultiCellHelper.can_place_footprint()` 校验；**优先同行左/右 `±1` 列**（打乱前后排而不直接漏防整行），同行无空格再取上/下邻格；若四周完全无合法格，则在**原格正常落子**。
  2. **明确豁免急救与特殊交互**：
     - 灰烬/一次性急救植物（如樱桃炸弹、窝瓜、辣椒、寒冰菇等）；
     - 同格堆叠升阶（`can_stack == true`）；
     - 载具铺垫（睡莲、花盆）；
     - 禅境手套移位（保留手套与铲子作为「放歪后的精准补救手段」）。
  3. **清晰视觉反馈，绝不像 Bug**：选卡悬停时虚影微颤 + 稳手进度环；落偏瞬间从意图格划出短弧线弹跳至实际格，并弹出短飘字 `手抖`。
  4. **极简不叠加**：不叠加植物生命衰减、禁余阳结转或僵尸移速强化等额外负面词条。

### 4. 休整营地（`REST`）四选一升级表

升级 [map_event_catalog.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/map_event_catalog.gd#L163-L184) 中的 `get_rest_event()`，使其同时串联 **血量重伤开关 × 现实时间调昼夜 × 残血成长红利**：

| 营地选项 | 时间推进 | 常规效果 | 处于 `1♥` 重伤时的专属联动 | 策略博弈点 |
| --- | --- | --- | --- | --- |
| **修复防线** | `+2h` | 恢复生命并修满推车（`relic_overfertilize` 禁用） | 明确提示：**回血并退出「重伤」** | 求稳保命，放弃 `1♥` 高爆发与手抖 |
| **扎营候时** | **`+6h`** | 主动推进 6 小时切换昼夜 + 下战初阳 **`+40☀`**（**不回血**） | **保留 `1♥` 重伤**；无禁修车圣物时额外免费修满 1–2 辆受损推车；`relic_overfertilize` 下仅禁修车、下战初阳提升至 **`+50☀`** | 菌菇流主动等黑夜、向日葵流熬到天亮；`过度施肥` 也不再浪费营地 |
| **深度冥想** | `+1h` | 原有脑细胞经验奖励 | 触发**「重伤顿悟」**：脑细胞收益额外 **`+30%`** | 敢带 `1♥` 冲线的高风险成长回报 |
| **园丁特训** | `+1h` | 原有指定植物 `+1 / +2 EXP` | 触发**「重伤特训」**：额外再 **`+1 EXP`** | 残血搏命拉满核心主 C 星级 |

### 5. 与现有 Boss 圣物协同
- **`relic_overfertilize`（过度施肥，`rest_heal_disabled = true`）**：仅禁用「修复防线」及「扎营候时」中的修车子效果，保留调时 + 初阳 `+50☀` 与重伤冥想/特训加成，不形成营地废点。
- **`relic_burn_bridges`（破釜沉舟，永久拆 2/4 行推车）**：与 `1♥` 高压爆发强契合，自然催生高风险速通流派。
- **`relic_eternal_night`（永夜怀表，`forced_night = true`）**：仅锁黑夜视觉与无天阳，后台 `total_hours` 照常走字，与 `1♥` 全卡 CD `-15%` 叠加形成高节奏夜战爽感。

---

## 五、技术架构与 `pvz_rouge` 代码落地说明

### 1. 运行状态流转图

```mermaid
flowchart TD
    A["开局初始化: Day 1 08:00 / 春"] --> B["SeasonMapDirector 生成本幕季节地图袋与 DAG"]
    B --> C["大地图界面: 悬停节点预测抵达时刻与昼夜"]
    C --> D["玩家点击可达节点"]
    D --> E{"节点类型?"}
    E -- "战斗/精英/Boss" --> F["按实时 total_hours 解析昼夜/天气/背景"]
    F --> G["LastStandService 判定 run_lives == 1"]
    G --> H["进入战斗: 注入重伤 Buff / 手抖态 / 营地初阳"]
    H --> I["战中种植: 悬停 < 0.45s 急放偏移 / >= 0.45s 稳手精准"]
    I --> J["战后结算: total_hours += Δh, 重伤赏金 +20%"]
    E -- "商店/奇遇/宝箱" --> K["执行事件: total_hours += 1h"]
    E -- "休整营地 REST" --> L{"选择营地动作"}
    L -- "修复防线 (+2h)" --> M["回血修车并退出重伤"]
    L -- "扎营候时 (+6h)" --> N["推进 6h 换昼夜 + 初阳加成 (保留重伤)"]
    L -- "深度冥想 / 园丁特训 (+1h)" --> O["脑细胞或 EXP (1♥ 触发专属加成)"]
    J --> P{"是否击败本幕 Boss?"}
    K --> C
    M --> C
    N --> C
    O --> C
    P -- "否" --> C
    P -- "是" --> Q["跨幕换季: 对齐次日 08:00, heal_run_lives(1) 脱离重伤"]
    Q --> B
```

### 2. 新增纯静态 `RefCounted` 服务（严守 ≤ 300 行与零 Autoload 静态引用）

为兼容独立 `--script` 数据校验（`tools/validate_data.gd`），以下 3 个新服务均禁止静态引用 `GameManager`、`DataRegistry`、`RunData`、`EventBus`、`AudioManager` 等全局单例，统一通过参数传入动态读写：

| 新增脚本路径 | 类名 | 预计行数 | 核心职责与建议 API |
| --- | --- | --- | --- |
| `scripts/roguelike/run_time_service.gd` | `RunTimeService` | ~135 | `get_state(rd)`、`ensure_state(rd, mode)`、`get_node_hour_cost(node, mode)`、`advance_hours(rd, delta_h)`、`advance_node(rd, node)`、`advance_to_next_morning(rd, act_index)`、`resolve_time_of_day(hour_of_day)`、`estimate_arrival_hour(rd, node)`、`format_clock_compact(rd)` |
| `scripts/roguelike/last_stand_service.gd` | `LastStandService` | ~95 | `is_active(rd)`、`get_combat_mods(rd)`、`is_jitter_exempt(plant_data, can_stack)`、`get_steady_progress(elapsed)`、`resolve_jitter_target(grid_manager, env_ctrl, target_pos, plant_data, steady_elapsed, rng)`、`get_neighbor_candidates(grid_manager, env_ctrl, target_pos, plant_data)` |
| `scripts/roguelike/season_map_director.gd` | `SeasonMapDirector` | ~160 | `resolve_season_for_act(act_index)`、`get_season_name(season_idx)`、`get_map_bag_weights(season_idx)`、`get_season_weather_profile(season_idx)`、`assign_layer_maps(map, season_idx, rng, opts)`、`has_carrier_for_terrain(rd, terrain)` |

### 3. 极简存档结构（零改动 `run_save_service.gd`）

`LastStandService` 为**纯无状态判定（0 新增存档字段）**；时间与营地候时奖励直接复用 [run_modifier_helper.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/run_modifier_helper.gd) 持久化 `RunData.run_modifiers: Dictionary`（旧存档缺失键时懒加载默认值，100% 向后兼容）：

```gdscript
# RunData.run_modifiers["time_state"]
{
	"total_hours": 8,          # 开局 Day 1 08:00
	"season_index": 0,         # 0=春 1=夏 2=秋 3=冬
	"mode": "weighted",        # "weighted"(主线差异耗时) | "fixed_1h"(无尽等比)
}

# RunData.run_modifiers["camp_next_sun_bonus"]  (int, 一次性, 入战消费后清零)
```

### 4. 现有模块最小接线清单（附实测当前行数）

| 现有文件 | 当前行数 | 最小接线改动 | 风险与红线提醒 |
| --- | --- | --- | --- |
| [tower_act_config.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/tower_act_config.gd) | 276 | 跨幕推进后调用 `RunTimeService.advance_to_next_morning()` | 仅加 ≤ 6 行委托 |
| [map_generator.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/map_generator.gd) | 249 | 蓝图生成调用 `SeasonMapDirector.assign_layer_maps()`；`get_upcoming_counter_tags()` 补 `"pool"` / `"roof"`；`apply_node_environment()` 优先读取实时 `RunTimeService.resolve_time_of_day()` | 新增 ≤ 20 行 |
| [map_encounter_builder.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/map_encounter_builder.gd) | 241 | 保留 `node.time_of_day` 作默认预测值，入战前按实时 `total_hours` 覆写并重算温差与夜行怪补丁 | 新增 ≤ 15 行 |
| [weather_catalog.gd](file:///e:/workspace/pvz_rouge/scripts/maps/weather_catalog.gd) | **295** | `build_node_weather_plan()` 增加可选参数 `season_index: int = -1`（向后兼容），委托 `SeasonMapDirector.get_season_weather_profile()` | **逼近 300 行上限！** 严禁塞权重表，仅加 2–3 行调用 |
| [scene_background_catalog.gd](file:///e:/workspace/pvz_rouge/scripts/maps/scene_background_catalog.gd) | 66 | `resolve_background()` 补 `"dawn"` 暖金 tint 分支 | 改动轻量 |
| [map_event_catalog.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/map_event_catalog.gd) | 204 | `get_rest_event()` 升级为四选一（修复防线 / 扎营候时 / 深度冥想 / 园丁特训）并按 `1♥` 与 `rest_heal_disabled` 动态生成 `effect_desc` | 主按钮禁括号副说明 |
| [map_event_service.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/map_event_service.gd) | 186 | 新增 `camp_wait`（`+6h` + 初阳加成 + 残血修车）结算分支，以及冥想/特训的 `1♥` 额外收益 | 保持纯逻辑可测 |
| [run_modifier_helper.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/run_modifier_helper.gd) | 194 | 可选补 2 个薄包装读写 `time_state` 与 `camp_next_sun_bonus` | 零 Autoload 依赖 |
| [run_save_service.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/run_save_service.gd) | **300** | **无需修改**（自动持久化 `run_modifiers`） | 已达上限，禁止改动 |
| [run_data.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/run_data.gd) | 220 | 开局初始化 `time_state` 默认值 | 仅 1 行调用 |
| [game_manager.gd](file:///e:/workspace/pvz_rouge/scripts/core/game_manager.gd) | 263 | 入战锁存 `LastStandService.is_active(RunData)`、消费 `camp_next_sun_bonus`、注入重伤赏金；战后调用 `RunTimeService.advance_node()` | 严禁堆业务逻辑 |
| [stat_pipeline.gd](file:///e:/workspace/pvz_rouge/scripts/roguelike/stat_pipeline.gd) | 255 | 在伤害/暴击/冷却汇总处接入 `LastStandService.get_combat_mods()` | 保持只读 `.tres` 契约 |
| [battle_placement_helper.gd](file:///e:/workspace/pvz_rouge/scripts/core/battle_placement_helper.gd) | 137 | 放置前通过 `LastStandService.resolve_jitter_target()` 解析最终 `anchor` 并触发落偏短弧线与 `手抖` 飘字 | 新增 ≤ 10 行 |
| [placement_preview.gd](file:///e:/workspace/pvz_rouge/scripts/ui/placement_preview.gd) | **298** | 仅追踪悬停格切换时重置的 `steady_elapsed` 计时，绘制全部委托 `PreviewDrawHelper` | **逼近 300 行上限！** 禁止塞绘制与判定逻辑 |
| [preview_draw_helper.gd](file:///e:/workspace/pvz_rouge/scripts/ui/preview_draw_helper.gd) | 186 | 绘制手抖态虚影微颤、可偏移邻格淡虚框与 `0.45s` 稳手进度环 | 承接全部预览表现 |
| [hud.gd](file:///e:/workspace/pvz_rouge/scripts/ui/hud.gd) | **292** | `1♥` 生命图标脉动红光与边缘微暗角委托独立 Helper 处理 | **逼近 300 行上限！** 禁止直塞布局代码 |
| [map_chrome_helper.gd](file:///e:/workspace/pvz_rouge/scripts/ui/map_chrome_helper.gd) | 235 | 顶栏新增紧凑时钟胶囊（`春 · D1 14:00`） | 详情放 `tooltip_text` |
| [map_node_inspector.gd](file:///e:/workspace/pvz_rouge/scripts/ui/map_node_inspector.gd) | 238 | 节点情报区新增一行抵达预测：`抵达 15:00 白昼 · +1h` | 遵循精简文案规范 |
| [event_bus.gd](file:///e:/workspace/pvz_rouge/scripts/core/event_bus.gd) | 76 | **0 新增信号**（维持 `11/15`），走现有刷新回调 | 严守 ≤ 15 信号红线 |

### 5. UI 文案精简规范（严守 `AGENTS.md` 第 4 节）
- 顶栏时钟胶囊仅显示核心数值：`春 · D1 14:00`（不堆多余解释文案）。
- 营地主按钮仅保留动作短名：`修复防线`、`扎营候时`、`深度冥想`、`园丁特训`，禁止括号副说明；`1♥` 专属联动效果仅在 `effect_desc` 与 `tooltip_text` 展示一次。
- 重伤视觉表达：`1♥` 时顶部生命图标轻脉动红光 + 屏幕边缘极轻暗红暗角；手抖提示仅在落偏瞬间弹出 `手抖` 两字短飘字。
- 未解锁入口（如无尽四季轮回）统一通过 `UiLockIconHelper` 挂载锁图标，禁用文字标注。

---

## 六、分阶段实施排期与自动化验收清单

### Phase P0：时间与重伤内核闭环
- [x] 新增 `scripts/roguelike/run_time_service.gd`（`RunTimeService`）与 `scripts/roguelike/last_stand_service.gd`（`LastStandService`）
- [x] 在 `RunData` 开局初始化 `time_state`（`total_hours = 8`）
- [x] 升级休整营地为四选一（修复防线 / 扎营候时 / 深度冥想 / 园丁特训），并落实 `1♥` 联动与 `relic_overfertilize` 兼容
- [x] `GameManager` / `StatPipeline` 接入实时昼夜结算、`camp_next_sun_bonus` 与重伤伤害/暴击/CD/赏金加成
- [x] `BattlePlacementHelper` / `PreviewDrawHelper` / `PlacementPreview`（极薄委托）接入急放手抖与 `0.45s` 稳手反馈
- [x] `SceneBackgroundCatalog` 支持 `dawn` 时段色调

### Phase P1：多地图抽取与 UI 呈现
- [x] 新增 `scripts/roguelike/season_map_director.gd`（`SeasonMapDirector`）并接入 `MapGenerator`
- [x] 实现四季加权地图袋、同层 ≥ 2 节点互斥抽图、连出权重衰减 `×0.35`、强机制地形保底兼容线
- [x] 扩展 `MapGenerator.get_upcoming_counter_tags()` 纳入 `"pool"` / `"roof"` 抬升商店载具权重
- [x] `MapChromeHelper` 顶栏新增紧凑时钟胶囊；`MapNodeInspector` 新增动态抵达预测行

### Phase P2：生态联动与无尽轮回
- [x] `WeatherCatalog.build_node_weather_plan()` 接入可选 `season_index` 与四季温度/天气权重偏移
- [x] `MapEventCatalog` 扩展 2–3 个时间/残血卖血主题奇遇事件
- [x] 无尽旅行模式启用 `fixed_1h` 与四季轮回调度

### 自动化验收与门禁标准
新增测试套件 `tools/tests/time_laststand_suite.gd` 并注册进 `tools/tests/test_runner.gd`，覆盖以下断言项：
- **TL-1**：`total_hours` 跨日（`23 → 25`）与 `dawn / day / dusk / night` 四时段边界映射准确；
- **TL-2**：`weighted`（常规 `1h` / 精英·Boss `2h` / 修复防线 `2h` / 扎营候时 `6h`）与 `fixed_1h` 两种耗时模式切换正确；
- **TL-3**：`run_lives == 1` 准确激活重伤（伤害 `+22%` / 暴击 `+10%` / CD `-15%` / 赏金 `+20%`），`>= 2` 时无任何加成或手抖；
- **TL-4**：急放手抖（`steady_elapsed < 0.45s`）仅从合法邻格偏移且优先同行 `±1` 列，四周无合法格时原格落子；`steady_elapsed >= 0.45s` 精确落子；
- **TL-5**：灰烬/急救植物、同格堆叠（`can_stack == true`）、载具植物（睡莲/花盆）豁免手抖，不吞卡/不吞阳；
- **TL-6**：休整营地四选一结算正确，验证 `1♥` 下冥想 `+30%`、特训 `+1 EXP`、扎营候时 `+6h` 保留重伤与修车；`relic_overfertilize` 下仅禁回血修车并给予 `+50☀` 初阳；
- **TL-7**：跨幕晋升 `total_hours` 向上对齐至次日 `08:00`，`heal_run_lives(1)` 拉回 `2♥` 自动退出重伤；旧存档缺失 `time_state` 时懒加载无报错；
- **TL-8**：`SeasonMapDirector` 同层 ≥ 2 战斗节点时互斥抽图、连出权重衰减生效、出现 `pool_canal_5row` / `roof_standard` 时保留兼容路线。

交付前必须通过项目无头全量验收脚本：
```powershell
powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
```
