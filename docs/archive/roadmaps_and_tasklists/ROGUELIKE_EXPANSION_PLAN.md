# PVZ Roguelike 肉鸽玩法与多主题/多地图扩展开发方案（极简上手版）

> **状态说明**：本文档为早期极简原型规划；当前「三幕 21 层爬塔 + 10 套大脑特质」正式演进基线已升级至 [ROGUELIKE_PLAYABILITY_ROADMAP_V2.md](./ROGUELIKE_PLAYABILITY_ROADMAP_V2.md)。
> **适用工程**：`pvz_rouge`（Godot 4.7）
> **编制日期**：2026-12-10
> **核心理念**：参考《土豆兄弟（Brotato）》——**15 秒看懂、局内爽快滚雪球、局外零数值肝度、配置化扩展多主题与多地图**

---

## 1. 设计目标与“做减法”原则

### 1.1 现状基线简评

当前项目已具备可运行的塔防骨架与 PvZ 主题界面（`EventBus` 9 信号、`DataRegistry` 自动扫描 5 植物 / 3 僵尸、`RunData` 状态管理、`VisualAssets` 帧动画与样式工厂、5×9 草坪与完整 UI）。但在迈向耐玩的肉鸽循环前，需解决两类问题：
1. **玩法缺口**：缺天降阳光与铲子返还、缺植物卡冷却实际触发、`sun_cost` 强化乘法会计算为负数、波间缺少真正可消费/构筑的商店循环。
2. **结构扩展性**：当前路线图、网格地形与出怪写死在脚本内，后续扩展新世界主题与新地形时容易牵一发而动全身。

### 1.2 四大核心设计目标

1. **15 秒上手，零学习负担**：战斗中只花**阳光**种植物，波间只花**脑币**买卡、合成升星、挑属性与饰品，规则直观到无需新手教程弹窗。
2. **局内构筑爽，局外零数值肝度**：参考《土豆兄弟》，局外**不做永久数值加点树**（防止刷属性破坏数值平衡），只做**初始流派（HeroPreset）/ 新植物 / 新世界主题**的纯内容解锁。
3. **主题（Theme）与地图（Map）正交解耦**：主题管「世界皮肤 + 阵营池 + 1 句世界法则」，地图管「网格地形 + 波次词条」，通过 `.tres` 资源与 `Tag` 自由组合。
4. **平衡隔离与工程合规**：通过威胁预算（`threat_cost`）、属性上限钳制、Tag 池隔离保护既有前院体验；严守单 `.gd` ≤ 300 行、`EventBus` ≤ 15 信号、`.tres` 只读契约。

### 1.3 养成做减法清单（明确砍掉什么、保留什么）

| 传统重度肉鸽做法（❌ 砍掉） | 本方案土豆兄弟式精简做法（✅ 保留） | 收益 |
|---|---|---|
| 局外永久天赋树 / 刷碎片升级数值 | **局外只解锁初始流派、新植物、新主题** | 每局开局公平、平衡极易控制、零数值膨胀 |
| 复杂多分支剧情事件树、独立休整/删卡界面 | **波次词条（1 句话规则）+ 单屏波间商店** | 不打断节奏，30 秒打完一波直接买买买 |
| 多触发条件复杂遗物引擎 + 主动道具快捷栏 | **直白“一增一减”饰品 + 同名植物 2 合 1 升星** | 玩家无需背诵触发条件，看一眼数字就知道强弱 |
| 多套路线图节点来回跳转与持久化管理 | **10 波短波推进制（可选保留章节/路线入口）** | 单局 8–12 分钟紧凑爽完，复玩率极高 |

---

## 2. 极简核心循环与土豆兄弟式养成体系

### 2.1 核心双屏循环（战斗 ⇄ 波间商店）

```mermaid
flowchart LR
    A["开局选择: 主题/地图 + 初始流派"] --> B["开始第 N 波战斗 (30~60秒)"]
    B --> C["实时操作: 天降/产阳 + 种卡 + 铲除返50%"]
    C --> D["击杀僵尸掉落脑币 (波末全屏自动吸取)"]
    D -->|"本波升级"| E["升级 4 选 1 (6维基础属性卡)"]
    D -->|"未升级"| F["波间商店 (单屏完成全部养成)"]
    E --> F
    F --> G["买植物卡(自动2合1升星) / 买饰品 / 刷新 / 锁定 / 回收"]
    G -->|"第1~9波"| H["预览下一波词条与地形提示"]
    H --> B
    G -->|"第10波 BOSS 通关"| I["胜利结算与解锁新流派/主题"]
    B -->|"防线失守"| J["战败结算 (SaveGame 仅记录解锁与最高波次)"]
```

> **现有 `level_select.tscn` 的平滑演进**：可作为**世界/章节地图选择界面**（或轻量 3 选 1 战斗路线入口），进入战斗后直接在“短波战斗 ⇄ 波间商店”闭环内高速推进，不再频繁切场景打断爽感。

### 2.2 极简 6 维全局属性（`StatPipeline`）

全局只保留 **6 个玩家一眼看懂的属性**，所有强化卡、饰品、流派预设与套装加成全部收敛到这 6 个维度：

| 属性标识 | 中文显示 | 战斗作用 | 安全钳制区间 | 备注 |
|---|---|---|---|---|
| `damage_pct` | 伤害 | 所有植物攻击与爆炸伤害百分比 | `[-50%, +500%]` | 乘法基准至少保留 `0.5×` |
| `attack_speed_pct` | 攻速 | 缩短植物攻击间隔 | `[-40%, +200%]` | 实际攻击冷却最低钳制为 `0.35s` |
| `crit_chance` | 暴击 | 子弹命中触发 2.0× 伤害的概率 | `[0%, 75%]` | 直观黄色大字跳伤反馈 |
| `plant_hp_pct` | 生命 | 所有植物最大生命值百分比 | `[-40%, +400%]` | 坚果流核心支撑 |
| `sun_efficiency` | 阳光 | 每关初始阳光 `+X` 及向日葵/天降产出倍率 | `[50%, 300%]` | 修复旧 `sun_cost` 负数 Bug（费用改为 `FLAT` 且下限 `25`） |
| `harvesting` | 收获 | 每波结束额外赠送的脑币数量 | `[0, +200]` | 土豆兄弟标志性滚雪球属性，前期拿后期富 |

### 2.3 植物卡“二合一升星”与标签套装羁绊

参考土豆兄弟“6 格武器槽 + 同品同阶合成升星”机制，彻底取代繁琐的单卡独立强化树：

1. **固定 6 格卡槽**：玩家上方 `SeedBank` 最多携带 **6 张植物卡**（每格可重复带同名卡，或带不同植物）。
2. **品质与自动二合一升星**：
   - `1★ 白 (1.0× 属性)` → `2★ 蓝 (1.35×)` → `3★ 紫 (1.80×)` → `4★ 金 (2.40× + 满星特效，如豌豆概率连发)`。
   - **操作零摩擦**：只要手上有 2 张同品种且同星级的植物卡（例如两张 1★ 豌豆），在商店购买第 2 张时**自动合并为 2★ 蓝卡**（即使卡槽已满 6 格也能直接合成！）；不需要的卡支持一键**回收换回 50% 脑币**。
3. **极简标签套装（Tag Synergy）**：
   - 每种植物带 1–2 个直白标签：`射手`、`产阳`、`防御`、`寒冰`、`爆破`。
   - 凑齐 `2 / 4 / 6` 张同标签卡自动激活被动数值加成（例：`射手 ×2/4/6 → 攻速 +10% / +22% / +40%`、`产阳 ×2/4 → 初始阳光 +25 / +60`）。

### 2.4 “一增一减”饰品与初始流派预设

- **饰品（`ItemData`）**：只改 6 维属性（少数带 1 条短词条），采用“强正面 + 轻负面”的趣味取舍，单行可读：
  - *高压水壶*：`攻速 +18%`，`植物生命 -10%`
  - *金坷垃*：`收获 +12`，`伤害 -6%`
  - *极寒核心*：`寒冰系伤害 +30%`，`初始阳光 -25`
- **初始流派预设（`HeroPresetData`）**：纯 `.tres` 配置，开局决定初始植物卡 + 初始 1 增 1 减特质，零代码衍生截然不同的流派体验：

| 流派预设 | 初始自带卡 | 天赋优势（增） | 天赋限制（减） | 玩法体验 |
|---|---|---|---|---|
| **经典园丁** | 1★豌豆 + 1★向日葵 | 全属性均衡，升级经验需求 `-10%` | 无 | 零门槛上手基准流派 |
| **阳光大亨** | 1★向日葵 ×2 | `阳光效率 +30%`、`收获 +10` | `植物伤害 -15%` | 疯狂产阳铺满高费植物 |
| **极速冰炮** | 1★寒冰射手 | `攻速 +25%`，`射手`卡商店出现率翻倍 | `植物生命 -25%` | 高攻速风筝控场流 |
| **钢铁堡垒** | 1★坚果墙 ×2 | `植物生命 +45%`，坚果受击反弹伤害 | `初始阳光 -25` | 前排反伤抗线流 |

---

## 3. 总体系统架构与目录规划

### 3.1 四层轻量化架构

```mermaid
flowchart TD
    subgraph P["4. 表现与界面层 (Presentation)"]
        UI["4 个核心界面: 开局选择 / 战斗 HUD / 波间商店 / 结算"]
        VA["VisualAssets (按 theme_id 解析皮肤与回退)"]
    end

    subgraph B["3. 战斗运行时层 (Battle Runtime)"]
        GM["GameManager (短波状态机与铲子/掉落控制)"]
        GRID["GridManager + Cell (委托 TerrainRule 裁决)"]
        ENT["PlantBase / ZombieBase / ProjectileBase + EntityTrait"]
    end

    subgraph R["2. 极简规则层 (Rules)"]
        SP["StatPipeline (6 维属性汇总与边界钳制)"]
        SS["ShopService (4 格货架刷新 / 锁定 / 2合1升星 / 回收)"]
        WD["WaveDirector (10 波威胁预算刷怪 + WaveMod 词条)"]
        TM["ThemeManager (当前主题皮肤与世界法则)"]
    end

    subgraph D["1. 数据配置层 (Data - 只读 .tres)"]
        DR["DataRegistry (Autoload)"]
        RES["PlantData / ZombieData / HeroPresetData / ItemData / ThemeData / BattleMapData / WaveModData"]
    end

    P --> B
    B --> R
    R --> D
    P --> D
```

### 3.2 目录结构规划

```text
pvz_rouge/
├── assets/
│   ├── backgrounds/ / cards/ / ui/ / plants/ / zombies/   # 默认基础素材（兜底）
│   └── themes/                                            # 主题覆写资源包（按需添加）
│       ├── mist_night/
│       └── frostbite_cave/
├── resources/
│   ├── plants/          # 基础与主题变体 PlantData (.tres)
│   ├── zombies/         # 基础与主题变体 ZombieData (.tres)
│   ├── heroes/          # HeroPresetData 初始流派 (.tres)
│   ├── items/           # ItemData 一增一减饰品 (.tres)
│   ├── themes/          # ThemeData 世界主题 (.tres)
│   ├── maps/            # BattleMapData 战斗地图 (.tres)
│   └── wave_mods/       # WaveModData 波次奇遇词条 (.tres)
├── scripts/
│   ├── core/            # event_bus.gd, data_registry.gd, game_manager.gd, wave_director.gd
│   ├── roguelike/       # run_data.gd, stat_pipeline.gd, shop_service.gd, save_service.gd
│   ├── themes/          # theme_manager.gd, entity_trait.gd, traits/*.gd
│   ├── maps/            # terrain_rule.gd, terrain_rules/*.gd
│   ├── resources_data/  # 各类 Resource 数据定义脚本
│   └── ui/              # hero_select_ui.gd, shop_ui.gd, hud.gd, visual_assets.gd
└── tools/
    ├── check.sh
    └── validate_data.gd # 数据完整性校验
```

---

## 4. 主题系统模块化设计（Multi-Theme Framework）

### 4.1 设计思路

每个主题只负责 **3 件事**，保证玩家切换主题后 1 句话就能理解差异，开发者新增主题无需改战斗主循环：
1. **视觉与氛围**：草坪背景、环境色调、僵尸外观换皮；
2. **阵营池与机制变体**：指定本主题出战的僵尸池、可刷新的主题植物变体；
3. **1 条简明世界法则（`ThemeRule`）**：例如「黑夜不掉天空阳光」「冰河第 5 波起出现滑冰僵尸」。

### 4.2 `ThemeData` 资源结构（`scripts/resources_data/theme_data.gd`）

```gdscript
extends Resource
class_name ThemeData

@export var theme_id: String = "day_frontyard"
@export var display_name: String = "阳光前院"
@export_multiline var rule_summary: String = "标准草坪，天空定时掉落阳光。"

## 视觉皮肤包（留空字段自动回退默认素材）
@export var background_path: String = "res://assets/backgrounds/lawn_day.jpg"
@export var ambient_tint: Color = Color.WHITE

## 关联地图与阵营池
@export var battle_map_ids: Array[String] = ["frontyard_standard"]
@export var plant_pool_tags: Array[String] = ["common", "frontyard"]
@export var zombie_pool_tags: Array[String] = ["common", "frontyard"]
@export var boss_zombie_id: String = "flag"

## 外观换皮（零平衡影响）与玩法变体替换
@export var cosmetic_skin_map: Dictionary = {}   # {"basic": "mummy_basic"}
@export var gameplay_variant_map: Dictionary = {} # {"cone": "frost_cone"}

## 主题环境法则（如天降阳光开关、定期风雪）与波次词条池
@export var theme_rules: Array[Resource] = []
@export var wave_mod_tags: Array[String] = ["common"]
@export var difficulty_scale: float = 1.0
```

### 4.3 植物与僵尸阵营变体机制

- **外观变体（Cosmetic Variant）**：同数值仅换图，`VisualAssets` 先查找 `res://assets/themes/{theme_id}/zombies/{skin_id}/...`，找不到自动回退默认 `res://assets/zombies/{id}/...`。
- **机制变体（Gameplay Variant）**：新建 `.tres` 声明 `faction_tags`、`threat_cost` 与轻量化 `traits: Array[EntityTrait]`。`PlantBase` 与 `ZombieBase` 只在生成/命中/受击/死亡时调用 `trait` 回调，无需维护大量子类 `.gd` 脚本。

### 4.4 多世界主题规划示例

| 主题 ID | 名称 | 1 句话世界法则 | 代表阵营变体 | 典型关联地图 |
|---|---|---|---|---|
| `day_frontyard` | 阳光前院 | 阳光充足，最适合测试各类流派 | 基础 5 植物 × 3 僵尸 | `frontyard_standard`（5×9 纯草地） |
| `mist_night` | 迷雾夜园 | 不掉落天空阳光，但波次脑币 `+25%` | 零费小喷菇、墓碑召唤僵尸 | `night_graveyard`（含随机墓碑格） |
| `frostbite_cave` | 冰河冻土 | 僵尸在冰面移速加快，火系植物免疫冰冻 | 火焰豌豆、冰块护甲僵尸 | `ice_lane`（部分行含冰面滑道） |
| `pool_backyard` | 泳池后院 | 中间 2 行为水路，需搭配水生或跨行植物 | 荷叶、潜水僵尸 | `pool_6x9`（6×9 水陆混合地形） |

---

## 5. 地图、地形与波次词条模块化设计（Multi-Map Framework）

为了适配土豆兄弟式爽快节奏，地图层砍掉繁琐的多层走格子事件树，收敛为 **「BattleMapData（棋盘与地形）+ TerrainRule（插件化地形规则）+ WaveModData（波次奇遇词条）」** 三件套。

### 5.1 战斗地图配置（`BattleMapData`）

```gdscript
extends Resource
class_name BattleMapData

@export var map_id: String = "frontyard_standard"
@export var map_name: String = "前院草坪"

## 网格布局（兼容现有 5x9，也支持 6x9 泳池）
@export var rows: int = 5
@export var cols: int = 9
@export var cell_size: Vector2 = Vector2(100, 114)
@export var grid_origin: Vector2 = Vector2(160, 104)

## 地形二维编码（一维铺平，长度 = rows * cols），对应 TerrainRule.TerrainType
@export var terrain_grid: PackedInt32Array = PackedInt32Array()
## 行级通行标签约束（例：{2: ["aquatic"], 3: ["aquatic"]}）
@export var row_spawn_tags: Dictionary = {}

## 节奏与补偿参数
@export var sky_sun_interval: float = 12.0   # 0 表示禁用天降阳光
@export var brain_bonus_mult: float = 1.0    # 高难地形给予的脑币补偿倍率
```

### 5.2 插件化地形规则接口（`TerrainRule`）

`GridManager` 与 `Cell` 统一将判定与视觉叠加委托给当前格子的 `TerrainRule` 资源，彻底消除 `if/match` 硬编码：

```gdscript
extends Resource
class_name TerrainRule

enum TerrainType { GRASS, WATER, ICE, GRAVE, POWER_TILE }

@export var terrain_type: TerrainType = TerrainType.GRASS
@export var display_name: String = "草地"
@export var overlay_texture: Texture2D

func can_place_plant(_plant_data: PlantData, _cell: Cell) -> bool:
	return true

func get_plant_bonus(_plant_data: PlantData) -> Dictionary:
	return {} # 例：{"attack_speed_pct": 0.25}

func on_zombie_enter(_zombie: ZombieBase, _cell: Cell) -> void:
	pass

func on_wave_start(_grid: GridManager, _cell: Cell, _wave_index: int) -> void:
	pass
```

| 地形类型 | 种植准入 | 植物效果 | 僵尸 / 波次效果 |
|---|---|---|---|
| `GRASS`（草地） | 全植物可放 | 无 | 无 |
| `WATER`（水面） | 仅允许带 `"aquatic"` 标签植物或荷叶 | 无 | 仅允许水生僵尸走该行 |
| `ICE`（冰面） | 仅允许抗寒或火焰植物 | 攻速 `-10%` | 僵尸经过该格移速 `+35%` |
| `GRAVE`（墓碑） | 不可种植（除非被清障植物移除） | — | 第 3 波起波初额外冒出 1 只低费僵尸 |
| `POWER_TILE`（能量砖） | 全植物可放 | 伤害 `+25%` 或产阳 `+50%` | 无 |

### 5.3 极简“随机事件”替代方案：波次奇遇词条（`WaveModData`）

不在波间插入大段文字选择弹窗打断节奏，而是用**每波可见的 1 句话奇遇词条**（第 3、6、8 波高概率触发，其余波次可平静或轻词条）同时提供随机性与风控感：

- **双倍狂潮**：本波僵尸数量 `+30%`，脑币掉落 `+50%`。
- **能量涌动**：本波随机在草坪出现 2 块 `POWER_TILE` 能量瓷砖。
- **黄金僵尸**：本波额外刷出 2 只带闪烁金光的“寻宝僵尸”，击杀必掉大量脑币。
- **墓碑突袭**：本波右侧第 7–8 列临时冒出 2 座墓碑，清波后商店免费赠送 1 次刷新。

---

## 6. 平衡隔离机制与扩展接口规范

### 6.1 四道平衡防线（确保新内容不影响老内容）

1. **Tag 作用域隔离**：`ThemeManager` 默认只抽取 `tags` 包含 `"common"` 或当前 `theme_id` 的植物卡、僵尸与词条；新增冰河/泳池卡不会污染经典前院抽卡池。
2. **统一威胁预算刷怪（`threat_cost`）**：每种僵尸在 `.tres` 中标定 `threat_cost`（普通=10、旗帜=12、路障=22、铁桶=35）。`WaveDirector` 每波按固定预算 `wave_budget * theme.difficulty_scale` 采购僵尸，新僵尸变体只要标好 `threat_cost`，全波强度自动平衡。
3. **固定星级倍率 + 6 维上限钳制**：1★~4★ 倍率固定为 `1.0 / 1.35 / 1.80 / 2.40`，冷却最低 `0.35s`、费用最低 `25`、暴击上限 `75%`，从根本上杜绝无限连发或负费用崩溃。
4. **地形风险补偿**：存在负面地形（如 `GRAVE` / `ICE`）的地图配置 `brain_bonus_mult >= 1.15`，确保挑战更高的图同时能更快攒钱合成高星植物。

### 6.2 核心扩展接口签名

#### 1. `DataRegistry`（`scripts/core/data_registry.gd`）
```gdscript
func get_hero(hero_id: String) -> HeroPresetData
func get_item(item_id: String) -> ItemData
func get_theme(theme_id: String) -> ThemeData
func get_battle_map(map_id: String) -> BattleMapData
func get_wave_mod(mod_id: String) -> WaveModData

## 按当前主题 Tag 过滤候选池（实现作用域隔离）
func query_plants_by_tags(tags: Array[String]) -> Array[PlantData]
func query_zombies_by_tags(tags: Array[String], max_threat: int = 999) -> Array[ZombieData]
```

#### 2. `VisualAssets`（`scripts/ui/visual_assets.gd`）
```gdscript
static var active_theme_id: String = "day_frontyard"

static func set_active_theme(theme_id: String) -> void
static func resolve_theme_texture(rel_path: String) -> Texture2D
static func get_themed_zombie_frames(zombie_id: String, skin_id: String = "") -> SpriteFrames
```

#### 3. `EventBus` 信号控制（当前 9 个，严守上限 ≤ 15）
仅在确需跨 UI 与系统广播时新增极少数信号（例：`brain_changed(current: int, delta: int)`、`wave_mod_applied(mod_data)`、`terrain_changed(cell_pos: Vector2i, terrain_type: int)`），总信号数保持 `≤ 12`；卡槽合成、冷却计时、饰品计算均走直接调用与 `StatPipeline`。

### 6.3 极简接入 Checklist

- **3 步新增 1 个初始流派**：在 `resources/heroes/` 新建 `HeroPresetData` `.tres` → 填好初始植物卡与 6 维加减属性 → 重启自动出现在开局流派列表（零代码）。
- **4 步新增 1 个世界主题**：在 `resources/themes/` 新建 `ThemeData.tres` → 放入主题背景/皮肤至 `assets/themes/{theme_id}/` → 为变体植物/僵尸 `.tres` 打上对应 `theme_id` 标签与 `EntityTrait` → 运行 `tools/check.sh` 校验通过即可。
- **4 步新增 1 种地形机制**：在 `TerrainRule.TerrainType` 添加枚举 → 新建策略脚本（≤ 60 行）→ 创建对应 `.tres` 绑定贴图 → 在目标 `BattleMapData.tres` 的 `terrain_grid` 填入该地形编号。

---

## 7. 分阶段开发优先级与实施路线图

| 阶段 | 优先级 | 核心交付内容 | 预计工期 | 验收标准（DoD） |
|---|---|---|---|---|
| **P0：手感补全与 6 维数值地基** | **最高** | 1. 落地 6 维 `StatPipeline`（修复 `sun_cost` 负数与 `"all"` 词条）<br>2. 补齐天降阳光、右键/铲子 50% 返还阳光、卡片冷却触发<br>3. 僵尸死亡掉落脑币 + 波末全屏自动吸取；统一 `WaveDirector`（10 波制）与 `tools/validate_data.gd` | 4–5 天 | 1. 减费后植物最低为 25 阳光<br>2. 右键可铲除并返还 50% 阳光<br>3. `check.sh` 零报错通过 |
| **P1：土豆兄弟式核心循环上线** | **高** | 1. 植物卡 6 格槽位 + 同名同星自动 2 合 1 升星（1★–4★）与标签套装羁绊<br>2. 单屏「波间商店」：升级 4 选 1、4 格货架刷新/锁定/回收、首批 12–15 个一增一减饰品<br>3. 落地 4 个 `HeroPresetData` 初始流派选择入口 | 1 周 | 1. 30 秒打完第 1 波 → 自动吸脑币 → 商店买卡自动合 2★ 蓝卡 → 一键进第 2 波<br>2. 4 个流派开局手感差异明显，15 秒直接上手 |
| **P2：多地图、地形与波次词条** | **高** | 1. 落地 `BattleMapData`、`TerrainRule` 接口与 `GridManager` 地形层<br>2. 落地 `WaveModData` 波次奇遇词条横幅提示<br>3. 交付 `GRASS / GRAVE / POWER_TILE` 3 种地形、2 张战斗地图与 6 条波次词条 | 1 周 | 1. 切换 `BattleMapData` 立即生效不同地形规则与脑币补偿<br>2. 新增地形不改动 `GameManager` 核心代码 |
| **P3：多主题扩展与极简存档** | **中** | 1. 落地 `ThemeData`、`ThemeManager`、`VisualAssets` 换肤链与 `EntityTrait` 机制变体<br>2. 按 `threat_cost` 威胁预算刷怪；迁移前院/夜园为标准主题并交付第 3 个主题（如冰河冻土）<br>3. 落地极简 `SaveGame.tres`（仅存解锁流派/主题/最高波次，无复杂养成树） | 1.5 周 | 1. 开局可选不同主题与流派自由组合<br>2. 加入新主题变体后前院平衡零回归<br>3. 全项目 `.gd` ≤ 300 行、`EventBus` ≤ 15 信号 |
