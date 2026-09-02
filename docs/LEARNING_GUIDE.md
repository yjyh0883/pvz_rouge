# PVZ Roguelike 初学者学习指南

本文档面向 Godot 和游戏开发初学者，帮助你理解项目架构和核心概念。

---

## 目录

1. [快速上手](#快速上手)
2. [Godot 基础概念](#godot-基础概念)
3. [项目架构图解](#项目架构图解)
4. [核心模块详解](#核心模块详解)
5. [数据驱动设计](#数据驱动设计)
6. [事件通信机制](#事件通信机制)
7. [游戏流程追踪](#游戏流程追踪)
8. [实战：添加新植物](#实战添加新植物)
9. [实战：调整游戏平衡](#实战调整游戏平衡)
10. [常见问题](#常见问题)

---

## 快速上手

### 1. 打开项目

- 双击 `project.godot` 文件，Godot 编辑器会自动打开
- 或通过命令行：`D:\dev\godot\Godot_v4.7-stable_win64.exe --path "d:\workspace\Godot\pvz_rouge"`

### 2. 运行游戏

点击编辑器右上角的 ▶ 播放按钮（或按 F5）

### 3. 游戏操作

1. 主菜单点击"开始游戏"
2. 在路线选择界面点击一个节点
3. 进入战斗场景后，点击下方的植物卡片选中植物
4. 点击网格中的绿色格子放置植物
5. 点击掉落的阳光收集资源
6. 消灭所有波次的僵尸即可通关

---

## Godot 基础概念

### 场景 (Scene) 与节点 (Node)

Godot 中一切皆节点。场景是节点的集合，可以嵌套使用。

```
Game (Node2D)
├── Background (ColorRect)       ← 背景
├── GridManager (Node2D)         ← 网格系统
│   ├── Cell_0_0 (Area2D)        ← 格子 (0,0)
│   ├── Cell_0_1 (Area2D)        ← 格子 (0,1)
│   └── ...
├── ZombieSpawner (Node)         ← 僵尸生成器
├── LevelManager (Node)          ← 关卡管理器
└── HUD (CanvasLayer)            ← 战斗 UI
```

### 脚本 (Script) 与类 (Class)

每个节点可以挂载一个脚本。脚本用 GDScript 编写，语法类似 Python。

```gdscript
extends Node2D          # 继承 Node2D 类
class_name PlantBase     # 定义类名，其他脚本可以引用

var health: float = 100.0  # 成员变量

func _ready():              # 节点加入场景树时调用
    print("植物已创建")

func take_damage(amount: float):  # 自定义方法
    health -= amount
```

### 信号 (Signal)

信号是 Godot 的事件系统。一个节点发送信号，其他节点可以连接并响应。

```gdscript
# 发送信号
signal plant_died(plant: Node)
plant_died.emit(self)

# 连接信号
EventBus.plant_died.connect(_on_plant_died)

func _on_plant_died(plant: Node):
    print("植物死亡: ", plant.name)
```

### 资源 (Resource)

资源是数据容器，与节点分离。`.tres` 文件是文本格式的资源文件。

```gdscript
# plant_data.gd - 定义数据结构
extends Resource
class_name PlantData

@export var plant_name: String = ""   # 可在编辑器中编辑
@export var max_health: float = 100.0
@export var sun_cost: int = 100
```

---

## 项目架构图解

### 整体架构

```
┌──────────────────────────────────────────────────────────┐
│                      用户界面层                           │
│  ┌──────────┐  ┌─────┐  ┌──────────────┐  ┌──────────┐  │
│  │ 主菜单    │  │ HUD │  │ 路线选择界面  │  │ 奖励界面  │  │
│  └──────────┘  └─────┘  └──────────────┘  └──────────┘  │
├──────────────────────────────────────────────────────────┤
│                      自动加载层                           │
│  ┌──────────┐  ┌──────────────┐  ┌────────────────────┐  │
│  │ EventBus │  │ DataRegistry │  │ RunData (肉鸽数据)  │  │
│  │ 全局信号  │  │ 数据查询中心  │  │ 强化/路线/道具      │  │
│  └──────────┘  └──────────────┘  └────────────────────┘  │
├──────────────────────────────────────────────────────────┤
│                      逻辑层                               │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │ GameManager  │  │ ZombieSpawner│  │ LevelManager │   │
│  │ 游戏主控      │  │ 僵尸生成器    │  │ 关卡管理器    │   │
│  └──────────────┘  └──────────────┘  └──────────────┘   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │ GridManager  │  │ RewardSystem│  │UpgradeSystem │   │
│  │ 网格管理      │  │ 奖励系统      │  │ 强化系统      │   │
│  └──────────────┘  └──────────────┘  └──────────────┘   │
├──────────────────────────────────────────────────────────┤
│                      实体层                               │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │ PlantBase    │  │ ZombieBase   │  │ProjectileBase│   │
│  │ (5 个子类)    │  │ (4 个子类)    │  │ (2 个子类)    │   │
│  └──────────────┘  └──────────────┘  └──────────────┘   │
├──────────────────────────────────────────────────────────┤
│                      数据层                               │
│  ┌──────────────────────────────────────────────────┐   │
│  │  resources/plants/*.tres    (5 个植物配置)         │   │
│  │  resources/zombies/*.tres   (4 个僵尸配置)         │   │
│  │  resources/upgrades/*.tres  (强化项配置)           │   │
│  └──────────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────┘
```

### 数据流向图

```
┌─────────────────┐
│  .tres 资源文件   │  ← 数值配置（手动编辑）
│ (植物/僵尸属性)   │
└────────┬────────┘
         │ 加载
         ▼
┌─────────────────┐
│  DataRegistry    │  ← 自动加载单例，提供查询
│  get_plant(id)   │
└────────┬────────┘
         │ 查询
         ▼
┌─────────────────┐     ┌─────────────┐
│  GameManager     │────▶│  RunData     │
│  放置植物/生成僵尸│     │  强化倍率    │
└────────┬────────┘     └──────┬──────┘
         │ 应用数据 + 强化      │
         ▼                     │
┌─────────────────┐           │
│  PlantBase /     │◀──────────┘
│  ZombieBase      │
│  (实际运行属性)   │
└─────────────────┘
```

---

## 核心模块详解

### 1. EventBus（事件总线）

**位置**：`scripts/core/event_bus.gd`  
**类型**：自动加载单例 (Autoload)  
**作用**：所有模块间的通信枢纽

**为什么需要 EventBus？**

如果没有 EventBus，模块 A 想通知模块 B，必须持有 B 的引用：
```gdscript
# ❌ 紧耦合
var b = get_node("/root/SomePath/B")
b.do_something()
```

有了 EventBus，模块 A 只发送信号，模块 B 自己连接：
```gdscript
# ✅ 松耦合
# A 发送
EventBus.sun_collected.emit(25)

# B 接收
func _ready():
    EventBus.sun_collected.connect(_on_sun_collected)
```

**这个项目中的信号流**：

```
用户点击阳光 → Sun.gd 检测点击 → EventBus.sun_collected.emit(25)
    → GameManager._on_sun_collected() 增加阳光
    → HUD._on_sun_changed() 更新阳光显示
```

### 2. DataRegistry（数据注册中心）

**位置**：`scripts/core/data_registry.gd`  
**类型**：自动加载单例 (Autoload)  
**作用**：游戏启动时扫描 `resources/` 目录，加载所有 `.tres` 配置

**核心设计**：

```gdscript
# 启动时自动扫描
func _ready():
    _load_plant_resources()   # 加载 resources/plants/*.tres
    _load_zombie_resources()  # 加载 resources/zombies/*.tres
    _load_upgrade_resources() # 加载 resources/upgrades/*.tres

# 任何时候查询
func get_plant(plant_id: String) -> PlantData:
    return _plants[plant_id]  # 从字典中查找
```

**使用方式**：
```gdscript
var pd = DataRegistry.get_plant("peashooter")
print(pd.plant_name)   # 输出: 豌豆射手
print(pd.sun_cost)     # 输出: 100
```

### 3. GameManager（游戏主控制器）

**位置**：`scripts/core/game_manager.gd`  
**作用**：战斗场景的核心控制器

**状态机**：
```
READY → PLAYING → WAVE_CLEAR → LEVEL_COMPLETE / GAME_OVER
  ↑        │           │
  └────────┴───────────┘
```

**职责**：
- 阳光资源管理（获取、消费）
- 植物放置处理（点击 → 验证 → 放置）
- 波次控制（开始波次、检查完成）
- 界面切换（奖励界面、游戏结束界面）

### 4. PlantBase（植物基类）

**位置**：`scripts/plants/plant_base.gd`  
**作用**：所有植物的父类，定义通用行为

**继承关系**：
```
PlantBase (基类)
├── Peashooter   → 每 1.5 秒发射豌豆
├── Sunflower    → 每 10 秒生产 25 阳光
├── Wallnut      → 400 HP，阻挡僵尸
├── CherryBomb   → 1 秒后爆炸，范围伤害
└── SnowPea      → 发射冰豌豆，减速 50%
```

**生命周期**：
```
setup(data) → _ready() → _process(delta) → take_damage() → die() → queue_free()
```

### 5. ZombieBase（僵尸基类）

**位置**：`scripts/zombies/zombie_base.gd`  
**作用**：所有僵尸的父类

**核心行为**：
1. 向左移动（速度受难度和减速影响）
2. 碰到植物 → 停下啃食
3. 到达左侧 → 扣减玩家生命
4. 生命值归零 → 死亡

**护甲系统**：
```
take_damage(amount):
  if 有护甲:
    先扣护甲 → 护甲破碎 → 余伤扣血量
  else:
    直接扣血量
```

### 6. GridManager（网格管理器）

**位置**：`scripts/grid/grid_manager.gd`  
**作用**：管理 5×9 的植物放置网格

**坐标系统**：
```
(0,0) ──── (8,0)    列 0-8（左→右）
  │           │
  │   5×9     │      行 0-4（上→下）
  │   网格     │
(0,4) ──── (8,4)
```

**关键方法**：
- `grid_to_world(row, col)` → 网格坐标转像素坐标
- `world_to_grid(pos)` → 像素坐标转网格坐标
- `place_plant(plant, row, col)` → 放置植物
- `get_plants_in_row(row)` → 获取某行所有植物

---

## 数据驱动设计

### 什么是数据驱动？

传统做法：在代码中硬编码数值
```gdscript
# ❌ 硬编码：修改数值需要改代码
var peashooter_health = 100
var peashooter_damage = 20
var peashooter_cost = 100
```

数据驱动：数值存在配置文件中
```gdscript
# ✅ 数据驱动：修改 .tres 文件即可，无需改代码
var pd = DataRegistry.get_plant("peashooter")
var health = pd.max_health    # 来自 peashooter.tres
var damage = pd.attack_damage # 来自 peashooter.tres
var cost = pd.sun_cost        # 来自 peashooter.tres
```

### 配置文件示例

`resources/plants/peashooter.tres`：
```ini
[gd_resource type="Resource" script_class="PlantData" ...]

[resource]
script = ExtResource("1_plant_data")
plant_id = "peashooter"
plant_name = "豌豆射手"
description = "向前方发射豌豆攻击僵尸。"
max_health = 100.0
attack_damage = 20.0
attack_cooldown = 1.5
sun_cost = 100
plant_type = "attacker"
projectile_scene = "res://scenes/projectile/pea.tscn"
color = Color(0.2, 0.8, 0.2, 1)
```

### 添加新内容只需三步

1. **创建 .tres 文件** → 定义属性数值
2. **创建场景和脚本** → 实现行为逻辑
3. **完成！** → DataRegistry 自动加载

---

## 事件通信机制

### 完整的事件流示例

**场景：玩家放置一个豌豆射手**

```
1. 用户点击 HUD 中的豌豆射手卡片
   → HUD.set_selected_plant("peashooter")

2. 用户点击网格中的格子 (row=2, col=3)
   → Cell._on_input_event() 检测到点击
   → EventBus.plant_placed.emit(null, Vector2i(3, 2))

3. GameManager._on_plant_placed_request(null, Vector2i(3, 2))
   → 获取选中的植物 ID: "peashooter"
   → DataRegistry.get_plant("peashooter") 获取配置
   → 检查阳光: current_sun >= 100 ✓
   → 消费阳光: current_sun -= 100
   → EventBus.sun_changed.emit(50, -100)

4. HUD._on_sun_changed(50, -100)
   → 更新阳光显示: "☀ 50"

5. 加载 peashooter.tscn 场景
   → plant.setup(plant_data) 初始化
   → grid_manager.place_plant(plant, 2, 3) 放置到网格
   → add_child(plant) 添加到场景

6. 豌豆射手开始工作
   → _process(delta): 检测同行僵尸
   → 发射豌豆子弹
   → 子弹命中僵尸 → zombie.take_damage(20)
```

---

## 游戏流程追踪

### 从点击"开始游戏"到第一关战斗

```
main_menu.gd: _on_start_pressed()
  → RunData.reset_run()                    # 重置所有数据
  → get_tree().change_scene_to_file("level_select.tscn")

level_select_ui.gd: _generate_map()
  → MapNode 生成路线图                    # 创建节点网络
  → 显示 Slay the Spire 风格路线图

用户点击一个节点
  → level_select_ui.gd: _on_node_selected()
  → RunData 记录路线选择
  → get_tree().change_scene_to_file("game.tscn")

game_manager.gd: _ready()
  → _build_plant_scene_cache()            # 缓存植物场景路径
  → _connect_signals()                     # 连接 EventBus 信号
  → level_manager.setup_level(1)           # 设置第 1 关
  → zombie_spawner.level_manager = level_manager
  → hud.initialize(self)                   # 初始化 HUD
  → _start_level()                         # 开始关卡

_start_level():
  → game_state = PLAYING
  → current_sun = 150
  → EventBus.sun_changed.emit(150, 0)     # HUD 显示阳光
  → _start_next_wave()                     # 开始第一波

_start_next_wave():
  → zombie_spawner.spawn_wave(1)           # 生成第一波僵尸

zombie_spawner._process(delta):
  → 每 5 秒生成一个僵尸
  → 随机选择行和类型
  → 僵尸从右向左移动
```

---

## 实战：添加新植物

### 以"双发射手"为例

**步骤 1：创建数据文件**

创建 `resources/plants/repeater.tres`：
```ini
[gd_resource type="Resource" script_class="PlantData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources_data/plant_data.gd" id="1"]

[resource]
script = ExtResource("1")
plant_id = "repeater"
plant_name = "双发射手"
description = "每次发射两颗豌豆，攻击力翻倍。"
max_health = 100.0
attack_damage = 20.0
attack_cooldown = 1.5
attack_range = 500.0
sun_cost = 200
cooldown_time = 5.0
plant_type = "attacker"
projectile_scene = "res://scenes/projectile/pea.tscn"
color = Color(0.1, 0.9, 0.1, 1)
```

**步骤 2：创建脚本**

创建 `scripts/plants/repeater.gd`：
```gdscript
extends PlantBase
class_name Repeater

## 双发射手 - 每次发射两颗豌豆

func _attack_process(delta: float) -> void:
    attack_timer -= delta
    if attack_timer > 0:
        return

    attack_timer = get_effective_stat("attack_cooldown")

    # 检查同行是否有僵尸
    var zombies := _find_zombies_in_row()
    if zombies.is_empty():
        return

    # 发射第一颗豌豆
    _shoot_pea()

    # 0.2 秒后发射第二颗豌豆
    await get_tree().create_timer(0.2).timeout
    if is_active:
        _shoot_pea()


func _shoot_pea() -> void:
    var projectile_scene := load(plant_data.projectile_scene)
    var pea := projectile_scene.instantiate()
    pea.position = position + Vector2(30, 0)
    pea.setup(plant_data)
    get_parent().add_child(pea)


func _find_zombies_in_row() -> Array:
    var zombies: Array = []
    var parent := get_parent()
    if parent:
        for child in parent.get_children():
            if child is ZombieBase and child.is_active:
                if child.get_row() == grid_pos.y:
                    if child.position.x > position.x:
                        if child.position.x - position.x < plant_data.attack_range:
                            zombies.append(child)
    return zombies
```

**步骤 3：创建场景**

创建 `scenes/plants/repeater.tscn`，结构与其他植物场景相同。

**步骤 4：测试**

重启游戏，DataRegistry 会自动加载 `repeater.tres`。在奖励选择中可能会解锁该植物。

---

## 实战：调整游戏平衡

### 修改植物属性

打开 `resources/plants/peashooter.tres`，在 Godot 编辑器中修改：
- `attack_damage: 20.0` → `30.0`（豌豆伤害提升 50%）
- `sun_cost: 100` → `75`（费用降低）

### 修改僵尸属性

打开 `resources/zombies/basic_zombie.tres`：
- `max_health: 100.0` → `150.0`（普通僵尸更耐打）
- `speed: 40.0` → `50.0`（移动更快）

### 修改难度曲线

打开 `scripts/core/level_manager.gd`，修改 `_generate_waves()`：
```gdscript
# 原来：僵尸总数 = 5 + 关卡×2
var total_zombie_count := int(5 + current_level * 2 * RunData.zombie_count_multiplier)

# 改为：僵尸总数 = 3 + 关卡×1.5（降低难度）
var total_zombie_count := int(3 + current_level * 1.5 * RunData.zombie_count_multiplier)
```

---

## 常见问题

### Q: 为什么游戏启动后只有彩色方块？

A: 这是原型阶段的设计。项目使用 ColorRect 作为临时视觉表现，方便在没有美术素材的情况下快速开发和测试核心逻辑。替换为 Sprite2D 后即可显示正式素材。

### Q: 如何更换美术素材？

A: 在植物/僵尸场景中，将 `ColorRect` 节点替换为 `Sprite2D`，设置 `texture` 属性即可。脚本中的 `color` 属性仅用于 ColorRect 的显示，不影响逻辑。

### Q: 如何添加音效？

A: 在场景中添加 `AudioStreamPlayer2D` 节点，在脚本的适当位置调用 `$AudioStreamPlayer2D.play()`。

### Q: 如何保存游戏进度？

A: 使用 Godot 的 `ConfigFile` 或自定义 JSON 文件保存 RunData 中的永久数据。这是接下来的开发计划之一。

### Q: 如何调试？

A: 按 F5 运行游戏，在 Godot 编辑器的"输出"面板查看 print() 输出。也可以在代码中设置断点进行调试。

### Q: 为什么我的修改没有生效？

A: 尝试以下步骤：
1. 确保保存了所有修改的文件
2. 在 Godot 编辑器中点击"项目 → 重新加载当前项目"
3. 检查"输出"面板是否有错误信息
4. 删除 `.godot` 文件夹重新导入项目

---

## 推荐学习资源

- [Godot 官方文档](https://docs.godotengine.org/zh_CN/4.x/) - 最好的入门资料
- [GDQuest](https://www.gdquest.com/) - 高质量的 Godot 教程
- [KidsCanCode](https://kidscancode.org/godot_recipes/4.x/) - 实用的代码示例
- [Godot 官方 Demo](https://github.com/godotengine/godot-demo-projects) - 官方示例项目