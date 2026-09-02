# PVZ Roguelike - 植物大战僵尸 × 肉鸽

基于 Godot 4.7 开发的 Roguelike 模式植物大战僵尸游戏。

## 游戏简介

- 核心玩法：在 5×9 网格上放置植物，抵御从右侧进攻的僵尸
- 肉鸽元素：关卡间选择路线，获取强化奖励，永久提升植物属性
- 难度递进：随着关卡深入，僵尸越来越强，环境越来越恶劣

## 运行方式

### 方式一：双击项目文件

直接双击 `project.godot`，Godot 编辑器会自动打开项目，点击运行按钮即可。

### 方式二：命令行运行

```powershell
D:\dev\godot\Godot_v4.7-stable_win64.exe --path "d:\workspace\Godot\pvz_rouge"
```

### 环境要求

- Godot 4.7 或更高版本
- 操作系统：Windows / macOS / Linux

## 项目结构

```
pvz_rouge/
├── project.godot                    # 项目配置文件
├── README.md                        # 项目说明（本文件）
├── icon.svg                         # 项目图标
├── .gitignore                       # Git 忽略规则
│
├── docs/                            # 文档
│   └── LEARNING_GUIDE.md            # 初学者学习指南
│
├── scenes/                          # 场景文件
│   ├── main_menu.tscn               # 主菜单
│   ├── game.tscn                    # 战斗场景（核心场景）
│   ├── level_select.tscn            # 路线选择界面
│   ├── grid/cell.tscn               # 网格格子
│   ├── plants/                      # 5 种植物场景
│   │   ├── peashooter.tscn          # 豌豆射手
│   │   ├── sunflower.tscn           # 向日葵
│   │   ├── wallnut.tscn             # 坚果墙
│   │   ├── cherry_bomb.tscn         # 樱桃炸弹
│   │   └── snow_pea.tscn            # 寒冰射手
│   ├── zombies/                     # 4 种僵尸场景
│   │   ├── basic_zombie.tscn        # 普通僵尸
│   │   ├── cone_zombie.tscn         # 路障僵尸
│   │   ├── bucket_zombie.tscn       # 铁桶僵尸
│   │   └── flag_zombie.tscn         # 旗帜僵尸
│   ├── projectile/                  # 子弹场景
│   │   ├── pea.tscn                 # 豌豆
│   │   └── ice_pea.tscn             # 冰豌豆
│   ├── effects/sun.tscn             # 阳光掉落物
│   └── ui/                          # UI 场景
│       ├── hud.tscn                 # 战斗 HUD
│       ├── plant_card.tscn          # 植物卡片
│       ├── reward_select.tscn       # 奖励选择界面
│       └── game_over.tscn           # 游戏结束界面
│
├── scripts/                         # 脚本文件
│   ├── core/                        # 核心系统
│   │   ├── event_bus.gd             # 全局事件总线 (Autoload)
│   │   ├── data_registry.gd         # 数据注册中心 (Autoload)
│   │   ├── game_manager.gd          # 游戏主控制器
│   │   ├── level_manager.gd         # 关卡管理器
│   │   └── zombie_spawner.gd        # 僵尸生成器
│   ├── grid/                        # 网格系统
│   │   ├── grid_manager.gd          # 网格管理器
│   │   └── cell.gd                  # 单个格子
│   ├── plants/                      # 植物脚本
│   │   ├── plant_base.gd            # 植物基类
│   │   ├── peashooter.gd            # 豌豆射手
│   │   ├── sunflower.gd             # 向日葵
│   │   ├── wallnut.gd               # 坚果墙
│   │   ├── cherry_bomb.gd           # 樱桃炸弹
│   │   └── snow_pea.gd              # 寒冰射手
│   ├── zombies/                     # 僵尸脚本
│   │   ├── zombie_base.gd           # 僵尸基类
│   │   ├── basic_zombie.gd          # 普通僵尸
│   │   ├── cone_zombie.gd           # 路障僵尸
│   │   ├── bucket_zombie.gd         # 铁桶僵尸
│   │   └── flag_zombie.gd           # 旗帜僵尸
│   ├── projectiles/                 # 子弹脚本
│   │   ├── projectile_base.gd       # 子弹基类
│   │   ├── pea.gd                   # 豌豆
│   │   └── ice_pea.gd               # 冰豌豆
│   ├── roguelike/                   # 肉鸽系统
│   │   ├── run_data.gd              # 局内数据 (Autoload)
│   │   ├── map_node.gd              # 路线节点
│   │   ├── reward_system.gd         # 奖励生成
│   │   ├── upgrade_system.gd        # 强化应用
│   │   └── difficulty_scaler.gd     # 难度递进
│   ├── ui/                          # UI 脚本
│   │   ├── main_menu.gd             # 主菜单
│   │   ├── hud.gd                   # 战斗 HUD
│   │   ├── plant_card.gd            # 植物卡片
│   │   ├── level_select_ui.gd       # 路线选择
│   │   ├── reward_select_ui.gd      # 奖励选择
│   │   └── game_over_ui.gd          # 游戏结束
│   ├── resources_data/              # 数据定义
│   │   ├── plant_data.gd            # 植物属性 Resource
│   │   ├── zombie_data.gd           # 僵尸属性 Resource
│   │   └── upgrade_data.gd          # 强化项 Resource
│   └── effects/sun.gd               # 阳光效果
│
└── resources/                       # 配置数据文件 (.tres)
    ├── plants/                      # 植物配置（5 个文件）
    │   ├── peashooter.tres
    │   ├── sunflower.tres
    │   ├── wallnut.tres
    │   ├── cherry_bomb.tres
    │   └── snow_pea.tres
    ├── zombies/                     # 僵尸配置（4 个文件）
    │   ├── basic_zombie.tres
    │   ├── cone_zombie.tres
    │   ├── bucket_zombie.tres
    │   └── flag_zombie.tres
    └── upgrades/                    # 强化项配置（预留，尚未创建）
```

## 架构设计

### 三层架构

```
┌─────────────────────────────────────────────────┐
│                  UI 层 (scenes/ui/)              │
│  main_menu / hud / level_select / reward / game_over │
├─────────────────────────────────────────────────┤
│               逻辑层 (scripts/)                   │
│  GameManager / LevelManager / ZombieSpawner      │
│  PlantBase / ZombieBase / ProjectileBase          │
│  RewardSystem / UpgradeSystem / DifficultyScaler │
├─────────────────────────────────────────────────┤
│          数据层 (resources/ + Autoload)           │
│  DataRegistry / RunData / EventBus               │
│  PlantData / ZombieData / UpgradeData (.tres)    │
└─────────────────────────────────────────────────┘
```

### 核心设计模式

| 模式 | 实现 | 说明 |
|------|------|------|
| 数据驱动 | DataRegistry + .tres 文件 | 新增植物/僵尸只需添加 .tres 文件 |
| 事件总线 | EventBus (Autoload) | 模块间通过信号通信，无需直接引用 |
| 模板方法 | PlantBase / ZombieBase | 基类定义通用流程，子类重写具体行为 |
| 单例 | DataRegistry, RunData, EventBus | 全局唯一实例，通过 Autoload 机制实现 |

### 自动加载单例 (Autoload)

游戏启动时自动创建的三个全局单例：

1. **EventBus** - 全局信号总线，所有模块通过它通信
2. **DataRegistry** - 数据注册中心，加载所有 .tres 配置，提供查询接口
3. **RunData** - 肉鸽局内数据，管理强化、路线、道具等

## 游戏流程

```
主菜单 → 开始新游戏 → 路线选择 → 战斗关卡 → 奖励选择 → 路线选择 → ...
                                                      ↓
                                                 游戏结束
```

### 节点类型

| 节点 | 颜色 | 说明 |
|------|------|------|
| 普通战斗 | 绿色 | 标准战斗，通关后选择强化 |
| 精英战斗 | 橙色 | 难度更高，奖励更好 |
| 商店 | 蓝色 | 消耗阳光购买道具 |
| 休息 | 紫色 | 免费恢复生命 |
| BOSS | 红色 | 最终关卡，永久奖励 |

## 如何添加新内容

### 添加新植物

1. 在 `resources/plants/` 创建 `my_plant.tres`，填写 PlantData 属性
2. 在 `scripts/plants/` 创建 `my_plant.gd`，继承 PlantBase，重写 `_attack_process()`
3. 在 `scenes/plants/` 创建 `my_plant.tscn`，根节点挂载脚本
4. 完成！游戏启动时自动加载

### 添加新僵尸

1. 在 `resources/zombies/` 创建 `my_zombie.tres`，填写 ZombieData 属性
2. 在 `scripts/zombies/` 创建 `my_zombie.gd`，继承 ZombieBase
3. 在 `scenes/zombies/` 创建 `my_zombie.tscn`，根节点挂载脚本
4. 在 `level_manager.gd` 的 `_get_zombie_types_for_wave()` 中添加僵尸 ID

### 修改游戏平衡

所有数值都在 `resources/` 目录下的 `.tres` 文件中，可直接在 Godot 编辑器中修改，无需改动代码。

## 美术素材说明

当前原型阶段使用程序化生成的彩色矩形（ColorRect）作为临时视觉表现。以下是推荐的免费素材来源：

- **[Kenney.nl](https://kenney.nl/assets)** - CC0 许可证，大量通用游戏素材
- **[OpenGameArt.org](https://opengameart.org/)** - 开源游戏素材社区
- **[itch.io - Free Game Assets](https://itch.io/game-assets/free)** - 独立开发者素材
- **[Game-Icons.net](https://game-icons.net/)** - CC 许可证游戏图标

## 开发计划

- [x] 基础框架搭建（项目结构、场景、脚本）
- [x] 数据驱动架构（DataRegistry + .tres 资源）
- [x] 5×9 网格植物放置系统
- [x] 5 种植物 × 4 种僵尸
- [x] 子弹系统（豌豆 + 冰豌豆减速）
- [x] 阳光资源系统
- [x] 波次管理与难度递进
- [x] 肉鸽路线选择界面
- [x] 肉鸽奖励系统（强化/解锁/道具）
- [x] 主菜单 + 游戏结束界面
- [x] 详细中文注释
- [ ] 美术素材替换
- [ ] 音效和音乐
- [ ] 存档系统
- [ ] 更多植物和僵尸类型
- [ ] 环境效果实现（黑夜、墓碑等）
- [ ] 教程系统

## 许可证

本项目仅用于学习和研究目的。
