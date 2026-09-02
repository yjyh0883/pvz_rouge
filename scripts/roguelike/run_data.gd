extends Node

## =============================================================================
## 肉鸽局内数据 (RunData) - 自动加载单例
## =============================================================================
## 管理整局游戏中的持久数据，贯穿所有关卡。包括：
##   - 路线选择：当前地图节点、已访问节点、路线历史
##   - 强化系统：永久强化（跨关卡）+ 局内强化（仅当前关卡）
##   - 植物解锁：已解锁的植物列表
##   - 道具系统：背包中的主动道具
##   - 难度递进：僵尸 HP/速度/数量倍率，环境负面效果
##   - 统计数据：击杀数、阳光收集数、放置数等
##
## 数据生命周期：
##   - reset_run()：新游戏开始时调用，重置所有数据
##   - 永久强化：跨关卡保留，在 add_permanent_upgrade() 中记录
##   - 局内强化：每次进入新关卡时通过 run_upgrades 生效
## =============================================================================

# =============================================================================
# 路线系统
# =============================================================================

## 当前生成的地图数据（MapNode 数组）
var current_map: Dictionary = {}

## 当前所在节点索引
var current_node_index: int = 0

## 已访问的节点列表
var visited_nodes: Array = []

## 路线选择历史
var path_history: Array = []

# =============================================================================
# 强化系统
# =============================================================================

## 永久强化字典：{"plant_id": {"attack_damage": 1.2, "max_health": 1.25, ...}}
## 跨关卡保留，在 BOSS 奖励中获取
var permanent_upgrades: Dictionary = {}

## 局内强化字典：{"plant_id": {"attack_damage": 1.1, ...}}
## 仅当前关卡有效，关卡结束后清空
var run_upgrades: Dictionary = {}

## 已解锁的植物 ID 列表
## 初始默认为 ["peashooter", "sunflower"]
var unlocked_plants: Array = []

# =============================================================================
# 道具/物品系统
# =============================================================================

## 道具背包列表
var inventory: Array = []

## 当前可用的主动道具（每局可用一次的道具）
var active_items: Array = []

# =============================================================================
# 难度递进系统
# =============================================================================

## 当前难度等级（1-10）
var difficulty_level: int = 1

## 僵尸 HP 倍率（每关 ×1.25）
var zombie_hp_multiplier: float = 1.0

## 僵尸速度倍率（每关 ×1.1）
var zombie_speed_multiplier: float = 1.0

## 僵尸数量倍率（每关 ×1.15）
var zombie_count_multiplier: float = 1.0

## 当前环境负面效果列表
## 例如：["reduced_sun_production", "night_mode", "grave_spawn"]
var environment_modifiers: Array = []

# =============================================================================
# 统计数据
# =============================================================================

## 累计击杀僵尸数
var total_zombies_killed: int = 0

## 累计收集阳光数
var total_sun_collected: int = 0

## 累计放置植物数
var total_plants_placed: int = 0

## 当前关卡索引（已完成的关卡数）
var current_level_index: int = 0

# =============================================================================
# 常量
# =============================================================================

## 默认可用植物（新游戏初始）
const DEFAULT_PLANTS := ["peashooter", "sunflower"]

# =============================================================================
# 生命周期
# =============================================================================

func _ready() -> void:
	reset_run()


## 重置整局游戏数据（新游戏开始时调用）
func reset_run() -> void:
	current_map = {}
	current_node_index = 0
	visited_nodes = []
	path_history = []
	run_upgrades = {}
	inventory = []
	active_items = []
	difficulty_level = 1
	zombie_hp_multiplier = 1.0
	zombie_speed_multiplier = 1.0
	zombie_count_multiplier = 1.0
	environment_modifiers = []
	total_zombies_killed = 0
	total_sun_collected = 0
	total_plants_placed = 0
	current_level_index = 0
	unlocked_plants = DEFAULT_PLANTS.duplicate()

# =============================================================================
# 强化管理
# =============================================================================

## 添加局内强化（仅当前关卡有效）
## plant_id: 植物 ID，"all" 表示所有植物
## stat: 属性名，如 "attack_damage"、"max_health"
## value: 强化倍率增量，如 0.2 表示 +20%
func add_upgrade(plant_id: String, stat: String, value: float) -> void:
	if not run_upgrades.has(plant_id):
		run_upgrades[plant_id] = {}
	if not run_upgrades[plant_id].has(stat):
		run_upgrades[plant_id][stat] = 1.0
	run_upgrades[plant_id][stat] += value


## 获取某植物某属性的强化总倍率（永久 + 局内）
## 返回 1.0 表示无强化，1.5 表示 +50%
func get_upgrade_value(plant_id: String, stat: String) -> float:
	var total := 1.0
	# 叠加永久强化
	if permanent_upgrades.has(plant_id) and permanent_upgrades[plant_id].has(stat):
		total += permanent_upgrades[plant_id][stat] - 1.0
	# 叠加局内强化
	if run_upgrades.has(plant_id) and run_upgrades[plant_id].has(stat):
		total += run_upgrades[plant_id][stat] - 1.0
	return total


## 添加永久强化（跨关卡保留）
## 通常在 BOSS 奖励中获取
func add_permanent_upgrade(plant_id: String, stat: String, value: float) -> void:
	if not permanent_upgrades.has(plant_id):
		permanent_upgrades[plant_id] = {}
	if not permanent_upgrades[plant_id].has(stat):
		permanent_upgrades[plant_id][stat] = 1.0
	permanent_upgrades[plant_id][stat] += value
	print("[RunData] 永久强化: %s.%s +%.0f%%" % [plant_id, stat, value * 100])

# =============================================================================
# 植物解锁
# =============================================================================

## 解锁新植物
func unlock_plant(plant_id: String) -> void:
	if plant_id not in unlocked_plants:
		unlocked_plants.append(plant_id)
		DataRegistry.unlock_plant(plant_id)
		print("[RunData] 解锁植物: %s" % plant_id)

# =============================================================================
# 道具管理
# =============================================================================

## 设置难度等级，同步更新僵尸倍率
## 每次进入新关卡时调用，难度递增使僵尸更强
func set_difficulty(level: int) -> void:
	difficulty_level = level
	zombie_hp_multiplier = 1.0 + (level - 1) * 0.25
	zombie_speed_multiplier = 1.0 + (level - 1) * 0.10
	zombie_count_multiplier = 1.0 + (level - 1) * 0.15
	print("[RunData] 难度等级: %d, HP倍率: %.2f, 速度倍率: %.2f, 数量倍率: %.2f" % [
		difficulty_level, zombie_hp_multiplier, zombie_speed_multiplier, zombie_count_multiplier
	])

## 添加道具到背包
func add_item(item_id: String) -> void:
	inventory.append(item_id)
	print("[RunData] 获得道具: %s" % item_id)