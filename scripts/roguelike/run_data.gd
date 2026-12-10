extends Node

## =============================================================================
## 肉鸽局内数据 (RunData) - 自动加载单例
## =============================================================================
## 管理整局游戏中的持久数据，贯穿所有关卡。
## 难度采用硬编码 5 行表（S1 收敛），不再用公式递增。
## =============================================================================

# =============================================================================
# 路线系统
# =============================================================================

var current_map: Dictionary = {}
var current_node_index: int = 0
var visited_nodes: Array = []
var path_history: Array = []

# =============================================================================
# 强化系统（唯一管理处）
# =============================================================================

## 永久强化：{"plant_id": {"stat": multiplier}}
var permanent_upgrades: Dictionary = {}
## 局内强化：仅当前关卡有效
var run_upgrades: Dictionary = {}
## 已解锁植物 ID 列表（唯一解锁表）
var unlocked_plants: Array = []

# =============================================================================
# 道具系统
# =============================================================================

var inventory: Array = []
var active_items: Array = []

# =============================================================================
# 难度倍率（由硬编码表设置）
# =============================================================================

var zombie_hp_multiplier: float = 1.0
var zombie_speed_multiplier: float = 1.0
var zombie_count_multiplier: float = 1.0
var environment_modifiers: Array = []

# =============================================================================
# 统计数据
# =============================================================================

var total_zombies_killed: int = 0
var total_sun_collected: int = 0
var total_plants_placed: int = 0
var run_depth: int = 0
var last_run_victory: bool = false

# =============================================================================
# 常量：难度硬编码 5 行表
## 每行: {waves, total_count, hp_mult, spd_mult, zombie_weights, env}
## zombie_weights: {zombie_id: weight}，用于随机选择僵尸类型
# =============================================================================

const DIFFICULTY_TABLE := [
	{"waves": 2, "total_count": 8,  "hp_mult": 1.0,  "spd_mult": 1.0,  "weights": {"basic": 100}, "env": []},
	{"waves": 3, "total_count": 14, "hp_mult": 1.15, "spd_mult": 1.05, "weights": {"basic": 80, "flag": 20}, "env": []},
	{"waves": 3, "total_count": 20, "hp_mult": 1.32, "spd_mult": 1.10, "weights": {"basic": 65, "flag": 15, "cone": 20}, "env": ["low_sun"]},
	{"waves": 4, "total_count": 28, "hp_mult": 1.52, "spd_mult": 1.15, "weights": {"basic": 55, "flag": 15, "cone": 30}, "env": ["low_sun"]},
	{"waves": 4, "total_count": 40, "hp_mult": 1.80, "spd_mult": 1.20, "weights": {"basic": 45, "flag": 15, "cone": 40}, "env": ["low_sun"]},
]

## 初始解锁 4 种植物（cherry_bomb 延后）
const DEFAULT_PLANTS := ["peashooter", "sunflower", "wallnut", "snow_pea"]

# =============================================================================
# 生命周期
# =============================================================================

func _ready() -> void:
	reset_run()


func reset_run() -> void:
	current_map = {}
	current_node_index = 0
	visited_nodes = []
	path_history = []
	run_upgrades = {}
	inventory = []
	active_items = []
	run_depth = 0
	apply_difficulty(0)
	total_zombies_killed = 0
	total_sun_collected = 0
	total_plants_placed = 0
	last_run_victory = false
	unlocked_plants = DEFAULT_PLANTS.duplicate()


# =============================================================================
# 路线图持久化管理
# =============================================================================

func ensure_map_initialized() -> Array:
	if current_map.is_empty():
		var layers := MapNode.generate_map(5, 0)
		if layers.size() > 0 and layers[0].size() > 0:
			var start_node: MapNode = layers[0][0]
			start_node.is_visited = true
			start_node.is_available = false
			current_map = {
				"layers": layers,
				"current_layer": 0,
				"current_node": start_node,
				"pending_node": null,
			}
			path_history = [start_node]
	return current_map.get("layers", [])


func get_current_map_node() -> MapNode:
	return current_map.get("current_node", null) as MapNode


func get_current_layer() -> int:
	return int(current_map.get("current_layer", 0))


func select_pending_node(node: MapNode) -> void:
	if current_map.is_empty():
		ensure_map_initialized()
	current_map["pending_node"] = node
	visited_nodes.append(node)


func complete_pending_node() -> bool:
	var pending := current_map.get("pending_node", null) as MapNode
	if pending == null:
		return false
	pending.is_visited = true
	pending.is_available = false
	current_map["current_node"] = pending
	current_map["current_layer"] = pending.col
	current_map["pending_node"] = null
	path_history.append(pending)
	current_node_index += 1
	return true


func is_boss_completed() -> bool:
	var cur := get_current_map_node()
	return cur != null and cur.node_type == MapNode.NodeType.BOSS

# =============================================================================
# 难度管理（硬编码表）
# =============================================================================

## 根据关卡深度应用难度配置
## depth: 0-based 关卡深度，clamp 到 0-4
func apply_difficulty(depth: int) -> void:
	var idx := clampi(depth, 0, DIFFICULTY_TABLE.size() - 1)
	var cfg: Dictionary = DIFFICULTY_TABLE[idx]
	zombie_hp_multiplier = cfg.get("hp_mult", 1.0)
	zombie_speed_multiplier = cfg.get("spd_mult", 1.0)
	zombie_count_multiplier = 1.0  # total_count 直接由表决定，不再用倍率
	environment_modifiers = cfg.get("env", []).duplicate()
	print("[RunData] 难度 Lv%d: HP×%.2f SPD×%.2f 僵尸%d 环境%s" % [
		idx + 1, zombie_hp_multiplier, zombie_speed_multiplier,
		cfg.get("total_count", 0), environment_modifiers
	])


## 获取当前关卡难度配置
func get_difficulty_config() -> Dictionary:
	var idx := clampi(run_depth, 0, DIFFICULTY_TABLE.size() - 1)
	return DIFFICULTY_TABLE[idx]


## 检查是否有指定环境效果
func has_environment(modifier: String) -> bool:
	return modifier in environment_modifiers

# =============================================================================
# 强化管理
# =============================================================================

func add_upgrade(plant_id: String, stat: String, value: float) -> void:
	if not run_upgrades.has(plant_id):
		run_upgrades[plant_id] = {}
	if not run_upgrades[plant_id].has(stat):
		run_upgrades[plant_id][stat] = 1.0
	run_upgrades[plant_id][stat] += value


func get_upgrade_value(plant_id: String, stat: String) -> float:
	var total := 1.0
	if permanent_upgrades.has(plant_id) and permanent_upgrades[plant_id].has(stat):
		total += permanent_upgrades[plant_id][stat] - 1.0
	if run_upgrades.has(plant_id) and run_upgrades[plant_id].has(stat):
		total += run_upgrades[plant_id][stat] - 1.0
	return total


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

func unlock_plant(plant_id: String) -> void:
	if plant_id not in unlocked_plants:
		unlocked_plants.append(plant_id)
		print("[RunData] 解锁植物: %s" % plant_id)

# =============================================================================
# 道具管理
# =============================================================================

func add_item(item_id: String) -> void:
	inventory.append(item_id)
	print("[RunData] 获得道具: %s" % item_id)
