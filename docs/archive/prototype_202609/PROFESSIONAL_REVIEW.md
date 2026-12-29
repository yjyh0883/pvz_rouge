# PVZ Roguelike 技术评审与进阶指南

> **评审视角**：10 年游戏研发经验（客户端架构 / 玩法系统 / 性能优化）
> **评审日期**：2026-09-02
> **引擎版本**：Godot 4.7 stable（当前 `config/features=PackedStringArray("4.7", "Forward Plus")`）
> **评审范围**：`scripts/` 37 个 GDScript、`scenes/` 21 个场景、`resources/` 9 个数据文件、`素材/` 878 张图 + 34 个音频
> **文档定位**：不谈空泛理论，只给「问题在哪 → 为什么 → 怎么改 → 改成什么样」的可执行结论

---

## 0. 评审摘要

### 0.1 总体判断

从架构设计的**意图**看，这个项目是合格的：Autoload 事件总线 + 数据注册中心 + Resource 数据驱动 + 基类继承体系，这套骨架是 Godot 社区里经过验证的主流做法，看得出是有意识设计的产物，而非随意堆砌。

但从**可运行性**看，项目目前处于「架构先行、逻辑未闭环」的阶段。核心战斗链路存在 **3 个 P0 级缺陷**，它们共同导致一个结果：**僵尸不会啃食植物，植物死亡后格子永久占用，波次推进逻辑不可靠**。也就是说，当前的战斗循环在语义上是断的——画面能跑、对象能动，但玩法规则没有真正生效。

这在小团队原型阶段是常见且正常的（先搭骨架再填血肉），但必须在进入内容生产前修完，否则后面每加一个植物/僵尸，都是在错误的地基上叠楼层。

**一句话结论**：架构方向正确，实现细节有硬伤；先花 2~3 天修 P0，再谈内容与素材，投入产出比最高。

### 0.2 问题优先级矩阵

| 级别 | 问题 | 影响 | 预估工时 |
|---|---|---|---|
| **P0-1** | 植物/僵尸 `_get_grid_manager()` 向上遍历父节点永远返回 `null`（它们是 `Game` 的子节点，`GridManager` 是兄弟节点） | 僵尸不吃植物、植物死后格子不释放 —— **核心玩法失效** | 2h |
| **P0-2** | `EventBus.plant_placed` 被当成「请求」和「结果」双重语义使用，形成自触发回环 | 状态机不可靠，后续扩展必踩坑 | 1h |
| **P0-3** | `LevelManager.current_wave_index()` 用「已生成僵尸总数」当波次索引；`ZombieSpawner` 每波结束就置 `all_waves_spawned = true` | 关卡提前/延后结束，波次数量与配置不符 | 3h |
| **P1-1** | `ZombieData`（共享 Resource）被运行时写入 `is_armored = false` | 同类僵尸护甲状态互相污染；编辑器内运行会写脏 `.tres` 磁盘文件 | 1h |
| **P1-2** | 向日葵 `EventBus.sun_collected.emit()` + 生成 `Sun` 掉落物，点击 `Sun` 又 emit 一次 | 一份阳光结算两次，经济系统失衡 | 0.5h |
| **P1-3** | `sun_cost` 强化走乘法（`100 × -10 = -1000`） | 数值系统崩溃，负费用 | 1h |
| **P1-4** | `UpgradeSystem`、`DifficultyScaler` 为死代码；`RunData.unlocked_plants` 与 `DataRegistry._available_plants` 两套解锁状态 | 认知负担 + 状态不同步风险 | 1h |
| **P1-5** | 关卡切换用 `get_tree().root.add_child()` 叠加新界面，旧 `Game` 场景未卸载未暂停 | 内存泄漏、多重 GameManager、僵尸在后台继续跑 | 2h |
| **P2-1** | 每个植物每帧 `get_tree().get_nodes_in_group("zombies")` 全树遍历 | O(植物数 × 节点数 × 60)，规模上来直接掉帧 | 3h |
| **P2-2** | 零 `collision_layer/mask` 配置，45 个 Cell + 全部僵尸/子弹/阳光默认 layer1/mask1 全量两两检测 | 物理开销随实体数平方增长 | 1h |
| **P2-3** | 渲染后端用 `Forward Plus`（3D PBR 管线）跑纯 2D | 显存与启动时间白白浪费 | 0.5h |
| **P2-4** | `素材/` 878 张图 + 83MB zip 全部在 Git 工作区且未被忽略 | 仓库体积爆炸；**且为商业游戏拆包资源，版权红线** | 1h |

### 0.3 建议修复顺序

```
第 1 批（可玩性）：P0-1 → P0-2 → P1-2 → P1-3     ← 让战斗真正成立
第 2 批（流程链）：P0-3 → P1-5                     ← 让关卡循环闭环
第 3 批（正确性）：P1-1 → P1-4                     ← 消除隐患与冗余
第 4 批（性能）  ：P2-1 → P2-2 → P2-3              ← 规模化前的地基
第 5 批（工程）  ：P2-4 + 素材替换 + 音频接入       ← 内容与发布合规
```

> **不要反过来做。** 在 P0 未修的情况下接美术素材，等于给一个不会吃饭的僵尸画一套啃食动画。

---

## 1. 游戏架构设计

### 1.1 当前架构盘点

| 模块 | 设计意图 | 评分 | 主要问题 |
|---|---|---|---|
| `EventBus`（Autoload） | 全局发布订阅解耦 | ★★★★☆ | 信号语义不分层（请求 / 结果 / 通知混在一起） |
| `DataRegistry`（Autoload） | 扫描目录自动加载 `.tres` | ★★★★★ | 思路正确，是本项目最大的亮点；缺只读保护与校验 |
| `RunData`（Autoload） | 跨关卡持久状态 | ★★★☆☆ | 与 `DataRegistry` 的解锁表重复；difficulty 与 level_index 双轨 |
| `GameManager` | 战斗主控制器 | ★★☆☆☆ | 状态机形同虚设（只有 `PLAYING` 在起作用），职责过宽 |
| `LevelManager` | 波次/环境配置 | ★★☆☆☆ | 波次索引计算错误；环境效果只生成不消费 |
| `ZombieSpawner` | 按波生成 | ★★☆☆☆ | 波次完成判定错误；依赖 `_process` 轮询 |
| `GridManager` / `Cell` | 5×9 网格 | ★★★☆☆ | 坐标转换正确；但 45 个 Area2D 是性能与设计双重负担 |
| `PlantBase` / `ZombieBase` | 继承体系 | ★★★☆☆ | 继承层次合理；但通过遍历父节点找依赖（反模式） |
| `resources_data/*` | 数据驱动 | ★★★★☆ | 字段设计专业；`get_effective_stat` 语义不统一 |
| `roguelike/*` | 肉鸽层 | ★★☆☆☆ | 地图生成/奖励生成已成型；两个系统是死代码，环境效果未落地 |

**核心矛盾**：架构的「上层设计」是数据驱动 + 事件解耦，但「下层实现」仍在用最朴素的方式（遍历父节点、全树扫描、`_process` 轮询）把对象连起来。这个断层是所有 P0 问题的共同根源。

### 1.2 【P0-1】节点树断裂：依赖查找失效

#### 问题

```gdscript
# scripts/plants/plant_base.gd
func _get_grid_manager() -> GridManager:
    var parent := get_parent()
    while parent:
        if parent is GridManager:
            return parent
        parent = parent.get_parent()
    return null
```

而实际的场景树是：

```
Game (Node2D, game_manager.gd)
├── Background (ColorRect)
├── GridManager (Node2D)          ← 兄弟节点
│   ├── Cell_0_0 (Area2D)
│   └── ... 共 45 个
├── ZombieSpawner (Node)
├── LevelManager (Node)
├── HUD (CanvasLayer)
├── Peashooter (Node2D)           ← GameManager._on_plant_placed_request 里 add_child(self)
├── Sunflower (Node2D)
└── Basic (Node2D)                ← ZombieSpawner._spawn_zombie 里 get_parent().add_child(zombie)
```

植物和僵尸都被挂到了 `Game` 下，而 `GridManager` 是 `Game` 的**子节点**而非父节点。向上遍历的路径是 `Peashooter → Game → root → /`，**永远遇不到 `GridManager`**，函数恒返回 `null`。

#### 连锁后果

```gdscript
# zombie_base.gd — 僵尸永远不会啃食植物
func _check_plant_collision() -> void:
    var grid := _get_grid_manager()
    if grid == null:
        return          # ← 每次都在这里退出
```

```gdscript
# plant_base.gd — 植物死亡后格子状态不复位
func die() -> void:
    var grid := _get_grid_manager()
    if grid:            # ← 永远为 false，remove_plant() 不执行
        grid.remove_plant(grid_pos.y, grid_pos.x)
    queue_free()
```

结果是：`Cell.is_occupied` 保持 `true`，该格**永久无法再放植物**；僵尸一路走到 `x <= 40` 直接推家。玩家看到的画面是「植物种下去、僵尸走过去、互相无视」。

#### 修复方案

**不要用遍历找依赖，改用依赖注入。** 这是架构层面的修正，不是打补丁。

```gdscript
# scripts/grid/grid_manager.gd
signal plant_registered(plant, row, col)
signal plant_unregistered(plant, row, col)

# 由外部（GameManager）在实例化后注入，而非各实体自行查找
func register_plant(plant: PlantBase, row: int, col: int) -> bool:
    var cell := get_cell(row, col)
    if cell == null or not cell.can_place_plant():
        return false
    cell.current_plant = plant
    cell.is_occupied = true
    plant.grid_pos = Vector2i(col, row)
    plant.field = self                       # ← 注入引用
    plant.position = grid_to_world(row, col)
    _plants_by_row[row].append(plant)        # ← 同时维护行索引（见 2.1）
    plant_registered.emit(plant, row, col)
    return true

func unregister_plant(plant: PlantBase) -> void:
    var cell := get_cell(plant.grid_pos.y, plant.grid_pos.x)
    if cell and cell.current_plant == plant:
        cell.current_plant = null
        cell.is_occupied = false
    _plants_by_row[plant.grid_pos.y].erase(plant)
    plant_unregistered.emit(plant, plant.grid_pos.y, plant.grid_pos.x)
```

```gdscript
# scripts/plants/plant_base.gd
var field: GridManager = null      # 由 GridManager.register_plant() 注入

func die() -> void:
    if not is_active:
        return
    is_active = false
    if field:
        field.unregister_plant(self)
    EventBus.plant_died.emit(self)
    queue_free()
```

**同时修正挂载层级**——按类型分容器，既是架构也是性能（见 3.4）：

```
Game (Node2D)
├── BackgroundLayer (CanvasLayer, layer=-10)
├── GridManager (Node2D, y_sort_enabled=true)
│   └── Plants (Node2D)              ← 植物统一挂这里
├── Zombies (Node2D, y_sort_enabled=true)
├── Projectiles (Node2D)
├── Pickups (Node2D)
├── FX (Node2D)
├── Systems
│   ├── WaveDirector (Node)
│   ├── EconomySystem (Node)
│   └── SpawnSystem (Node)
└── HUD (CanvasLayer, layer=10)
```

> **经验法则**：任何 `get_parent()` / `find_child()` / `get_tree().get_nodes_in_group()` 形式的跨层查找，都应替换为「创建者注入」或「Autoload 中介」。前者在场景树重构时静默失效——这正是本项目踩的坑。

### 1.3 【P0-2】信号语义混淆与自触发回环

#### 问题

`EventBus.plant_placed` 同时承担了两种语义：

```gdscript
# cell.gd — 语义 A：「玩家请求在此格放置植物」
func _on_input_event(...):
    EventBus.plant_placed.emit(null, grid_pos)     # 第一个参数是 null！

# grid_manager.gd — 语义 B：「植物已成功放置完成」
func place_plant(plant, row, col) -> bool:
    cell.place_plant(plant)
    EventBus.plant_placed.emit(plant, Vector2i(col, row))
```

而 `GameManager` 连接的是同一个信号：

```gdscript
EventBus.plant_placed.connect(_on_plant_placed_request)   # 消费「请求」
```

调用链变成：`Cell 点击 → emit(请求) → GameManager 处理 → place_plant() → emit(结果) → GameManager 再次进入`。

第二次进入时，因为 `hud.clear_selection()` 已经执行，`selected_id == ""` 会提前 `return`，**侥幸**没有死循环。但这纯属运气——一旦后续在 `place_plant` 之后才 `clear_selection`，或加入「放置音效/特效」监听，立刻变成无限递归。

#### 修复方案

**信号按语义分层命名，请求与结果严格分离：**

```gdscript
# event_bus.gd
# —— 意图层（Intent）：由输入/UI 发出，等待系统裁决
signal plant_place_requested(plant_id: String, cell_pos: Vector2i)
signal plant_remove_requested(cell_pos: Vector2i)

# —— 事实层（Fact）：由系统发出，表示状态已变更，仅用于通知
signal plant_placed(plant: Node, cell_pos: Vector2i)
signal plant_removed(plant: Node, cell_pos: Vector2i)
signal plant_place_rejected(plant_id: String, reason: StringName)   # 失败反馈（阳光不足/格子占用）
```

```gdscript
# cell.gd — 只发意图，携带 plant_id 由 HUD 提供
func _on_input_event(_vp, event: InputEvent, _idx) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        EventBus.plant_place_requested.emit(HUD.selected_plant_id, grid_pos)
```

```gdscript
# game_manager.gd — 唯一的裁决者
func _on_plant_place_requested(plant_id: String, cell_pos: Vector2i) -> void:
    if game_state != GameState.PLAYING:
        return
    if plant_id.is_empty():
        return
    var pd := DataRegistry.get_plant(plant_id)
    if pd == null or not _economy.can_afford(pd.sun_cost):
        EventBus.plant_place_rejected.emit(plant_id, &"not_enough_sun")
        return
    if not _field.can_place_at(cell_pos.y, cell_pos.x):
        EventBus.plant_place_rejected.emit(plant_id, &"cell_occupied")
        return

    _economy.spend(pd.sun_cost)
    var plant := _spawn_plant(plant_id, pd)          # 从对象池取
    _field.register_plant(plant, cell_pos.y, cell_pos.x)
    EventBus.plant_placed.emit(plant, cell_pos)      # 只发事实
```

> **设计原则**：信号名里带 `requested` 的，只能有一个消费者（裁决者）；不带 `requested` 的，是广播通知，消费者不得反向触发它。这条规则写进团队规范，能消灭 90% 的信号回环 bug。

### 1.4 【P0-3】波次推进逻辑错误

#### 问题 A：波次索引用了错误的量

```gdscript
# level_manager.gd
func has_more_waves() -> bool:
    return current_wave_index() < level_config["waves"].size()

func current_wave_index() -> int:
    return min(total_zombies_spawned, waves.size())    # ← 僵尸总数 ≠ 波次号
```

`total_zombies_spawned` 是累计僵尸个数（第 1 波就可能是 4），拿它当波次索引，第 2 波时就已经 ≥ 波次数，`has_more_waves()` 永远返回 `false` → **关卡在第 1 波后就结束**。

#### 问题 B：波次完成标志设置过早

```gdscript
# zombie_spawner.gd
if zombies_spawned >= zombies_to_spawn:
    level_manager.all_waves_spawned = true      # ← 每波结束都置 true，而非最后一波
    is_spawning = false
```

`all_waves_spawned` 的语义应该是「**所有**波次的僵尸都已投放完毕」，但代码在**每**一波投放完就置位。它同时被 `LevelManager._on_zombie_died` 和 `Spawner._on_zombie_died` 两处作为「可以判定清关了」的条件，导致清关判定在第一波清空时就可能触发。

#### 修复方案：引入专职波次调度器

把波次逻辑从 `GameManager` / `LevelManager` / `ZombieSpawner` 三处碎片收敛到一个状态机：

```gdscript
# scripts/core/wave_director.gd
class_name WaveDirector
extends Node

enum Phase { IDLE, PREPARING, SPAWNING, CLEARING, LEVEL_CLEARED, FAILED }

const PHASE_NAME := {
    Phase.IDLE: "待机", Phase.PREPARING: "备战", Phase.SPAWNING: "进攻中",
    Phase.CLEARING: "清剿残敌", Phase.LEVEL_CLEARED: "关卡完成", Phase.FAILED: "失守",
}

var phase: Phase = Phase.IDLE
var wave_index: int = 0            # 0-based，已开始的波次数
var waves: Array[WaveConfig] = []
var _spawn_cursor: int = 0
var _spawn_timer: float = 0.0
var _phase_timer: float = 0.0
var _alive_zombies: int = 0

func start(wave_configs: Array[WaveConfig]) -> void:
    waves = wave_configs
    wave_index = 0
    _alive_zombies = 0
    _enter_preparing()

func _enter_preparing() -> void:
    phase = Phase.PREPARING
    _phase_timer = waves[wave_index].delay_before_wave
    EventBus.wave_preparing.emit(wave_index + 1, _phase_timer)

func _enter_spawning() -> void:
    phase = Phase.SPAWNING
    _spawn_cursor = 0
    _spawn_timer = 0.0
    EventBus.wave_started.emit(wave_index + 1)

func _physics_process(delta: float) -> void:
    match phase:
        Phase.PREPARING:
            _phase_timer -= delta
            if _phase_timer <= 0.0:
                _enter_spawning()
        Phase.SPAWNING:
            _tick_spawn(delta)
        Phase.CLEARING:
            if _alive_zombies <= 0:
                _on_wave_cleared()

func _tick_spawn(delta: float) -> void:
    var w := waves[wave_index]
    _spawn_timer -= delta
    if _spawn_timer > 0.0:
        return
    _spawn_timer = w.spawn_interval
    _spawn_one(w)
    _spawn_cursor += 1
    if _spawn_cursor >= w.zombie_count:
        phase = Phase.CLEARING       # 本波投完，转清剿（不置全局完成标志）

func _on_wave_cleared() -> void:
    EventBus.wave_cleared.emit(wave_index + 1)
    wave_index += 1
    if wave_index >= waves.size():
        phase = Phase.LEVEL_CLEARED
        EventBus.level_cleared.emit()
    else:
        _enter_preparing()
```

关键修正点：
1. `wave_index` 是**独立计数器**，绝不用僵尸数量推导；
2. 清关条件 = `phase == CLEARING && _alive_zombies == 0`，`_alive_zombies` 由 `zombie_spawned` / `zombie_died` / `zombie_reached_house` 三个信号共同维护，不做场景遍历；
3. 波与波之间强制 `PREPARING` 阶段（5~10 秒），既是玩法节奏（PVZ 的 "A HUGE WAVE OF ZOMBIES IS APPROACHING" 就是靠这个），也让玩家有补种窗口。

### 1.5 【P1-1】Resource 是共享资产，不可运行时写入

```gdscript
# zombie_base.gd — 危险写法
zombie_data.is_armored = false      # ← zombie_data 是 .tres 资源，所有同类僵尸共享！
```

后果：
1. 打碎一只铁桶僵尸的护甲，**场上所有铁桶僵尸的护甲状态一起变**；
2. 在 Godot 编辑器内运行时，这个修改会被**写回磁盘上的 `.tres` 文件**（Resource 在编辑器中是持久对象），下次打开项目数据时已被污染；
3. `.tres` 是引用语义，导出的 PCK 里所有实例共享同一份，行为更不可预测。

**修复**：Resource 只存**静态配置**，运行时状态一律放实例变量。

```gdscript
# zombie_base.gd
var armor_broken: bool = false      # 实例状态

func take_damage(amount: float) -> void:
    if current_armor_health > 0.0:
        current_armor_health -= amount
        if current_armor_health <= 0.0:
            var overflow := -current_armor_health
            current_armor_health = 0.0
            armor_broken = true                  # 只动实例
            _on_armor_broken()                   # 换外观/播音效
            amount = overflow
        else:
            amount = 0.0
    ...
```

**给 `DataRegistry` 加一层保护**，避免未来再犯：

```gdscript
func get_zombie(zombie_id: String) -> ZombieData:
    var data := _zombies.get(zombie_id) as ZombieData
    if data == null:
        push_warning("[DataRegistry] 未找到僵尸: %s" % zombie_id)
        return null
    return data      # 只读契约：调用方不得修改返回对象的任何字段
```

并在 `PlantData.gd` / `ZombieData.gd` 头部写明契约注释：

```gdscript
## 【重要契约】本 Resource 为全局共享的只读配置。
## 任何运行时状态（当前血量、护甲是否破碎、冷却进度）必须保存在实例变量中，
## 严禁对 Resource 字段赋值，否则会污染同类型所有实例并可能写脏磁盘文件。
```

### 1.6 【P1-4】清理冗余系统

| 冗余项 | 现状 | 处置建议 |
|---|---|---|
| `scripts/roguelike/upgrade_system.gd` | 全局无任何引用（已 grep 确认） | **删除**。强化计算统一走 `RunData` + 新的属性管线（2.5） |
| `scripts/roguelike/difficulty_scaler.gd` | 全局无任何引用 | **改造**为唯一难度入口，或删除并把公式并入 `LevelManager` |
| `RunData.unlocked_plants` vs `DataRegistry._available_plants` | 两套解锁状态，`RunData.unlock_plant()` 会同步写 `DataRegistry`，但 HUD 读 `RunData`、奖励读 `DataRegistry` | **只保留 `RunData.unlocked_plants`**，删掉 `DataRegistry` 的解锁相关方法与字段 |
| `RunData.difficulty_level` vs `RunData.current_level_index` | 两套关卡计数，前者在 `level_select_ui` 里 +1，后者在 `game_manager` 里 +1 | **统一为 `run_depth`**，难度由 `run_depth` 推导，消除双轨 |
| `LevelManager._get_environment_modifiers()` | 生成了 `night_mode` / `reduced_sun_production` / `grave_spawn`，但无任何消费者 | 要么实现（见 2.6），要么先删除，不要留空壳 |

> **原则**：死代码比缺失的功能更贵。它会让下一个接手的人（包括三周后的你）误以为系统已经存在，从而花时间去找「为什么没生效」。

### 1.7 目标架构：分层与依赖方向

```
┌──────────────────────────────────────────────────────────┐
│  表现层  Presentation                                     │
│  HUD / 菜单 / 场景节点 / Sprite / 动画 / 相机 / 特效        │
│  只做：读状态 → 渲染；发意图 → 事件。不做规则判断           │
└───────────────▲──────────────────────┬───────────────────┘
                │ 信号（意图 / 事实）   │ 只读查询
┌───────────────┴──────────────────────▼───────────────────┐
│  系统层  Systems                                          │
│  WaveDirector / EconomySystem / SpawnSystem /             │
│  CombatResolver / UpgradeService / SaveService            │
│  持有并修改状态，是唯一的规则裁决者                         │
└───────────────▲──────────────────────┬───────────────────┘
                │ 调用                  │ 读取
┌───────────────┴──────────────────────▼───────────────────┐
│  数据层  Data                                             │
│  DataRegistry / RunData / PlantData / ZombieData /        │
│  WaveConfig / UpgradeData / SaveGame                      │
│  纯数据 + 纯函数，无副作用，可单独单测                      │
└──────────────────────────────────────────────────────────┘

依赖方向严格自上而下单向。系统层之间不互相持有引用，需要协作时通过 EventBus。
```

**目录最终形态建议**：

```
scripts/
├── core/                    # 引擎级基础设施
│   ├── event_bus.gd         # Autoload
│   ├── data_registry.gd     # Autoload
│   ├── run_data.gd          # Autoload
│   ├── save_service.gd      # Autoload（新增）
│   ├── audio_service.gd     # Autoload（新增）
│   ├── object_pool.gd       # 通用对象池（新增）
│   └── scene_router.gd      # 场景切换 + 过场（新增，解决 P1-5）
├── systems/                 # 系统层（原 core/game_manager 拆分）
│   ├── battle_director.gd   # 战斗总控 + 状态机
│   ├── wave_director.gd
│   ├── economy_system.gd
│   ├── spawn_system.gd
│   └── combat_resolver.gd   # 伤害/护甲/减速/暴击结算
├── entities/                # 实体（原 plants/ zombies/ projectiles/）
│   ├── plant_base.gd
│   ├── zombie_base.gd
│   └── projectile_base.gd
├── grid/
├── roguelike/
├── ui/
└── data/                    # Resource 定义（原 resources_data/）
```

### 1.8 游戏状态机与关卡生命周期

当前 `GameManager.GameState` 定义了 6 个状态，但只有 `PLAYING` 真正被检查，其余状态从未驱动任何分支。建议改为**两级状态机**：

**外层：应用流程状态机**（`SceneRouter` Autoload，全项目唯一）

```
BOOT → MAIN_MENU → RUN_MAP(选路) → BATTLE(战斗) → REWARD(选奖励)
                                        ↓
                                   GAME_OVER → MAIN_MENU
```

```gdscript
# core/scene_router.gd
const SCENES := {
    "main_menu":   "res://scenes/main_menu.tscn",
    "run_map":     "res://scenes/level_select.tscn",
    "battle":      "res://scenes/game.tscn",
    "reward":      "res://scenes/ui/reward_select.tscn",
    "game_over":   "res://scenes/ui/game_over.tscn",
}

func goto(key: StringName, payload: Variant = null) -> void:
    var path := SCENES.get(key) as String
    if path.is_empty():
        push_error("[SceneRouter] 未知场景: %s" % key); return
    # 关键：用 change_scene_to_file 而非 add_child，旧场景会被完整释放
    var err := get_tree().change_scene_to_file(path)
    if err != OK:
        push_error("[SceneRouter] 切换失败: %s (%d)" % [path, err])
        return
    if payload != null:
        _pending_payload = payload      # 新场景 _ready 时来取
```

> 这一条同时解决 **P1-5**：当前 `GameManager._show_reward_screen()` 把奖励界面 `add_child` 到 root，旧 `Game` 场景仍在运行（僵尸继续移动、`_process` 照跑、`EventBus` 连接未断开）。多跑几关后会累积多个 `Game` 实例，信号被重复响应——这是典型的「内存 + 逻辑」双泄漏。

**内层：战斗状态机**（`BattleDirector`，仅战斗场景内）

```
ENTER → PREPARE(布阵倒计时 10s) → COMBAT ⇄ PAUSED
                                      ├→ WAVE_CLEAR → PREPARE（下一波）
                                      ├→ LEVEL_CLEARED（所有波次清空）
                                      └→ DEFEAT（生命归零）
```

暂停必须用 `get_tree().paused = true` + 节点 `process_mode`（Godot 原生支持），而不是自己加 `if is_paused: return`。

```gdscript
func set_paused(paused: bool) -> void:
    get_tree().paused = paused
    # HUD 根节点设为 PROCESS_MODE_ALWAYS，保证暂停菜单本身还能响应输入
```

### 1.9 数据流图（阳光结算为例，修复后）

```
玩家点击 Cell
   │
   ▼ EventBus.plant_place_requested(plant_id, cell_pos)
BattleDirector._on_plant_place_requested()
   ├─ 校验状态 / 阳光 / 格子占用
   ├─ EconomySystem.spend(cost)
   │     └─ EventBus.sun_changed  ──────────►  HUD 更新阳光数字（表现层只订阅）
   ├─ ObjectPool.acquire(plant_id)
   ├─ GridManager.register_plant()
   │     └─ 植物.field = self（依赖注入，不再遍历父节点）
   └─ EventBus.plant_placed  ─────────────►  音效 / 粒子 / 统计（只广播，无人回环）
```

### 1.10 存档与元数据

Roguelike 至少需要两层存档：

| 存档 | 内容 | 时机 | 文件 |
|---|---|---|---|
| **Meta（永久）** | 累计通关次数、解锁图鉴、最高难度、历史最佳 Build、设置项（音量/画质） | 局外，每次变更即存 | `user://meta.save` |
| **Run（局内）** | 地图数据、已走路径、强化列表、阳光、当前波次、种子 | 每关结束 + 退出时自动存 | `user://run.save` |

```gdscript
# 存档用 Resource + ResourceSaver，Godot 原生支持，比 JSON 更省事
class_name SaveGame extends Resource
@export var version: int = 1
@export var seed: int = 0
@export var run_depth: int = 0
@export var unlocked_plants: PackedStringArray = PackedStringArray(["peashooter", "sunflower"])
@export var permanent_upgrades: Dictionary = {}

static func load_or_create(path: String) -> SaveGame:
    if ResourceLoader.exists(path):
        var s := ResourceLoader.load(path) as SaveGame
        if s and s.version == 1:
            return s
    return SaveGame.new()

func persist(path: String) -> void:
    ResourceSaver.save(self, path)
```

**必须做版本迁移**：`version` 字段从第一天就要有，否则数据结构一变老存档全废。

---

## 2. 核心玩法实现

### 2.1 战斗主循环：用行索引取代全树扫描

#### 问题

```gdscript
# peashooter.gd — 每个植物、每一帧
func _has_zombies_in_row() -> bool:
    var zombies := get_tree().get_nodes_in_group("zombies")   # 全树遍历！
    for zombie in zombies:
        if zombie.get_row() == grid_pos.y and zombie.position.x > position.x:
            return true
    return false
```

以 20 株豌豆射手、场上 60 个节点、60fps 计算：
`20 × 60 × 60 = 72,000` 次节点访问 / 秒。僵尸数上升后是 `植物数 × (植物数+僵尸数+子弹数) × 60`，**二次增长**。这是本项目最典型的性能陷阱。

#### 修复：维护行索引（Row Index）

```gdscript
# grid/grid_manager.gd
var _zombies_by_row: Array = []     # Array[Array[ZombieBase]]，长度 ROWS
var _plants_by_row: Array = []      # Array[Array[PlantBase]]

func _ready() -> void:
    for r in ROWS:
        _zombies_by_row.append([])
        _plants_by_row.append([])
    _create_grid_for_input()        # 注意：Cell 只用于输入与高亮，不再存植物引用（可选）

# —— 僵尸侧 ——
func register_zombie(z: ZombieBase) -> void:
    _zombies_by_row[z.row].append(z)
    z.field = self

func unregister_zombie(z: ZombieBase) -> void:
    _zombies_by_row[z.row].erase(z)

## 取本行内，x 落在 [from_x, to_x] 区间中「最靠左」的僵尸（子弹扫掠用）
func first_zombie_in_range(row: int, from_x: float, to_x: float) -> ZombieBase:
    if row < 0 or row >= ROWS:
        return null
    var best: ZombieBase = null
    for z in _zombies_by_row[row]:
        if not is_instance_valid(z) or not z.is_active:
            continue
        if z.hit_center_x() >= from_x and z.hit_center_x() <= to_x:
            if best == null or z.hit_center_x() < best.hit_center_x():
                best = z
    return best

## 取本行内 x 大于 min_x 的第一个僵尸（射手索敌用），已按 x 升序维护则 O(log n) / O(1)
func first_zombie_ahead(row: int, min_x: float) -> ZombieBase:
    var list: Array = _zombies_by_row[row]
    for z in list:
        if is_instance_valid(z) and z.is_active and z.hit_center_x() > min_x:
            return z            # 若维护有序，第一个就是
    return null
```

```gdscript
# peashooter.gd — 修复后：O(1)~O(k)，k 为本行僵尸数
func _attack_process(delta: float) -> void:
    if not field.has_zombie_ahead(grid_pos.y, position.x):
        attack_timer = plant_data.attack_cooldown     # 无目标时锁定冷却，避免"攒爆发"
        return
    attack_timer -= delta
    if attack_timer <= 0.0:
        _shoot()
        attack_timer = get_effective_stat("attack_cooldown")
```

**优化上限**：若把 `_zombies_by_row[row]` 维护为按 x 升序（每次移动后做一次插入排序，僵尸在行内几乎不发生相对位置交换），`first_zombie_ahead` 直接取 `[0]`，`first_zombie_in_range` 二分查找，整场战斗的索敌开销降到几乎为零。

### 2.2 子弹系统：从 Area2D 改为行内扫掠

#### 问题

`ProjectileBase` 继承 `Area2D`，连接 `body_entered` / `area_entered`。但：

1. **场景中无任何 `collision_layer/mask` 配置**（已 grep 确认），所有 Area2D 默认 layer1/mask1，Godot 会做全量两两检测——45 个 Cell + 全部僵尸 + 子弹 + 阳光互相配对；
2. **高速子弹会穿透**：豌豆 300px/s，60fps 下每帧移动 5px；若掉帧到 20fps，每帧移动 15px，碰撞盒小于 15px 的目标会被跳过；
3. `Area2D` 的进出树、形状更新都有额外开销，而 PVZ 类子弹只需要「一维射线」判定。

#### 修复：扫掠检测（Swept Hit）

```gdscript
# entities/projectile_base.gd
extends Node2D
class_name ProjectileBase

var damage: float = 20.0
var speed: float = 480.0
var row: int = 0
var field: GridManager = null
var slow_effect: float = 0.0
var slow_duration: float = 3.0
var pierce_count: int = 0          # 穿透次数（0 = 命中即消失）

var _hit_radius: float = 12.0
var _lifetime: float = 6.0

func _physics_process(delta: float) -> void:
    var from_x := position.x
    var to_x := from_x + speed * delta

    # 一维扫掠：找出这一帧移动区间内，本行最靠左的僵尸
    var target := field.first_zombie_in_range(row, from_x - _hit_radius, to_x + _hit_radius)
    if target != null:
        position.x = target.hit_center_x()
        _hit(target)
        if pierce_count > 0:
            pierce_count -= 1
        else:
            _despawn()
            return

    position.x = to_x

    # 出界回收
    _lifetime -= delta
    if position.x > ProjectileBounds.MAX_X or _lifetime <= 0.0:
        _despawn()

func _hit(zombie: ZombieBase) -> void:
    CombatResolver.apply_damage(zombie, damage, &"projectile")
    if slow_effect > 0.0:
        zombie.apply_slow(slow_effect, slow_duration)
    FX.spawn(&"pea_splat", position)
    AudioService.play_sfx(&"hit_flesh")
```

收益：
- 取消所有子弹的 `Area2D`（同屏 120 发子弹 = 少 120 个物理体）；
- 天然免疫穿透（扫掠是连续区间判定，与帧率无关）；
- 判定开销 O(本行僵尸数)，且可用有序数组优化到 O(log n)。

> 保留 `Area2D` 的只有两类对象：**Cell（输入点击，45 个静态，开销可忽略）** 和 **Sun（掉落物点击）**。其余全部走显式逻辑判定。

### 2.3 僵尸 AI：显式状态机

当前 `_process_movement` 里用 `is_eating` 布尔量 + `_check_plant_collision` 里 `distance_to(plant) < 50` 做判定，存在三个问题：

1. 距离阈值 50 是"魔数"，格子 100px，僵尸从右往左走，可能跨过判定区；
2. 啃食开始后，若植物死亡，`current_target` 失效检查在 `_attack_plant` 里，存在一帧的状态不一致；
3. 缺少"死亡""被击退""被冻结"等状态，后续加眩晕/击退/抛掷时无从下手。

#### 修复

```gdscript
# entities/zombie_base.gd
enum ZState { WALK, EAT, FROZEN, KNOCKBACK, DYING, DESPAWN }

var state: ZState = ZState.WALK
var current_target: PlantBase = null

const EAT_OFFSET_X := 28.0      # 僵尸啃食判定点相对自身原点的偏移

func _physics_process(delta: float) -> void:
    match state:
        ZState.WALK:       _tick_walk(delta)
        ZState.EAT:        _tick_eat(delta)
        ZState.FROZEN:     _tick_frozen(delta)
        ZState.KNOCKBACK:  _tick_knockback(delta)
        ZState.DYING:      pass          # 播死亡动画，动画回调里 _despawn()

func _tick_walk(delta: float) -> void:
    var spd := speed * _speed_modifier()
    position.x -= spd * delta

    # 推家判定
    if position.x <= HOUSE_LINE_X:
        _reach_house(); return

    # 啃食判定：用「僵尸嘴部 x」换算列，取该列植物
    var mouth_x := position.x - EAT_OFFSET_X
    var col := field.world_x_to_col(mouth_x)
    if col < 0:
        return
    var plant := field.get_plant_at(row, col)
    if plant != null and is_instance_valid(plant) and plant.is_active:
        _enter_eat(plant)

func _enter_eat(plant: PlantBase) -> void:
    state = ZState.EAT
    current_target = plant
    attack_timer = 0.0                     # 立即咬第一口，手感更"咬住"
    plant.died.connect(_on_target_died, CONNECT_ONE_SHOT)   # 目标死亡立刻退出啃食

func _tick_eat(delta: float) -> void:
    attack_timer -= delta
    if attack_timer <= 0.0:
        attack_timer = zombie_data.attack_cooldown
        if is_instance_valid(current_target) and current_target.is_active:
            current_target.take_damage(zombie_data.attack_damage)
            AudioService.play_sfx(&"chomp")

func _on_target_died(_p: PlantBase) -> void:
    if state == ZState.EAT:
        state = ZState.WALK
        current_target = null
```

配套给 `GridManager` 加两个纯函数：

```gdscript
func world_x_to_col(x: float) -> int:
    var c := int((x - GRID_START_X) / CELL_SIZE.x)
    if c < 0 or c >= COLS:
        return -1
    return c

func col_to_world_x(col: int) -> float:
    return GRID_START_X + col * CELL_SIZE.x + CELL_SIZE.x * 0.5
```

**给每个实体补一个 `hit_center_x()`**：判定要用"碰撞中心"而非"节点原点"。当前 `Cell` 与植物都放在格子中心，节点原点即中心，暂时一致；但一旦加入"高坚果占 2 格""僵尸有 20px 视觉偏移"就会错位。提前定好接口，避免后期大改。

### 2.4 阳光经济：修复双重结算

#### 问题

```gdscript
# sunflower.gd
func _produce_sun() -> void:
    EventBus.sun_collected.emit(plant_data.sun_production)   # ← 第 1 次结算
    var sun := sun_scene.instantiate()                        # ← 掉落物
    ...
# sun.gd
func collect() -> void:
    EventBus.sun_collected.emit(sun_amount)                   # ← 第 2 次结算
```

玩家点不点，阳光都会到账——点击只是"再拿一份"。向日葵理论产量直接翻倍（25 → 50 / 10s），且掉落物形同虚设。

#### 修复：单一结算点

```gdscript
# sunflower.gd — 只生成掉落物，不结算
func _produce_sun() -> void:
    var sun := ObjectPool.acquire(&"sun") as Sun
    sun.setup(plant_data.sun_production, position + Vector2(randf_range(-24, 24), -36))
    sun.auto_collect_delay = 8.0          # 原版 8 秒未拾取自动回收
```

```gdscript
# sun.gd — 唯一结算点
func collect(by_player: bool = true) -> void:
    if _collected:
        return
    _collected = true
    EconomySystem.gain(sun_amount, by_player)     # 系统层唯一入口
    _fly_to_hud()                                  # 表现层动画
```

```gdscript
# systems/economy_system.gd
func gain(amount: int, _by_player: bool) -> void:
    var penalty := Environment.current_sun_penalty()   # 环境效果钩子（黑夜/减产）
    var actual := maxi(0, int(amount * (1.0 - penalty)))
    current_sun = mini(current_sun + actual, MAX_SUN)
    RunData.total_sun_collected += actual
    EventBus.sun_changed.emit(current_sun, actual)
```

**经济系统要独立成模块**，因为它是唯一需要被多方读写的资源：向日葵产出、天空掉落、商店购买、强化折扣、环境惩罚。散在各处迟早出 bug。

### 2.5 数值系统：统一属性管线

#### 问题

```gdscript
# plant_data.gd — 所有属性一律乘法
func get_effective_stat(stat: String) -> float:
    return float(get(stat)) * RunData.get_upgrade_value(plant_id, stat)
```

但 `UpgradeData` 里 `sun_cost` 用的是**绝对值**语义：

```gdscript
{"stat": "sun_cost", "name": "费用", "desc": "阳光费用 -10", "value": -10}
```

结果：`sun_cost = 100 × (1 + (-10)) = -900`。强化一次"费用 -10"，实际变成"费用 -900"（负数），玩家可以无限白嫖植物。

#### 修复：采用 increase / more / flat 三段式管线

这是 ARPG（PoE / Diablo）验证过的模型，能同时表达加法、乘法、绝对值三类强化，且永远不会有语义冲突。

```gdscript
# data/stat_modifier.gd
class_name StatModifier extends RefCounted

var flat: float = 0.0      # 直接加：sun_cost -10 → flat = -10
var inc: float = 0.0       # 加法叠加：+20% 与 +30% → +50%
var more: float = 1.0      # 乘法叠加：×1.2 与 ×1.3 → ×1.56

func merge(other: StatModifier) -> void:
    flat += other.flat
    inc += other.inc
    more *= other.more
```

```gdscript
# data/plant_data.gd
const STAT_FLOORS := {
    "attack_cooldown": 0.15,     # 攻速上限：最快 0.15s 一发
    "sun_cost": 0.0,
    "max_health": 1.0,
    "attack_damage": 0.0,
}
const INT_STATS := ["sun_cost"]

func get_effective_stat(stat: String) -> float:
    var base := float(get(stat))
    var m := RunData.get_modifier(plant_id, stat)
    var value := (base + m.flat) * (1.0 + m.inc) * m.more
    if STAT_FLOORS.has(stat):
        value = maxf(value, STAT_FLOORS[stat])
    if stat in INT_STATS:
        return float(roundi(value))
    return value
```

| 强化项 | 配置 | 计算 | 结果 |
|---|---|---|---|
| 攻击力 +20%（两次） | `inc = 0.2` ×2 | `20 × (1+0.4) × 1.0` | 28 |
| 攻速 +20% | `inc = -0.15` | `1.5 × 0.85` | 1.275s |
| 费用 -10 | `flat = -10` | `100 + (-10)` | 90 ✅ |
| 生命 +25% | `inc = 0.25` | `400 × 1.25` | 500 |
| 稀有「全属性 +30%」 | `more = 1.3` | 全属性 ×1.3 | 稀有度有实感 |

**配套建议**：把数值从 `.tres` 里再抽一层，允许用 CSV/JSON 批量编辑并做**平衡性批量模拟**。5 种植物 4 种僵尸可以手填，但做到 30 种植物时，靠手填试错是不可行的——写个 20 行的 Python 脚本跑 DPS/HP 曲线比对，比在编辑器里反复试玩高效得多。

### 2.6 波次与难度曲线

#### 修复后的波次配置（数据化）

把波次从代码里搬出来，做成可编辑资源：

```gdscript
# data/wave_config.gd
class_name WaveConfig extends Resource
@export var delay_before_wave: float = 8.0
@export var spawn_interval: float = 2.5
@export var zombie_count: int = 6
@export var zombie_weights: Dictionary = {"basic": 80, "cone": 20}   # 权重和不必为 100
@export var is_huge_wave: bool = false          # 触发大字提示 + 音效
```

```gdscript
# data/level_config.gd
class_name LevelConfig extends Resource
@export var level_index: int = 1
@export var waves: Array[WaveConfig] = []
@export var environment: PackedStringArray = []     # night / low_sun / graves / fog
@export var terrain_blocked: Array[Vector2i] = []   # 不可种植格（屋顶/水池）
@export var starting_sun: int = 150
@export var lives: int = 5
```

#### 难度曲线建议值

现在的公式 `hp = 1.0 + (level-1)*0.25` 是**线性**的，10 关后 HP ×3.25，而玩家强化是乘法叠加（`inc` 累加 + `more` 累乘），中后期玩家成长会远超僵尸成长，游戏在第 8 关左右就失去挑战。

建议改为**混合曲线**：僵尸强度线性 + 指数，玩家成长以 `inc`（加法叠加，边际递减）为主。

| 关卡 | 波数 | 僵尸总数 | HP 倍率 | 速度倍率 | 新增类型 | 环境 |
|---|---|---|---|---|---|---|
| 1 | 2 | 8 | 1.00 | 1.00 | basic | — |
| 2 | 3 | 14 | 1.15 | 1.05 | flag | — |
| 3 | 3 | 20 | 1.32 | 1.10 | cone | — |
| 4 | 4 | 28 | 1.52 | 1.15 | — | — |
| 5 | 4 | 38 | 1.75 | 1.20 | bucket | low_sun(−25%) |
| 6 | 5 | 50 | 2.01 | 1.25 | — | low_sun |
| 7 | 5 | 64 | 2.31 | 1.30 | — | night |
| 8 | 6 | 80 | 2.66 | 1.35 | — | night + low_sun |
| 9 | 6 | 98 | 3.06 | 1.40 | — | night + graves |
| 10 | 8 | 130 | 3.52 | 1.45 | **BOSS** | 全环境 |

HP 倍率公式：`1.0 + (lv-1) * 0.12 + pow(lv-1, 1.6) * 0.035`（线性 + 超线性），比纯线性更能跟上玩家的乘法成长。

**环境效果必须真正实现**，否则不如删掉（当前就是空壳）：

| 环境 | 实现要点 |
|---|---|
| `low_sun` | `EconomySystem` 产出 ×(1−penalty)；天空阳光掉落频率 ×0.5 |
| `night` | 背景叠加暗色 `CanvasModulate`；取消天空阳光掉落；小喷菇/阳光菇类免费植物登场；每 20s 天降一次阳光补偿 |
| `graves` | 关卡开始时在随机格生成墓碑（占据格、可被樱桃炸弹清除、每 15s 概率孵化僵尸） |
| `fog` | 右侧 3 列叠加雾气遮罩（可用 `Sprite2D` + 渐隐 alpha，或 `CanvasModulate`） |

### 2.7 肉鸽层：地图、奖励与随机性

#### 2.7.1 确定性随机（必备）

Roguelike 的 bug 复现、"每日挑战"、回放功能，全部依赖可复现随机。**现在项目里全用 `randi()`（全局 RNG），无法复现。**

```gdscript
# core/run_data.gd
var run_seed: int = 0
var rng_map := RandomNumberGenerator.new()      # 地图生成专用
var rng_reward := RandomNumberGenerator.new()   # 奖励专用
var rng_battle := RandomNumberGenerator.new()   # 战斗内掉落/暴击专用

func begin_run(seed_value: int = -1) -> void:
    run_seed = seed_value if seed_value > 0 else (randi() & 0x7FFFFFFF)
    rng_map.seed = run_seed
    rng_reward.seed = run_seed ^ 0x9E3779B9
    rng_battle.seed = run_seed ^ 0x85EBCA6B
    print("[RunData] 本局种子: %d（可在标题界面输入以复现）" % run_seed)
```

战斗内一律用 `RunData.rng_battle.randi_range(...)`，**不要**再用全局 `randi()`。表现层的粒子抖动可以继续用全局 `randi()`（不影响逻辑）。

#### 2.7.2 地图生成改进

当前 `MapNode.generate_map` 用**全连接**（每个节点连下一层所有节点），玩家实际上没有路线选择——「选择」是 Roguelike 的核心，全连接等于没有选择。

```gdscript
# 改进：每个节点只连 1~2 个下层节点，且保证边不交叉、每个下层节点至少有一个入边
static func connect_layers(prev_layer: Array, next_layer: Array, rng: RandomNumberGenerator) -> void:
    # 1. 保证每个 next 节点至少一条入边（防止死路）
    for j in next_layer.size():
        var src_i := clampi(roundi(float(j) * (prev_layer.size() - 1) / maxi(1, next_layer.size() - 1)), 0, prev_layer.size() - 1)
        _link(prev_layer[src_i], next_layer[j])
    # 2. 随机补 1 条交叉边，制造分叉
    for node in prev_layer:
        if node.connected_nodes.size() < 2 and rng.randf() < 0.45:
            var cand = next_layer[rng.randi() % next_layer.size()]
            if cand not in node.connected_nodes:
                _link(node, cand)
```

节点类型权重也建议按层控制（上层多战斗、中层给商店/休息、BOSS 前必给一次休息）：

```
第 1 层：BATTLE 100%
第 2~n-2 层：BATTLE 55% / ELITE 18% / SHOP 12% / REST 15%
倒数第 2 层：REST 40% / SHOP 30% / BATTLE 30%
最后一层：BOSS 100%
```

#### 2.7.3 奖励系统改进

当前 `UpgradeData.generate_random_upgrades()` 每次调用都 `UpgradeData.new()` 创建临时对象，`upgrade_id` 里塞了 `randi()` —— **同一强化每次 id 都不同**，无法做「已获取强化」去重，也无法存档。

**修复**：强化项改为静态 `.tres` 资源池（`resources/upgrades/` 目前是空的，正好补上），运行时只随机抽取 id，不动态构造。

```gdscript
# resources/upgrades/peashooter_damage.tres
upgrade_id = "peashooter_damage"
upgrade_name = "豌豆射手 · 尖锐弹头"
description = "豌豆射手攻击力 +20%"
target_plant = "peashooter"
stat = "attack_damage"
mod_type = "inc"          # flat / inc / more
value = 0.20
rarity = "common"
max_stacks = 5            # 可叠加次数上限
```

```gdscript
# systems/reward_service.gd
const RARITY_WEIGHT := {"common": 70, "rare": 25, "epic": 5}

func roll_options(count: int) -> Array[UpgradeData]:
    var pool := DataRegistry.get_all_upgrades()
    var weighted: Array[UpgradeData] = []
    for up in pool:
        # 过滤：目标植物未解锁 / 已达叠加上限 / 互斥标记
        if not _is_available(up):
            continue
        var w: int = RARITY_WEIGHT.get(up.rarity, 0)
        for _i in w / 10:
            weighted.append(up)
    var result: Array[UpgradeData] = []
    while result.size() < count and not weighted.is_empty():
        var pick: UpgradeData = weighted[RunData.rng_reward.randi() % weighted.size()]
        if pick not in result:
            result.append(pick)
        else:
            weighted.erase(pick)        # 抽到重复就移除，保证不重复
    return result
```

奖励类型建议扩展（当前只有属性强化，玩到第 5 关就会腻）：

| 类型 | 示例 | 实现复杂度 |
|---|---|---|
| 属性强化 | 攻击/攻速/费用/血量 | ★☆☆ 已有 |
| 植物解锁 | 获得寒冰射手 | ★☆☆ 已有 |
| 全局增益 | 开局 +50 阳光 / 每行首发植物免费 | ★★☆ |
| 机制改造 | 豌豆有 15% 概率穿透 / 坚果死亡时爆炸 | ★★☆ 最有 roguelike 味道 |
| 经济类 | 商店 8 折 / 每关结束获得阳光 | ★★☆ |
| 诅咒类（高风险） | 僵尸 +20% 速度，但奖励翻倍 | ★★☆ 制造抉择 |
| 主动道具 | 全场冻结 3s / 立即清屏 | ★★★ |

**「机制改造」类强化是 Roguelike 的灵魂**，优先级应高于纯数值强化。数值强化玩家感知是"变强了"，机制强化感知是"变好玩了"。

### 2.8 打击感（Juice）：从"能玩"到"好玩"

这是最容易被忽略、投入产出比却最高的一块。目前项目完全没有反馈层——僵尸被打只是掉血条。以下 8 项建议全部实现也只要 1~2 天，但手感提升是数量级的：

| 手法 | 实现 | 参数建议 |
|---|---|---|
| **命中停顿 (Hit Stop)** | 命中瞬间 `Engine.time_scale = 0.05`，0.04s 后恢复 | 只对暴击/击杀触发，不要每次命中都停 |
| **屏幕震动** | 相机偏移随机向量，指数衰减 | 幅度 2~4px，时长 0.15s；爆炸 8px / 0.3s |
| **受击闪白** | `sprite.material` 用 Shader 或 `modulate` 一帧纯白 | 80ms |
| **击退** | 命中时 `position.x += 3`，弹性回落 | 小怪 3px，大怪 0px |
| **伤害数字** | 飘字上浮 + 淡出，暴击用更大字号与不同颜色 | 对象池复用，同帧合并 |
| **缩放弹性** | 植物种下时 `scale 0 → 1.15 → 1.0` | 0.18s，`EASE_OUT_BACK` |
| **粒子** | 豌豆溅射、僵尸碎块、阳光拖尾 | `GPUParticles2D`，上限 300 粒子 |
| **音效分层** | 命中音有 3~4 个随机变体，避免单调 | 随机不重复上一个 |

```gdscript
# core/fx.gd（Autoload）
static func hit_stop(duration: float = 0.04, scale: float = 0.05) -> void:
    Engine.time_scale = scale
    var t := Engine.get_main_loop().create_timer(duration * scale)
    t.timeout.connect(func(): Engine.time_scale = 1.0)

static func shake(amount: float, duration: float = 0.15) -> void:
    var cam := _get_battle_camera()
    if cam:
        cam.add_trauma(amount, duration)
```

> ⚠️ `Engine.time_scale` 会影响**所有**基于 delta 的逻辑。确保暂停菜单、UI 动画使用 `PROCESS_MODE_ALWAYS` 且不受 time_scale 影响，否则暂停时会卡住。

### 2.9 玩法扩展优先级（内容侧）

| 优先级 | 内容 | 理由 |
|---|---|---|
| P0 | 双发射手（Gatling）、小喷菇（免费，0 阳光） | 填空缺：DPS 成长位 / 开局应急位 |
| P0 | 铁门僵尸、撑杆僵尸 | 增加"解法"需求：穿透 / 阻挡 |
| P1 | 铲子（移除植物）、植物冷却可视化 | 无铲子的塔防是残缺的；当前卡片无冷却 UI |
| P1 | 每条路的"最后一波"推车（Lawn Mower） | 原版容错机制，避免一次失误直接失败 |
| P2 | BOSS 战（多阶段 + 技能） | 肉鸽层的里程碑，需要独立场景与血量条 |
| P2 | 地形变体（夜晚/屋顶/泳池） | 依赖 `terrain_blocked` 与种植限制，工作量大 |
| P3 | 植物图鉴 / 数据统计 / 成就 | 长线留存内容，最后做 |

---

## 3. 性能优化

### 3.1 渲染后端与项目设置

当前 `project.godot` 用的是 **Forward Plus**（为 3D PBR 设计的 Vulkan 高端管线），跑纯 2D 精灵游戏属于杀鸡用牛刀：启动时间更长、显存占用更高、在集显/老机器上驱动兼容性更差。

**建议改为 Compatibility（OpenGL 3 / ANGLE）。**

```ini
[rendering]

rendering_device/driver.windows="d3d12"     ; ← 删除，Compatibility 下不需要
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/canvas_textures/default_texture_filter=1     ; 1 = Nearest，保持像素/卡通锐利
textures/vram_compression/import_etc2_astc=false
2d/snap/snap_2d_transforms_to_pixel=true              ; 消除精灵亚像素抖动
2d/snap/snap_2d_vertices_to_pixel=true
anti_aliasing/quality/msaa_2d=0                       ; 2D 正交渲染不需要 MSAA
limits/rendering/max_renderable_elements=80000
environment/defaults/default_clear_color=Color(0.06,0.12,0.06,1)

[display]
window/stretch/mode="canvas_items"          ; 比 "2d" 更适合像素对齐
window/stretch/aspect="keep"
window/vsync/vsync_mode=1                   ; Enabled，避免无限制帧率空转

[application]
run/max_fps=60                              ; 笔记本省电，也避免物理步进抖动
run/low_processor_mode=false                ; 有持续动画，不开
```

**删除无用的 3D 物理配置**：

```ini
[physics]
3d/physics_engine="Jolt Physics"    ; ← 纯 2D 项目完全不需要，删掉整节
```

**补充 2D 物理层命名**（后续配碰撞层的必备基础设施）：

```ini
[layer_names]
2d_physics/layer_1="GridCell"
2d_physics/layer_2="Plant"
2d_physics/layer_3="Zombie"
2d_physics/layer_4="Pickup"
2d_physics/layer_5="Projectile"
```

### 3.2 碰撞层矩阵

当前**零配置**（已 grep 确认），所有 Area2D 默认 `layer=1, mask=1`，Godot 会对所有 Area2D 两两做相交测试。45 个 Cell + 60 僵尸 + 120 子弹 = 225 个对象，理论配对数 ~25,000 对/帧。

按 2.2 的方案，子弹不再用 Area2D，僵尸不用 Area2D 做碰撞（改显式行扫描），那么**保留 Area2D 的只有 Cell 和 Sun**。此时配置如下：

| 对象 | Layer | Mask | 说明 |
|---|---|---|---|
| Cell | 1 (GridCell) | — | 只需接收鼠标 `input_event`，不需要检测任何东西 → **mask 设 0** |
| Sun | 2 (Pickup) | — | 同理，只需点击 → **mask 设 0** |
| 植物 / 僵尸 / 子弹 | — | — | 不使用 Area2D，逻辑判定 |

**关键技巧**：只需响应鼠标点击的 Area2D，把 `collision_mask` 设为 `0`，Godot 会完全跳过它的物理配对计算。45 个 Cell 的检测开销直接归零。

```gdscript
# 在 cell.tscn / sun.tscn 中设置，或在 _ready 里
func _ready() -> void:
    collision_layer = 1
    collision_mask = 0          # 不做任何物理检测
    input_pickable = true       # 仍可接收鼠标事件
    monitoring = false          # 明确关闭监控
    monitorable = false
```

若后续仍需要物理检测（如范围爆炸用 `Area2D` 查询），采用**按需开启**：

```gdscript
# 樱桃炸弹：爆炸瞬间临时开启检测，一帧后关闭
func _explode() -> void:
    _area.collision_mask = LAYER_ZOMBIE
    _area.monitoring = true
    await get_tree().process_frame
    for body in _area.get_overlapping_bodies():
        (body as ZombieBase).take_damage(damage)
    _area.monitoring = false
    _area.collision_mask = 0
```

### 3.3 对象池

当前每生成一个对象就 `instantiate()`，死亡就 `queue_free()`。以一局 10 关、每关 100 僵尸、500 子弹计算，是 6000 次实例化 + 6000 次释放，每次都伴随节点树插入/删除、信号连接、内存分配。

**Godot 的节点创建成本不低**（尤其带子节点的场景），峰值时会出现明显卡顿尖峰。

```gdscript
# core/object_pool.gd (Autoload)
extends Node

var _pools: Dictionary = {}          # StringName -> Array[Node]
var _prototypes: Dictionary = {}     # StringName -> PackedScene
var _warm_sizes: Dictionary = {}     # 预热数量
var _active_parents: Dictionary = {} # StringName -> Node

func register(key: StringName, scene_path: String, parent: Node, warm: int = 16) -> void:
    _prototypes[key] = load(scene_path)
    _active_parents[key] = parent
    _warm_sizes[key] = warm
    _pools[key] = []
    _warm_up(key, warm)

func acquire(key: StringName) -> Node:
    var pool: Array = _pools.get(key, [])
    var node: Node
    if pool.is_empty():
        node = (_prototypes[key] as PackedScene).instantiate()
        (_active_parents[key] as Node).add_child(node)
    else:
        node = pool.pop_back()
    node.set_process(true)
    node.set_physics_process(true)
    node.visible = true
    node.process_mode = Node.PROCESS_MODE_INHERIT
    return node

func release(key: StringName, node: Node) -> void:
    node.set_process(false)
    node.set_physics_process(false)
    node.visible = false
    node.process_mode = Node.PROCESS_MODE_DISABLED
    # 断开所有连接（若实体在 _ready 里连接了信号，这里要断开，否则重复连接）
    (_pools[key] as Array).append(node)

func _warm_up(key: StringName, n: int) -> void:
    var parent := _active_parents[key] as Node
    for i in n:
        var node := (_prototypes[key] as PackedScene).instantiate()
        parent.add_child(node)
        node.visible = false
        node.process_mode = Node.PROCESS_MODE_DISABLED
        (_pools[key] as Array).append(node)
```

**使用规范**：

```gdscript
# 僵尸
func _spawn_zombie(type_id: StringName, row: int) -> void:
    var z := ObjectPool.acquire(type_id) as ZombieBase
    z.reset_for_spawn(row)          # 必须提供 reset()，复位所有运行时状态
    field.register_zombie(z)

func _despawn() -> void:
    field.unregister_zombie(self)
    ObjectPool.release(zombie_data.zombie_id, self)   # 不调用 queue_free
```

> **对象池最容易踩的坑**：`reset()` 不完整。血量、速度、状态、tween、材质、计时器、信号连接，任何一项漏复位都会导致「新僵尸带着上一条命的状态出生」。建议把 `reset_for_spawn()` 写成与 `_ready()` 对称的强制清单，并加断言。

**预热时机**：加载界面时预热 16 个僵尸 / 32 个子弹 / 8 个阳光 / 8 个特效，避免第一次生成时的卡顿。

### 3.4 更新频率治理

当前**所有实体都用 `_process`**，且 `_process` 受帧率波动影响，物理相关的移动应统一用 `_physics_process`（固定步长，移动平滑且确定性好）。

**分层策略**：

| 对象 | 更新方式 | 频率 | 说明 |
|---|---|---|---|
| 僵尸移动 | `_physics_process` | 60Hz | 与物理同步，视觉平滑 |
| 子弹飞行 | `_physics_process` | 60Hz | 扫掠判定必须与移动同频 |
| 植物索敌 | 事件驱动 + 低频轮询 | 10Hz | 不需要每帧检查，用 0.1s 定时器 |
| 植物攻击计时 | `Timer` 或累加 delta | — | 无目标时不计时 |
| 血条 UI | 事件驱动 | — | 只在 `health_changed` 时更新，不要每帧写 `value` |
| HUD 文本 | 事件驱动 | — | 阳光/波次/生命，变更时才写 |
| 掉落物动画 | `Tween` | — | 用引擎补间，不占脚本时间 |

```gdscript
# 低频索敌：用计时器替代每帧
var _scan_interval: float = 0.1
var _scan_timer: float = 0.0

func _physics_process(delta: float) -> void:
    if state != ZState.WALK and state != ZState.EAT:
        return
    _scan_timer -= delta
    if _scan_timer <= 0.0:
        _scan_timer = _scan_interval
        _update_target()      # 10Hz 索敌
    _tick_state(delta)        # 60Hz 移动/攻击
```

**禁用空转的 `_process`**：

```gdscript
# 植物种下后无目标时，关闭 _process，靠僵尸进入行的事件唤醒
func _on_zombie_entered_row(row: int) -> void:
    if row == grid_pos.y:
        set_physics_process(true)

static func notify_zombie_entered(row: int) -> void:
    EventBus.zombie_entered_row.emit(row)
```

**Godot 4 特性**：对不需要处理逻辑的节点，直接 `set_physics_process(false)`，引擎会跳过整个回调，比在函数里 `if xx: return` 更彻底。

### 3.5 图集与纹理

**当前问题**：`素材/` 下 878 张散落 PNG。散图意味着每个精灵一次 draw call（Godot 4 有批处理，但**不同纹理之间无法合批**），同屏 100 个实体可能就是 100 次 draw call。

**处理方案（按优先级）**：

1. **按角色合并为 SpriteFrames / Atlas**
   Godot 4 原生支持图集导入：选中多个 PNG → Import 面板 → `TextureAtlas`（或先用外部工具打包）。

   ```
   assets/sprites/
   ├── atlas_plants.png + atlas_plants.json     ← 5 种植物全部动画帧
   ├── atlas_zombies.png + atlas_zombies.json   ← 4 种僵尸全部动画帧
   ├── atlas_ui.png + atlas_ui.json
   └── atlas_fx.png + atlas_fx.json
   ```

   推荐工具：**TexturePacker**（有免费版）/ **Free Texture Packer**（开源）/ Godot 内置 `AtlasTexture`。

2. **尺寸规范**
   - 目标 4 个图集，每个 ≤ 2048×2048（兼容性最好，所有设备都支持）
   - 图集内边距 2px，开启 extrude（防采样溢出）
   - 格式：RGBA8，VRAM Compressed（桌面）/ ETC2（移动端）

3. **纹理内存估算**
   ```
   2048 × 2048 × 4 bytes = 16 MB（未压缩，RGBA8）
   VRAM 压缩后 ≈ 4 MB
   4 个图集 ≈ 16 MB（压缩后）
   ```
   远优于 878 张散图的 878 次 I/O + 元数据开销。

4. **避免的坑**
   - 精灵尺寸不要超过图集单元边界
   - 需要独立缩放的 UI 图（九宫格）单独放，不进图集
   - 大背景图（1280×720）单独一张，不进图集

### 3.6 场景切换与内存

**修复 P1-5 后仍需注意的几点**：

```gdscript
# 1. 场景切换前强制断开所有 EventBus 连接（Godot 不会自动断）
func _exit_tree() -> void:
    for sig in _connected_signals:
        if sig.is_connected(_handler):
            sig.disconnect(_handler)
```

更省事的做法：用一个统一的连接辅助函数记录，退出时批量断开。

```gdscript
# core/signal_auto.gd
static func connect_auto(source: Node, sig: Signal, callable: Callable) -> void:
    sig.connect(callable)
    source.set_meta(&"auto_connections",
        source.get_meta(&"auto_connections", []) + [[sig, callable]])

static func disconnect_all(source: Node) -> void:
    for pair in source.get_meta(&"auto_connections", []):
        var s: Signal = pair[0]
        if s.is_connected(pair[1]):
            s.disconnect(pair[1])
    source.remove_meta(&"auto_connections")
```

```gdscript
# 2. 切场景时释放未被引用的资源
func _on_scene_changed() -> void:
    await get_tree().process_frame
    ResourceLoader.cleanup_invalid_resources()   # 谨慎使用，会清理所有无引用资源
```

```gdscript
# 3. 长时间运行时监控
func _on_low_memory() -> void:        # 监听 NOTIFICATION_APPLICATION_LOW_MEMORY（移动端）
    ObjectPool.shrink_all(0.5)        # 池子缩容一半
```

### 3.7 性能预算与测量方法

**目标配置**：Intel 集显 / 8GB RAM / 1920×1080

| 指标 | 目标值 | 危险值 | 测量方式 |
|---|---|---|---|
| 帧率 | 稳定 60 fps | < 50 fps | `Performance.TIME_FPS` |
| 帧脚本时间 | < 4 ms | > 8 ms | `Performance.TIME_PROCESS` |
| 物理时间 | < 2 ms | > 5 ms | `Performance.TIME_PHYSICS_PROCESS` |
| Draw call | < 120 | > 300 | `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME` |
| 2D 渲染对象 | < 400 | > 1000 | `Performance.RENDER_2D_ITEMS_IN_FRAME` |
| 常驻节点数 | < 800 | > 2000 | `Performance.OBJECT_NODE_COUNT` |
| 内存 | < 350 MB | > 600 MB | `Performance.MEMORY_STATIC` |
| 同屏上限 | 45 植物 + 80 僵尸 + 120 子弹 + 30 特效 | — | 压力测试场景 |

**压力测试场景**（建议今天就建）：

```gdscript
# scenes/dev/stress_test.tscn — 开发用，不打包
func _ready() -> void:
    var n: int = ProjectSettings.get("debug/stress/zombie_count", 80)
    for i in n:
        var z := ObjectPool.acquire(&"basic") as ZombieBase
        z.reset_for_spawn(i % 5)
        z.position.x = 1200 + (i / 5) * 60
        field.register_zombie(z)
    for i in 45:
        var p := ObjectPool.acquire(&"peashooter") as PlantBase
        field.register_plant(p, i % 5, i / 5)
```

**HUD 性能面板**（开发模式按 F3 切换）：

```gdscript
func _process(_d: float) -> void:
    if not visible: return
    var fps := Performance.get_monitor(Performance.TIME_FPS)
    var proc := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
    var phys := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
    var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
    var objs := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
    var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
    text = "FPS %d\n脚本 %.2fms\n物理 %.2fms\nDrawCall %d\n节点 %d\n内存 %.0fMB" % [
        fps, proc, phys, draws, objs, mem
    ]
```

**Headless 冒烟验证**（项目已有 `godot_headless_*.txt`，建议固化为脚本）：

```bash
# tools/smoke.sh
GODOT="D:/dev/godot/Godot_v4.7-stable_win64.exe"
PROJ="D:/workspace/Godot/pvz_rouge"

# 1. 纯解析检查：不跑游戏，只验证所有脚本/场景能被解析（最快）
"$GODOT" --headless --path "$PROJ" --check-only --quit > smoke_parse.txt 2>&1

# 2. 运行 6 秒后截图 + 退出
"$GODOT" --headless --path "$PROJ" --write-movie /dev/null --quit-after 360 \
  > smoke_run.txt 2>&1

# 3. 断言：stderr 中不得出现 ERROR / SCRIPT ERROR
grep -E "SCRIPT ERROR|ERROR:|Parse Error" smoke_run.txt && exit 1 || echo "[OK] 冒烟通过"
```

> 建议在 `.git/hooks/pre-commit` 里挂上第 1 步，避免把语法错误的代码提交进去——本项目 git 历史里有 3 个 commit 是 `fix: 修复场景解析错误`，说明这类问题反复出现过。

---

## 4. 美术素材：获取渠道与制作规范

### 4.1 【红线】版权合规 —— 请先读完这一节

**当前 `素材/` 目录与 `植物大战僵尸素材包.zip`（83MB）的内容，是 PopCap / Electronic Arts 商业游戏《植物大战僵尸》系列（含 PVZ2 国服版）的拆包资源，不是免费素材。**

证据（来自目录与文件命名）：

| 证据 | 说明 |
|---|---|
| `sounds/CrazyDave_Pitched_*.MP3` | "Crazy Dave"（疯狂戴夫）是 PopCap 注册商标角色 |
| `sounds/Egypt_GameStart.MP3` / `Egypt_HugeWave_B.MP3` / `Egypt_Lose.MP3` | PVZ2 埃及世界关卡 BGM/音效 |
| `scene/EgyptLeft.png` / `PirateLeft.png` / `AmericanTownLeft.png` | PVZ2 世界场景背景 |
| `plants_rect_icon/_0001_luobo.png`（萝卜）、`_0003_Zhusun.png`（竹笋）、`_0010_eggplant.png`（茄子）、`_0015_Litchi.png`（荔枝）、`_0017_lanmei.png`（蓝莓） | PVZ2 **中国特供**植物，明确来自国服客户端 |
| `plantscard/`、`plants_chip/`、`plants_round_icon/` 各 95~100 张 | PVZ2 卡牌图集，完整商业美术资产 |
| `adventureboss/adventure_chapters_boss_*.png` × 39 | PVZ2 章节 BOSS 立绘 |

**法律与平台风险**：

1. 这些资源受《著作权法》保护，PopCap/EA 从未授权二次分发；
2. **任何形式的公开发布都构成侵权**——包括 itch.io 上线、B 站/抖音演示视频、GitHub 公开仓库、参加 Game Jam 提交作品；
3. GitHub 收到 DMCA 后仓库会被封禁，itch.io 会直接下架；
4. 国内已有多个因使用拆包素材参展/参赛被取消资格的案例。

**建议处置（请尽快执行）**：

```bash
# 1. 立即加入 .gitignore（即使还没删，也不要进版本库）
echo "素材/" >> .gitignore
echo "植物大战僵尸素材包.zip" >> .gitignore
echo "*.zip" >> .gitignore

# 2. 如果之前已经 commit 过，从历史中彻底清除
git filter-repo --path 素材 --path "植物大战僵尸素材包.zip" --invert-paths

# 3. 将素材移出工作区，放到只读的参考目录（如 D:/_reference/pvz_ref/），仅本地学习用
```

> **合规用法**：仅作为**离线参考**（研究动画帧数、配色、构图、UI 布局），并**在作品最终发布前 100% 替换为自有或授权素材**。作为学习项目，可以在本地保留；一旦有公开发布计划，必须彻底替换。

**补充建议**：当前项目里 `PlantData` 用的是 PVZ1 的经典植物（豌豆射手/向日葵/坚果墙/樱桃炸弹/寒冰射手），而素材包是 **PVZ2 国服**植物（萝卜/竹笋/茄子/荔枝/蓝莓）——**两者根本对不上**。所以这个素材包即使不考虑版权，也无法直接用于当前项目。需要通过以下渠道重新获取。

### 4.2 自有素材获取渠道

#### A. 免费可商用（CC0 / 公共领域）—— 首选

| 来源 | 内容 | 协议 | 备注 |
|---|---|---|---|
| **Kenney.nl** | 塔防全套、UI 包、音效包、粒子 | **CC0（无限制）** | 质量极高且风格统一，塔防类首推 `Tower Defense Kit` |
| **OpenGameArt.org** | 海量 2D/3D/音频 | 逐个看（CC0/CC-BY/CC-BY-SA/GPL） | **必须逐个确认协议**，站内混有 GPL 资源会传染 |
| **LPC (Liberated Pixel Cup)** | 完整 RPG/策略美术规范 | CC-BY-SA 3.0 / CC0 | 有统一的 32×32 / 64×64 网格规范，适合自制扩展 |
| **itch.io（筛选 Free + CC0）** | 大量独立美术包 | 各异 | 用 `Price: Free` + `License: CC0` 双筛选 |
| **Freesound.org** | 音效（CC0/CC-BY 为主） | 逐个看 | 见第 5 节 |
| **Mixkit / Pixabay Audio** | 音效与 BGM | 自家免费商用协议 | 需保留下载凭证 |
| **Incompetech (Kevin MacLeod)** | BGM | CC-BY（需署名）或付费免署名 | 老牌，风格全 |

#### B. 付费（性价比高）

| 来源 | 特点 |
|---|---|
| **itch.io 付费包** | $5~50，独立作者，风格独特，大多允许商业使用 |
| **GameDev Market / Craftpix / Gfxassets** | 订阅或单买，塔防类资源多 |
| **Humble Bundle** | 定期有游戏美术 Bundle，$25 拿几千个资产 |
| **米画师 / 半次元约稿** | 国内约稿平台，单张立绘 ¥300~2000，可买断版权 |

#### C. 自制（长期最优解）

| 工具 | 用途 | 成本 |
|---|---|---|
| **Aseprite**（¥70）/ **LibreSprite**（免费）/ **Piskel**（网页免费） | 像素与逐帧动画 | 低 |
| **Krita**（免费）/ **Clip Studio Paint** | 高清立绘、UI | 低~中 |
| **Blender**（免费） | 3D 转 2D 序列帧（渲染 + 描边，效率极高） | 中 |
| **Inkscape**（免费） | 矢量 UI 与图标 | 低 |

> **给全栈开发者的实用建议**：你的强项是工程能力，不是美术。最经济的路径是 **Kenney CC0 素材打底 + Aseprite 自制关键帧动画 + 统一的 Shader 调色**（用一个全局 `CanvasModulate` 或后期 shader 统一色调），这样即使素材来源不同，视觉上也能形成统一风格。**统一的色调与光影，比单张素材的精美度更重要。**

#### D. AI 生成（谨慎）

可用于**概念参考**与**临时占位**，但：
- 商业发布前需确认所用模型的训练数据授权条款（各平台差异极大）；
- 风格一致性差，序列帧几乎无法用 AI 稳定生成；
- 建议只用于：UI 图标原型、背景概念图、临时占位图。

### 4.3 目录与命名规范

```
assets/
├── sprites/                        # 精灵（全部走图集）
│   ├── atlas/                      # 打包后的图集
│   │   ├── plants.png / plants.json
│   │   ├── zombies.png / zombies.json
│   │   ├── fx.png / fx.json
│   │   └── ui.png / ui.json
│   ├── source/                     # 未打包的源帧（不进游戏包，可 gitignore）
│   │   ├── plants/peashooter/{idle,attack,death}_0001.png
│   │   └── zombies/basic/{walk,eat,death}_0001.png
│   └── background/
│       ├── bg_lawn_day.png
│       └── bg_lawn_night.png
├── fonts/
│   ├── NotoSansSC-Regular.otf      # 中文字体（必须内嵌，见 4.8）
│   └── display_bold.ttf
├── audio/
│   ├── bgm/
│   ├── sfx/
│   ├── ui/
│   └── voice/
├── data/                           # 可用 CSV/JSON 编辑后导入 .tres
└── shaders/
    ├── hit_flash.gdshader
    └── outline.gdshader
```

**文件命名规则**（全小写 snake_case）：

```
{类别}_{对象}_{动作}_{序号}.{扩展名}

sprites/source/plants/plant_peashooter_attack_0001.png
sprites/source/zombies/zombie_basic_walk_0003.png
audio/sfx/sfx_plant_place_01.ogg
audio/bgm/bgm_battle_day_01.ogg
```

- 序号统一 4 位补零（`0001`），保证字典序 = 时间序
- 动作名固定词表：`idle / walk / attack / eat / death / spawn / hit`
- 禁止中文文件名、空格、大写（Git 跨平台、导出脚本都会出问题）
- 禁止版本号（`_v2_final_final.png`），用 Git 管版本

### 4.4 Godot 导入规范

**全局默认预设**（`Project → Project Settings → Import Defaults`）：

```ini
[importer_defaults]
texture=...

[params]                            # 2D 像素/卡通风格
compress/mode=1                     ; 1 = VRAM Compressed（桌面）；移动端用 2 (ETC2/ASTC)
compress/high_quality=false
compress/lossy_quality=0.7
mipmaps/generate=false              ; 2D 正交相机不缩放，关掉省 33% 显存
detect_3d=false
svg/scale=1.0
editor/scale_with_editor=false
process/fix_alpha_border=true       ; 消除缩放时的黑边
process/premult_alpha=false
detect_3d/compress_to=1
```

**按类型细分**：

| 类型 | Filter | Mipmap | 压缩 |
|---|---|---|---|
| 角色精灵（像素风） | Nearest | 关 | Lossless |
| 角色精灵（高清卡通） | Linear | 关 | VRAM Compressed |
| UI 元素（带圆角 alpha） | Linear | 关 | Lossless |
| 大背景（1280×720） | Linear | 关 | VRAM Compressed |
| 特效粒子 | Linear | 关 | Lossless |

**图集导入步骤**：

1. TexturePacker 导出 `atlas.png` + `atlas.json`（格式选 **Godot 3.x/4.x Atlas** 或 JSON Hash）
2. Godot 里对 `atlas.png` 设置 Import：`Type = Texture2D`，勾选 `TextureAtlas`
3. 或更简单：用 Godot 内置的 **`SpriteFrames`** 资源，直接把散帧拖进去，引擎自动管理（帧数少时最省事）

```gdscript
# 从图集创建 SpriteFrames（脚本方式，适合帧数多的角色）
static func build_frames(atlas: Texture2D, region: Rect2, cols: int, rows: int, fps: float) -> SpriteFrames:
    var sf := SpriteFrames.new()
    sf.add_animation("default")
    sf.set_animation_speed("default", fps)
    sf.set_animation_loop("default", true)
    var fw := region.size.x / cols
    var fh := region.size.y / rows
    for r in rows:
        for c in cols:
            var t := AtlasTexture.new()
            t.atlas = atlas
            t.region = Rect2(region.position + Vector2(c * fw, r * fh), Vector2(fw, fh))
            sf.add_frame("default", t)
    return sf
```

### 4.5 动画制作规范

**帧率标准**（按动作类型差异化，这是专业与业余的分水岭）：

| 动作 | 帧率 | 帧数 | 说明 |
|---|---|---|---|
| 待机 idle | 8 fps | 4~8 | 慢，省资源，呼吸感 |
| 行走 walk | 12 fps | 6~8 | 循环，首尾帧要能接上 |
| 攻击 attack | 12 fps | 4~6 | 关键帧前置（蓄力短、出手快） |
| 啃食 eat | 8 fps | 4 | 循环 |
| 死亡 death | 10 fps | 6~8 | 不循环，`animation_finished` 后回收 |
| 生产 produce | 8 fps | 4 | 向日葵抬头产阳光 |

**制作规范**：

1. **画布尺寸统一**：角色统一 `128×128 px`（含 16px 边距），实际有效区 96×96
2. **锚点统一在脚底中心**：`Sprite2D.offset = Vector2(0, -64)`（画布中心到下边缘），这样按 row 摆放时自动对齐地面
3. **朝向规范**：全部朝右绘制，朝左用 `flip_h = true`（僵尸朝左走 → 实际应绘制朝左，或绘制朝右 + flip）
4. **动作衔接**：idle 与 attack 的第一帧必须姿态一致，否则切换时会"跳帧"
5. **打击帧标记**：攻击动画中明确标出「判定帧」（通常在动作第 2~3 帧），代码里用 `AnimatedSprite2D` 的 `frame_changed` 或 `AnimationPlayer` 的 `method_call` 轨道触发伤害判定，而不是动画播完再判定（后者手感延迟明显）

```gdscript
# 动画事件驱动伤害（推荐做法）
func _on_anim_frame_changed() -> void:
    if _sprite.animation == &"attack" and _sprite.frame == ATTACK_HIT_FRAME:
        _fire()      # 在视觉出手的那一帧开火，而不是计时器到点
```

**性能约束**：

- 单个角色总帧数 ≤ 40 帧（含所有动作）
- 图集单张 ≤ 2048×2048
- 每个角色一个 `SpriteFrames` 资源，用 `AnimatedSprite2D` 播放

### 4.6 分辨率与多分辨率适配

**基准分辨率**：`1280 × 720`（当前设置，保持不变）

适配策略（已在 3.1 配置）：

```ini
window/stretch/mode="canvas_items"
window/stretch/aspect="keep"        # 保持比例，黑边填充
```

**UI 布局规范**：

- HUD 元素用 `Control` + 锚点（`Anchor Preset`），**不要写死像素坐标**
- 顶部阳光栏：`Top Wide`，`offset_top=0, offset_bottom=64`
- 植物卡片栏：`Top Left` + `HBoxContainer`，自动排布
- 暂停/设置按钮：`Top Right`
- 所有字体用 `Theme` 统一管理，不要在单个 Label 上覆盖

**安全区**：UI 关键元素距屏幕边缘 ≥ 32px，避免电视/投影裁切。

### 4.7 UI 与中文字体（易被忽略的坑）

**当前 `assets/fonts/` 是空的**，项目全用默认字体 + 中文 Label。这会导致：

1. 导出的 Windows 版本在不同机器上中文显示不一致（依赖系统字体）；
2. 部分系统（精简版 Win / 非中文系统）直接显示豆腐块 `□□□`；
3. 无法做字体描边、渐变等效果。

**修复**：

```ini
; 1. 下载思源黑体 Noto Sans SC（SIL Open Font License，可商用）
;    https://fonts.google.com/noto/specimen/Noto+Sans+SC
; 2. 子集化（中文字体 8~16MB，必须裁剪）
;    pyftsubset NotoSansSC-Regular.otf --text-file=chars.txt --flavor=woff2
```

`chars.txt` 内容 = 项目里出现的所有中文（可以用脚本从 `.gd` / `.tres` / `.tscn` 中提取）：

```python
# tools/extract_chars.py
import re, pathlib, sys
sys.stdout.reconfigure(encoding='utf-8')
chars = set()
for p in pathlib.Path('.').rglob('*'):
    if p.suffix in ('.gd', '.tres', '.tscn', '.md') and '.godot' not in str(p):
        chars |= set(re.findall(r'[\u4e00-\u9fff]', p.read_text(encoding='utf-8', errors='ignore')))
pathlib.Path('tools/chars.txt').write_text(''.join(sorted(chars)), encoding='utf-8')
print(f"提取 {len(chars)} 个汉字")
```

生成 `.fontdata`（Godot 4 用 `FontFile` 资源导入 OTF/TTF），在 `Project Settings → GUI → Theme → Default Font` 中指定。

**字体效果**（提升可读性，塔防游戏数字要清晰）：

```
阳光数字：字号 28，描边 2px 深色，颜色 #FFD700
波次提示：字号 32，描边 3px，颜色 #FFFFFF
伤害飘字：字号 20 → 24（暴击），描边 2px
```

---

## 5. 音频：获取渠道与制作规范

### 5.1 版权现状与处置

`素材/sounds/` 下 34 个 MP3（CrazyDave 语音、Egypt 系列 BGM/音效）**同样是 PVZ2 拆包资源**，处置方式同 4.1。

### 5.2 音频获取渠道

| 来源 | 内容 | 协议 | 推荐度 |
|---|---|---|---|
| **Freesound.org** | 数十万音效 | CC0 / CC-BY / Sampling+（逐个确认） | ★★★★★ |
| **Kenney Audio Packs** | UI/冲击/爆炸等成套音效 | **CC0** | ★★★★★ 与美术风格配套 |
| **Mixkit.co** | 音效 + BGM | 免费商用（禁转售） | ★★★★☆ |
| **Pixabay Audio** | 音效 + BGM | Pixabay 协议（可商用） | ★★★★☆ |
| **Incompetech** | BGM | CC-BY（需署名） | ★★★★☆ |
| **OpenGameArt (Audio)** | BGM/SFX | 各异 | ★★★☆☆ |
| **自制（Audacity + 录音）** | 拟音 | 完全自有 | ★★★★☆ 僵尸咀嚼声用芹菜折断录制即可 |

> **拟音技巧**（成本最低且效果最好）：
> - 植物种植声 → 手拍湿泥土
> - 僵尸啃食 → 折断芹菜 + 湿毛巾揉搓
> - 豌豆发射 → 弹舌 / 弹簧玩具
> - 爆炸 → 气球爆 + 低频合成叠加
> - 阳光收集 → 短促上行琶音（合成器 3 个音符即可）

### 5.3 音频总线架构

```gdscript
# core/audio_service.gd (Autoload)
extends Node

enum Bus { MASTER, BGM, SFX, UI, VOICE }

const BUS_NAMES := ["Master", "BGM", "SFX", "UI", "Voice"]

# 在 Project Settings 中手动创建这些总线（audio/bus/default_bus_layout.tres）
# Master
#   ├─ BGM     (-8 dB)
#   ├─ SFX     (-3 dB)
#   ├─ UI      (-6 dB)
#   └─ Voice   (-4 dB)
```

**总线设计要点**：

| 总线 | 音量 | 用途 | 特效 |
|---|---|---|---|
| Master | 0 dB | 总控（设置界面主音量） | Compressor（防止叠加爆音） |
| BGM | −8 dB | 背景音乐 | 无（BGM 不压缩，保动态） |
| SFX | −3 dB | 战斗音效 | Compressor（同屏 50 个僵尸时必挂） |
| UI | −6 dB | 按钮、卡片、菜单 | 无 |
| Voice | −4 dB | 角色语音（疯狂戴夫风格旁白） | 无 |

**给 SFX 总线挂压缩器是必须的**——同屏 80 个僵尸同时受击，不压缩会直接削波爆音：

```
AudioEffectCompressor
  threshold: -12 dB
  ratio: 4.0
  attack: 20 ms
  release: 250 ms
  gain: 0 dB
```

### 5.4 格式与导入规范

| 类型 | 格式 | 采样率 | 位深 | 说明 |
|---|---|---|---|---|
| BGM | **OGG Vorbis**（Q6） | 44.1 kHz | 16-bit 立体声 | **不要用 MP3**（Godot 的 MP3 循环点支持差，且解码开销高） |
| 短音效（< 0.5s） | **WAV** (IMA-ADPCM) | 44.1 kHz | 16-bit 单声道 | 零解码延迟，适合高频触发 |
| 长音效（> 0.5s） | OGG Vorbis (Q5) | 44.1 kHz | 16-bit 单声道 | 省体积 |
| 语音 | OGG Vorbis (Q4) | 32 kHz | 16-bit 单声道 | 语音不需要高采样率 |

**响度标准**：

```
BGM       : -16 ~ -20 LUFS（背景，不能盖过音效）
SFX       : 峰值 -6 dBFS（留出叠加余量）
UI        : 峰值 -10 dBFS
语音       : -16 LUFS
```

**批量转换脚本**（ffmpeg）：

```bash
# tools/convert_audio.sh
# BGM: 转 OGG，44.1kHz，Q6
for f in source/bgm/*.{mp3,wav,flac}; do
  [ -e "$f" ] || continue
  ffmpeg -i "$f" -c:a libvorbis -qscale:a 6 -ar 44100 -ac 2 \
         "assets/audio/bgm/$(basename "${f%.*}").ogg"
done

# SFX < 0.5s: 转 WAV IMA-ADPCM 单声道
for f in source/sfx/*.wav; do
  dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$f")
  if (( $(echo "$dur < 0.5" | bc -l) )); then
    ffmpeg -i "$f" -c:a adpcm_ima_wav -ar 44100 -ac 1 \
           "assets/audio/sfx/$(basename "${f%.*}").wav"
  else
    ffmpeg -i "$f" -c:a libvorbis -qscale:a 5 -ar 44100 -ac 1 \
           "assets/audio/sfx/$(basename "${f%.*}").ogg"
  fi
done

# 统一响度（需要 ffmpeg 带 loudnorm）
ffmpeg -i "$f" -af loudnorm=I=-16:TP=-1.5:LRA=11 -ar 44100 "out.ogg"
```

**Godot 导入设置**：

```
BGM  (*.ogg): loop=true, loop_offset=0, 点击 "Detect Loop" 自动找循环点
SFX  (*.wav): loop=false
SFX  (*.ogg): loop=false
```

> **循环点是关键**：BGM 循环时若有咔哒声，99% 是因为循环点不在波形的零交叉点。用 Audacity 的 `Effect → Special → Trim/Crop to Loop` 或 ffmpeg 的 `-af aloop` 检查。

### 5.5 播放池与并发控制

**问题**：Godot 中一个 `AudioStreamPlayer` 同时只能播一个流。同帧 30 个豌豆同时命中 → 需要 30 个播放器，或者去重。

```gdscript
# core/audio_service.gd
extends Node

const POOL_SIZE := 16                    # SFX 播放器池大小
const DEDUPE_WINDOW := 0.045             # 同音效去重窗口（秒）

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _last_play_time: Dictionary = {}     # StringName -> 上次播放时间(ms)
var _variants: Dictionary = {}           # StringName -> Array[AudioStream]

var _bgm_player: AudioStreamPlayer
var _bgm_target: AudioStream = null

func _ready() -> void:
    for i in POOL_SIZE:
        var p := AudioStreamPlayer.new()
        p.bus = &"SFX"
        add_child(p)
        _sfx_players.append(p)
    _bgm_player = AudioStreamPlayer.new()
    _bgm_player.bus = &"BGM"
    add_child(_bgm_player)

## 播放音效（自动去重 + 变体随机）
func play_sfx(id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
    var now := Time.get_ticks_msec()
    if now - int(_last_play_time.get(id, 0)) < DEDUPE_WINDOW * 1000.0:
        return                            # 同帧/极短时间内重复触发，丢弃
    _last_play_time[id] = now

    var stream := _pick_variant(id)
    if stream == null:
        return

    var p := _sfx_players[_sfx_cursor]
    _sfx_cursor = (_sfx_cursor + 1) % POOL_SIZE
    p.stream = stream
    p.volume_db = volume_db
    p.pitch_scale = pitch
    p.play()

## 变体随机（避免同音效连续播放的机械感）
func _pick_variant(id: StringName) -> AudioStream:
    var list: Array = _variants.get(id, [])
    if list.is_empty():
        push_warning("[AudioService] 未注册音效: %s" % id)
        return null
    if list.size() == 1:
        return list[0]
    var idx := randi() % list.size()
    if idx == _last_variant_idx.get(id, -1):
        idx = (idx + 1) % list.size()      # 不重复上一个
    _last_variant_idx[id] = idx
    return list[idx]

## BGM 交叉淡入淡出
func play_bgm(stream: AudioStream, fade: float = 1.2) -> void:
    if _bgm_player.stream == stream and _bgm_player.playing:
        return
    var tw := create_tween()
    if _bgm_player.playing:
        tw.tween_property(_bgm_player, "volume_db", -40.0, fade * 0.5)
    tw.tween_callback(func():
        _bgm_player.stream = stream
        _bgm_player.volume_db = -40.0
        _bgm_player.play()
    )
    tw.tween_property(_bgm_player, "volume_db", 0.0, fade * 0.5)
```

**音效清单**（本项目最小可用集，约 25 个）：

| ID | 场景 | 变体数 | 优先级 |
|---|---|---|---|
| `sfx_plant_place` | 种下植物 | 2 | 高 |
| `sfx_plant_shovel` | 铲除植物 | 1 | 中 |
| `sfx_pea_shoot` | 豌豆发射 | 3 | 高 |
| `sfx_pea_hit` | 豌豆命中 | 3 | 高 |
| `sfx_ice_hit` | 冰豌豆命中 | 2 | 中 |
| `sfx_sun_produce` | 阳光产出 | 1 | 高 |
| `sfx_sun_collect` | 阳光收集 | 2 | 高 |
| `sfx_zombie_chomp` | 僵尸啃食 | 4 | 高 |
| `sfx_zombie_groan` | 僵尸呻吟（随机低频） | 5 | 中 |
| `sfx_zombie_death` | 僵尸死亡 | 3 | 高 |
| `sfx_armor_break` | 护甲破碎 | 2 | 中 |
| `sfx_explosion` | 樱桃炸弹 | 2 | 高 |
| `sfx_wave_start` | 波次开始警报 | 1 | 高 |
| `sfx_huge_wave` | 大波次警报 | 1 | 高 |
| `sfx_card_select` | 选中卡片 | 1 | 中 |
| `sfx_ui_click` | UI 点击 | 1 | 高 |
| `sfx_ui_hover` | UI 悬停 | 1 | 低 |
| `sfx_error` | 阳光不足/不可放置 | 1 | 高 |
| `sfx_reward_pick` | 选择强化 | 1 | 中 |
| `sfx_level_clear` | 关卡完成 | 1 | 中 |
| `sfx_game_over` | 失败 | 1 | 中 |
| `bgm_battle_day` | 白天战斗 BGM | — | 高 |
| `bgm_battle_night` | 夜晚战斗 BGM | — | 中 |
| `bgm_boss` | BOSS 战 BGM | — | 中 |
| `bgm_menu` | 主菜单 BGM | — | 中 |

### 5.6 3D 音效（可选增强）

Godot 的 `AudioStreamPlayer2D` 支持按屏幕位置做声像与衰减。**建议只给 BGM 用普通 `AudioStreamPlayer`，给战斗音效用 `AudioStreamPlayer2D`**：

```gdscript
# 僵尸呻吟用 2D 播放器，玩家能通过声音判断哪一路有压力
const MAX_DISTANCE := 1400.0
const PANNING_STRENGTH := 0.8

func play_positional(id: StringName, world_pos: Vector2) -> void:
    var p := AudioStreamPlayer2D.new()
    p.bus = &"SFX"
    p.position = world_pos
    p.max_distance = MAX_DISTANCE
    p.panning_strength = PANNING_STRENGTH
    p.attenuation = 1.4
    add_child(p)
    p.stream = _pick_variant(id)
    p.play()
    p.finished.connect(p.queue_free)      # 播完自动释放
```

> ⚠️ `AudioStreamPlayer2D` 需要 `AudioListener2D`（默认是相机）。同屏大量 2D 播放器会有开销，建议**只对低频事件使用**（僵尸呻吟、爆炸），高频事件（豌豆命中）用普通池化播放。

---

## 6. 工程化与团队协作

### 6.1 Git 与仓库体积

**当前问题**：

```gitignore
# 缺失项：
素材/                          ← 878 张图 + 版权风险
植物大战僵尸素材包.zip          ← 83 MB
assets/sprites/source/         ← 源帧不该进包
*.mp4                          ← story_board.mp4
```

**补充后的 `.gitignore`**：

```gitignore
# Godot
.godot/
*.import
.import/
export_presets.cfg
export/
*.tmp
*.translation

# —— 素材（版权 + 体积）——
素材/
*.zip
*.rar
*.7z
*.mp4
assets/sprites/source/
assets/audio/source/
!assets/audio/*.ogg
!assets/audio/*.wav

# —— 临时/参考 ——
_reference/
reference/
docs/_draft/

# 其余保持原样
```

**大文件处理**：若确实需要把二进制素材入库（不推荐），用 Git LFS：

```bash
git lfs install
git lfs track "*.png" "*.ogg" "*.wav" "*.otf"
git add .gitattributes
```

> 但对这个项目，**更好的做法是素材完全不入库**：用 `assets/README.md` 记录素材来源 URL + 协议 + 下载脚本，让每个人自己拉。仓库只有代码与配置，clone 5 秒完成。

### 6.2 GDScript 代码规范

项目现有注释质量很高（中文文档注释、使用示例、参数说明），这块保持即可。补充几条：

| 规则 | 说明 | 示例 |
|---|---|---|
| **强制静态类型** | 所有变量、参数、返回值都标注类型 | `var hp: float = 100.0` / `func f(x: int) -> bool:` |
| **常量用 `const`** | 魔数一律提取为具名常量 | `const EAT_OFFSET_X := 28.0` |
| **枚举用 `enum`** | 状态/类型不要用字符串或 int | `enum ZState { WALK, EAT, DYING }` |
| **信号名用过去式/意图式** | 事实用过去式，请求用 `_requested` | `plant_placed` / `plant_place_requested` |
| **私有成员下划线前缀** | 内部实现细节 | `var _scan_timer: float` |
| **Autoload 全大写驼峰** | 与类名区分 | `EventBus` / `DataRegistry` |
| **禁止 `get_parent()` 跨层** | 用依赖注入 | 见 1.2 |
| **禁止修改 Resource 运行时** | 见 1.5 | — |
| **`_physics_process` 做移动** | `_process` 只做表现 | 见 3.4 |
| **每个 `queue_free` 前先注销** | 保证索引一致性 | 见 2.1 |

**推荐开启 GDScript 警告为错误**：

```ini
[debug]
gdscript/warnings/enable=true
gdscript/warnings/untyped_declaration=1        ; 1 = error
gdscript/warnings/unsafe_property_access=1
gdscript/warnings/unsafe_method_access=1
gdscript/warnings/unsafe_cast=1
gdscript/warnings/integer_division=1
gdscript/warnings/narrowing_conversion=1
```

> 这几个开关会在编译期拦住大量隐性 bug。项目 git 历史里有 `fix: 修复 GDScript 类型推断与未声明变量编译错误`，说明这类问题已经发生过——把警告级别调高，让引擎替你做代码审查。

### 6.3 自动化验证

**建议建立 3 层验证**：

```bash
# tools/check.sh — 提交前跑
#!/usr/bin/env bash
set -euo pipefail
GODOT="D:/dev/godot/Godot_v4.7-stable_win64.exe"
PROJ="D:/workspace/Godot/pvz_rouge"
cd "$PROJ"

echo "[1/3] 脚本与场景解析检查..."
"$GODOT" --headless --path . --check-only --quit 2>&1 | tee /tmp/parse.txt
if grep -qE "SCRIPT ERROR|Parse Error|ERROR:" /tmp/parse.txt; then
    echo "[FAIL] 存在解析错误"; exit 1
fi

echo "[2/3] 数据完整性检查（自定义校验脚本）..."
"$GODOT" --headless --path . --script res://tools/validate_data.gd 2>&1 | tee /tmp/data.txt
grep -q "FAIL" /tmp/data.txt && { echo "[FAIL] 数据校验未通过"; exit 1; }

echo "[3/3] 运行时冒烟（跑 8 秒）..."
"$GODOT" --headless --path . --quit-after 480 2>&1 | tee /tmp/run.txt
if grep -qE "SCRIPT ERROR|ERROR:" /tmp/run.txt; then
    echo "[FAIL] 运行时报错"; exit 1
fi

echo "[OK] 全部通过"
```

```gdscript
# tools/validate_data.gd — 数据校验（--script 模式）
extends SceneTree

func _initialize() -> void:
    var errors: Array[String] = []

    # 1. 每个 plant_id 必须有对应场景
    for id in DataRegistry.get_all_plant_ids():
        var path := "res://scenes/plants/%s.tscn" % id
        if not ResourceLoader.exists(path):
            errors.append("植物 %s 缺少场景: %s" % [id, path])

    # 2. 每个 zombie_id 必须有对应场景
    for id in DataRegistry.get_all_zombie_ids():
        var path := "res://scenes/zombies/%s.tscn" % id
        if not ResourceLoader.exists(path):
            errors.append("僵尸 %s 缺少场景: %s" % [id, path])

    # 3. 攻击型植物必须配置子弹场景
    for id in DataRegistry.get_all_plant_ids():
        var pd := DataRegistry.get_plant(id)
        if pd.plant_type == "attacker" and pd.projectile_scene.is_empty():
            errors.append("攻击型植物 %s 未配置 projectile_scene" % id)

    # 4. 数值合理性
    for id in DataRegistry.get_all_plant_ids():
        var pd := DataRegistry.get_plant(id)
        if pd.sun_cost <= 0:
            errors.append("植物 %s 的 sun_cost 非法: %d" % [id, pd.sun_cost])
        if pd.max_health <= 0.0:
            errors.append("植物 %s 的 max_health 非法" % id)

    # 5. 强化项引用的植物必须存在
    for uid in DataRegistry.get_all_upgrade_ids():
        var up := DataRegistry.get_upgrade(uid)
        if up.target_plant != "all" and DataRegistry.get_plant(up.target_plant) == null:
            errors.append("强化 %s 引用了不存在的植物: %s" % [uid, up.target_plant])

    if errors.is_empty():
        print("[OK] 数据校验通过")
    else:
        for e in errors:
            print("[FAIL] " + e)

    quit(0 if errors.is_empty() else 1)
```

> 这类校验脚本非常适合你的场景：数据驱动的项目，90% 的低级 bug 是"加了 .tres 忘了建 .tscn"或"填错了字段"。让机器每天检查一遍，比人肉试玩可靠。

### 6.4 里程碑路线图

| 里程碑 | 目标 | 关键交付 | 预估 |
|---|---|---|---|
| **M0 可玩闭环** | 修完所有 P0/P1 | 僵尸会啃食、植物死亡释放格子、波次正确、经济正确、场景正确切换 | 3~5 天 |
| **M1 完整一局** | 能从主菜单打到 BOSS 并回主菜单 | 地图选路 / 奖励系统 / 存档 / 结算界面 / 失败重开 | 5~8 天 |
| **M2 性能达标** | 压力测试场景 60fps | 对象池 / 行索引 / 碰撞分层 / 图集 / 渲染后端 / 性能面板 | 3~5 天 |
| **M3 素材替换** | 100% 自有或授权素材 | 美术图集（5 植物 4 僵尸全套动画）/ 25 个音效 / 3 首 BGM / 中文字体 | 10~20 天（取决于自制还是采购） |
| **M4 内容扩展** | 15 植物 / 8 僵尸 / 3 环境 / 1 BOSS | 内容生产 + 平衡性调优 | 持续 |

**建议 M0 与 M2 并行推进**：行索引与对象池的改造会触及所有实体脚本，与其先写完 M1 再重构，不如在 M0 阶段就把数据结构定好，一次改到位。

---

## 附录 A：修复 CheckList

### P0 —— 可玩性（必做）

- [ ] **A1** 删除 `plant_base.gd` / `zombie_base.gd` 中的 `_get_grid_manager()` 遍历查找，改为 `GridManager` 注入 `field` 引用
- [ ] **A2** 建立 `Plants` / `Zombies` / `Projectiles` / `Pickups` / `FX` 五个容器节点，实体按类型挂载
- [ ] **A3** 拆分 `EventBus.plant_placed` 为 `plant_place_requested` / `plant_placed` / `plant_place_rejected`
- [ ] **A4** 新增 `WaveDirector`，`wave_index` 独立计数，删除 `LevelManager.current_wave_index()` 的错误实现
- [ ] **A5** 修正 `all_waves_spawned` 语义：仅最后一波投放完毕才置位
- [ ] **A6** 僵尸/植物 `_physics_process` 替代 `_process`

### P1 —— 正确性

- [ ] **B1** `zombie_data.is_armored` 改为实例变量 `armor_broken`
- [ ] **B2** 向日葵删除 `EventBus.sun_collected.emit()`，阳光只在 `Sun.collect()` 结算
- [ ] **B3** 引入 `StatModifier`（flat/inc/more），修复 `sun_cost` 乘法 bug
- [ ] **B4** 删除 `upgrade_system.gd`；`difficulty_scaler.gd` 改造或删除
- [ ] **B5** 删除 `DataRegistry` 的解锁相关字段，统一到 `RunData.unlocked_plants`
- [ ] **B6** 新增 `SceneRouter` Autoload，用 `change_scene_to_file` 替换 `root.add_child()`
- [ ] **B7** 实现环境效果（low_sun / night / graves）或删除空壳代码
- [ ] **B8** 补充 `resources/upgrades/` 下的强化项 `.tres`（当前为 0 个）

### P2 —— 性能

- [ ] **C1** 建立 `_zombies_by_row` / `_plants_by_row` 行索引，替换 `get_nodes_in_group`
- [ ] **C2** 子弹改为扫掠检测，取消 `Area2D`
- [ ] **C3** 所有只需点击的 Area2D 设 `collision_mask = 0` + `monitoring = false`
- [ ] **C4** 实现 `ObjectPool`，僵尸/子弹/阳光/特效全部池化 + 预热
- [ ] **C5** 渲染后端改 `gl_compatibility`，删除 Jolt 物理配置
- [ ] **C6** 配置 2D 物理层命名（`layer_names/2d_physics`）
- [ ] **C7** 植物索敌降频到 10Hz，无目标时关闭 `_process`
- [ ] **C8** 素材打包为图集（≤ 4 张 2048²）
- [ ] **C9** 建立压力测试场景 + HUD 性能面板
- [ ] **C10** 建立 `tools/check.sh` 三层自动化验证

### P3 —— 工程与合规

- [ ] **D1** `.gitignore` 补充 `素材/` `*.zip` `*.mp4` `assets/sprites/source/`
- [ ] **D2** 若已提交过版权素材，用 `git filter-repo` 清除历史
- [ ] **D3** 内嵌中文字体（子集化 Noto Sans SC），配置到 Theme
- [ ] **D4** `RunData` 加入确定性随机（3 个独立 RNG + 种子可复现）
- [ ] **D5** 实现 `SaveService`（Meta 存档 + Run 存档，带 version 字段）
- [ ] **D6** 实现 `AudioService`（总线 + 播放池 + 去重 + 变体）
- [ ] **D7** 补充打击感（命中停顿 / 屏幕震动 / 受击闪白 / 飘字 / 粒子）
- [ ] **D8** `project.godot` 提高 GDScript 警告级别为 error

---

## 附录 B：可直接落地的代码补丁

### B.1 `project.godot` 修改片段

```ini
[application]
config/name="PVZ_Roguelike"
run/main_scene="res://scenes/main_menu.tscn"
config/features=PackedStringArray("4.7", "GL Compatibility")
config/icon="res://icon.svg"
run/max_fps=60

[autoload]
EventBus="*res://scripts/core/event_bus.gd"
DataRegistry="*res://scripts/core/data_registry.gd"
RunData="*res://scripts/roguelike/run_data.gd"
SceneRouter="*res://scripts/core/scene_router.gd"
AudioService="*res://scripts/core/audio_service.gd"
ObjectPool="*res://scripts/core/object_pool.gd"

[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="keep"
window/vsync/vsync_mode=1

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/canvas_textures/default_texture_filter=1
2d/snap/snap_2d_transforms_to_pixel=true
2d/snap/snap_2d_vertices_to_pixel=true
anti_aliasing/quality/msaa_2d=0

[layer_names]
2d_physics/layer_1="GridCell"
2d_physics/layer_2="Plant"
2d_physics/layer_3="Zombie"
2d_physics/layer_4="Pickup"

[debug]
gdscript/warnings/enable=true
gdscript/warnings/untyped_declaration=1
gdscript/warnings/unsafe_property_access=1
gdscript/warnings/unsafe_method_access=1
```

### B.2 `GridManager` 核心接口（修复版）

```gdscript
# scripts/grid/grid_manager.gd
extends Node2D
class_name GridManager

const ROWS: int = 5
const COLS: int = 9
const CELL_SIZE: Vector2 = Vector2(100.0, 100.0)
const GRID_START_X: float = 160.0
const GRID_START_Y: float = 120.0
const HOUSE_LINE_X: float = 40.0

signal plant_registered(plant: PlantBase, row: int, col: int)
signal plant_unregistered(plant: PlantBase, row: int, col: int)
signal zombie_registered(z: ZombieBase)
signal zombie_unregistered(z: ZombieBase)

var cells: Array[Cell] = []
var _zombies_by_row: Array = []
var _plants_by_row: Array = []

@onready var _plants_root: Node2D = $Plants
@onready var _zombies_root: Node2D = $"../Zombies"

func _ready() -> void:
    _zombies_by_row.resize(ROWS)
    _plants_by_row.resize(ROWS)
    for r in ROWS:
        _zombies_by_row[r] = []
        _plants_by_row[r] = []
    _create_cells()

# ---------- 坐标 ----------
func grid_to_world(row: int, col: int) -> Vector2:
    return Vector2(
        GRID_START_X + col * CELL_SIZE.x + CELL_SIZE.x * 0.5,
        GRID_START_Y + row * CELL_SIZE.y + CELL_SIZE.y * 0.5)

func world_x_to_col(x: float) -> int:
    var c := int((x - GRID_START_X) / CELL_SIZE.x)
    return c if (c >= 0 and c < COLS) else -1

func world_to_grid(world_pos: Vector2) -> Vector2i:
    return Vector2i(
        clampi(world_x_to_col(world_pos.x), 0, COLS - 1),
        clampi(int((world_pos.y - GRID_START_Y) / CELL_SIZE.y), 0, ROWS - 1))

# ---------- 植物 ----------
func can_place_at(row: int, col: int) -> bool:
    var cell := get_cell(row, col)
    return cell != null and cell.can_place_plant()

func register_plant(plant: PlantBase, row: int, col: int) -> bool:
    var cell := get_cell(row, col)
    if cell == null or not cell.can_place_plant():
        return false
    cell.current_plant = plant
    cell.is_occupied = true
    plant.grid_pos = Vector2i(col, row)
    plant.field = self                        # ★ 依赖注入
    plant.position = grid_to_world(row, col)
    plant.z_index = row * 10                  # ★ 行排序
    if plant.get_parent() != _plants_root:
        _plants_root.add_child(plant)
    _plants_by_row[row].append(plant)
    plant_registered.emit(plant, row, col)
    return true

func unregister_plant(plant: PlantBase) -> void:
    var row: int = plant.grid_pos.y
    var col: int = plant.grid_pos.x
    var cell := get_cell(row, col)
    if cell != null and cell.current_plant == plant:
        cell.current_plant = null
        cell.is_occupied = false
    _plants_by_row[row].erase(plant)
    plant_unregistered.emit(plant, row, col)

func get_plant_at(row: int, col: int) -> PlantBase:
    var cell := get_cell(row, col)
    if cell != null and cell.is_occupied:
        var p := cell.current_plant as PlantBase
        if is_instance_valid(p) and p.is_active:
            return p
    return null

# ---------- 僵尸 ----------
func register_zombie(z: ZombieBase) -> void:
    z.field = self                            # ★ 依赖注入
    z.z_index = row_to_z_index(z.row) + 1
    if z.get_parent() != _zombies_root:
        _zombies_root.add_child(z)
    _zombies_by_row[z.row].append(z)
    zombie_registered.emit(z)

func unregister_zombie(z: ZombieBase) -> void:
    _zombies_by_row[z.row].erase(z)
    zombie_unregistered.emit(z)

func has_zombie_ahead(row: int, min_x: float) -> bool:
    if row < 0 or row >= ROWS:
        return false
    for z in _zombies_by_row[row]:
        if is_instance_valid(z) and z.is_active and z.hit_center_x() > min_x:
            return true
    return false

func first_zombie_in_range(row: int, from_x: float, to_x: float) -> ZombieBase:
    if row < 0 or row >= ROWS:
        return null
    var best: ZombieBase = null
    for z in _zombies_by_row[row]:
        if not is_instance_valid(z) or not z.is_active:
            continue
        var hx := z.hit_center_x()
        if hx >= from_x and hx <= to_x:
            if best == null or hx < best.hit_center_x():
                best = z
    return best

func alive_zombie_count() -> int:
    var n := 0
    for r in ROWS:
        for z in _zombies_by_row[r]:
            if is_instance_valid(z) and z.is_active:
                n += 1
    return n

static func row_to_z_index(row: int) -> int:
    return row * 10

func get_cell(row: int, col: int) -> Cell:
    if row < 0 or row >= ROWS or col < 0 or col >= COLS:
        return null
    return cells[row * COLS + col]

func _create_cells() -> void:
    var cell_scene: PackedScene = preload("res://scenes/grid/cell.tscn")
    cells.resize(ROWS * COLS)
    for r in ROWS:
        for c in COLS:
            var cell := cell_scene.instantiate() as Cell
            cell.position = grid_to_world(r, c)
            cell.set_grid_position(Vector2i(c, r))
            cell.name = "Cell_%d_%d" % [r, c]
            cell.collision_layer = 1
            cell.collision_mask = 0            # ★ 不参与物理检测
            cell.monitoring = false
            cell.input_pickable = true
            add_child(cell)
            cells[r * COLS + c] = cell
```

### B.3 中文字体提取脚本

```python
# tools/extract_chars.py
# 用法: python tools/extract_chars.py
import re, pathlib, sys
sys.stdout.reconfigure(encoding='utf-8')

root = pathlib.Path(__file__).resolve().parent.parent
chars = set()
skip_dirs = {'.godot', '.git', '素材', 'assets', '.trae'}

for p in root.rglob('*'):
    if not p.is_file():
        continue
    if any(part in skip_dirs for part in p.parts):
        continue
    if p.suffix not in ('.gd', '.tres', '.tscn', '.json', '.cfg'):
        continue
    try:
        text = p.read_text(encoding='utf-8', errors='ignore')
    except Exception:
        continue
    chars |= set(re.findall(r'[\u4e00-\u9fff\u3000-\u303f\uff00-\uffef]', text))

# 补上常用标点与数字
chars |= set('0123456789+-×÷%：，。！？、（）「」【】《》…—')

out = root / 'tools' / 'chars.txt'
out.write_text(''.join(sorted(chars)), encoding='utf-8')
print(f'[OK] 提取 {len(chars)} 个字符 -> {out}')
```

后续：

```bash
pyftsubset NotoSansSC-Regular.otf \
  --text-file=tools/chars.txt \
  --output-file=assets/fonts/NotoSansSC-Subset.otf \
  --layout-features='' --no-hinting --desubroutinize
```

---

## 结语

这个项目最值得肯定的地方，是**架构设计的自觉性**——事件总线、数据注册中心、Resource 数据驱动、基类继承，这些都不是新手会主动去做的选择。问题不在设计，在于设计的约束没有通过代码机制固定下来：靠注释约定「Resource 是只读的」，不如靠架构让「写不进去」；靠口头约定「不要遍历父节点」，不如把引用直接注入。

**修完 P0/P1 大概需要 3~5 天，收益是从"能跑的 Demo"变成"可玩的游戏"。** 这个投入是值得的，而且越早越好——内容越多，返工成本越高。

关于素材，请务必重视 4.1 节的版权红线。作为学习项目，本地参考没有问题；但只要有任何公开发布的打算（哪怕是发一条演示视频），都必须在此之前完成 100% 素材替换。

祝开发顺利。

---

*本文档基于 2026-09-02 的代码快照（commit `a78bf5f`）编写。代码演进后请以最新实现为准。*
