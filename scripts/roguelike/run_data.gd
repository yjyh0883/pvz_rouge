extends Node

## 肉鸽局内数据 (RunData) - 自动加载单例
## 管理土豆兄弟式 10 波制局内状态：流派、主题、6维属性、6格二合一卡槽、脑币与经验

const MAX_DECK_SIZE := 6
const DEFAULT_PLANTS := ["peashooter", "sunflower", "wallnut", "snow_pea"]

var selected_theme_id: String = "day_frontyard"
var selected_hero_id: String = "gardener"
var current_wave: int = 1
var max_waves: int = 10

var brains: int = 0
var xp: int = 0
var player_level: int = 1
var pending_level_ups: int = 0
var xp_mult: float = 1.0
var starting_sun_bonus: int = 0

## 6 格卡槽: [{"plant_id": "peashooter", "star": 1}]
var deck: Array[Dictionary] = []
var owned_items: Array[String] = []
var stats: Dictionary = {}
var flat_plant_bonuses: Dictionary = {}
var next_wave_mod: Dictionary = {}
var free_rerolls: int = 0
var shop_reroll_count: int = 0

## 兼容旧路线/统计字段
var current_map: Dictionary = {}
var current_node_index: int = 0
var visited_nodes: Array = []
var path_history: Array = []
var permanent_upgrades: Dictionary = {}
var run_upgrades: Dictionary = {}
var unlocked_plants: Array = []
var inventory: Array = []
var zombie_hp_multiplier: float = 1.0
var zombie_speed_multiplier: float = 1.0
var environment_modifiers: Array = []
var total_zombies_killed: int = 0
var total_sun_collected: int = 0
var total_plants_placed: int = 0
var total_brains_collected: int = 0
var run_depth: int = 0
var last_run_victory: bool = false

const DIFFICULTY_TABLE := [
	{"waves": 2, "total_count": 8,  "hp_mult": 1.0,  "spd_mult": 1.0,  "weights": {"basic": 100}, "env": []},
	{"waves": 3, "total_count": 14, "hp_mult": 1.15, "spd_mult": 1.05, "weights": {"basic": 80, "flag": 20}, "env": []},
	{"waves": 3, "total_count": 20, "hp_mult": 1.32, "spd_mult": 1.10, "weights": {"basic": 65, "flag": 15, "cone": 20}, "env": ["low_sun"]},
	{"waves": 4, "total_count": 28, "hp_mult": 1.52, "spd_mult": 1.15, "weights": {"basic": 55, "flag": 15, "cone": 30}, "env": ["low_sun"]},
	{"waves": 4, "total_count": 40, "hp_mult": 1.80, "spd_mult": 1.20, "weights": {"basic": 45, "flag": 15, "cone": 40}, "env": ["low_sun"]},
]


func _ready() -> void:
	reset_run()


func reset_run() -> void:
	start_brotato_run("gardener", "day_frontyard")


func start_brotato_run(hero_id: String, theme_id: String) -> void:
	selected_hero_id = hero_id
	selected_theme_id = theme_id
	current_wave = 1
	max_waves = 10
	brains = 0
	xp = 0
	player_level = 1
	pending_level_ups = 0
	xp_mult = 1.0
	starting_sun_bonus = 0
	deck.clear()
	owned_items.clear()
	flat_plant_bonuses.clear()
	free_rerolls = 0
	shop_reroll_count = 0

	stats = {
		"damage_pct": 0.0,
		"attack_speed_pct": 0.0,
		"crit_chance": 0.0,
		"plant_hp_pct": 0.0,
		"sun_efficiency": 0.0,
		"harvesting": 0.0,
	}

	var hero := DataRegistry.get_hero(hero_id)
	if hero:
		xp_mult = hero.xp_mult
		starting_sun_bonus = hero.starting_sun_bonus
		apply_stat_deltas(hero.stat_bonuses)
		for card in hero.initial_cards:
			add_plant_card(str(card.get("plant_id", "peashooter")), int(card.get("star", 1)), false)
	else:
		add_plant_card("peashooter", 1, false)
		add_plant_card("sunflower", 1, false)

	_sync_unlocked_plants()
	next_wave_mod = ShopService.roll_wave_mod(1, theme_id)

	current_map = {}
	current_node_index = 0
	visited_nodes = []
	path_history = []
	run_upgrades = {}
	inventory = []
	run_depth = 0
	apply_difficulty(0)
	total_zombies_killed = 0
	total_sun_collected = 0
	total_plants_placed = 0
	total_brains_collected = 0
	last_run_victory = false


func get_xp_for_next_level() -> int:
	return maxi(15, int(round((22.0 + float(player_level - 1) * 18.0) * xp_mult)))


func add_brains(amount: int) -> void:
	if amount <= 0:
		return
	brains += amount
	total_brains_collected += amount
	xp += amount
	while xp >= get_xp_for_next_level():
		xp -= get_xp_for_next_level()
		player_level += 1
		pending_level_ups += 1
	EventBus.brain_changed.emit(brains, amount)


func spend_brains(amount: int) -> bool:
	if brains < amount:
		return false
	brains -= amount
	EventBus.brain_changed.emit(brains, -amount)
	return true


func apply_stat_deltas(mods: Dictionary) -> void:
	for k in mods:
		stats[k] = float(stats.get(k, 0.0)) + float(mods[k])


func can_merge_plant(plant_id: String, star: int) -> int:
	if star >= 4:
		return -1
	for i in range(deck.size()):
		var slot: Dictionary = deck[i]
		if str(slot.get("plant_id", "")) == plant_id and int(slot.get("star", 1)) == star:
			return i
	return -1


func add_plant_card(plant_id: String, star: int = 1, allow_merge: bool = true) -> String:
	if allow_merge:
		var merge_idx := can_merge_plant(plant_id, star)
		if merge_idx >= 0:
			deck.remove_at(merge_idx)
			add_plant_card(plant_id, mini(4, star + 1), true)
			_sync_unlocked_plants()
			return "merged"
	if deck.size() >= MAX_DECK_SIZE:
		return "full"
	deck.append({"plant_id": plant_id, "star": clampi(star, 1, 4)})
	_sync_unlocked_plants()
	return "added"


func recycle_deck_slot(idx: int) -> int:
	if deck.size() <= 1 or idx < 0 or idx >= deck.size():
		return 0
	var slot: Dictionary = deck[idx]
	var refund := maxi(8, int(round(float(ShopService.get_card_price(str(slot["plant_id"]), int(slot["star"]))) * 0.5)))
	deck.remove_at(idx)
	_sync_unlocked_plants()
	brains += refund
	EventBus.brain_changed.emit(brains, refund)
	return refund


func _sync_unlocked_plants() -> void:
	unlocked_plants.clear()
	for slot in deck:
		var pid := str(slot.get("plant_id", ""))
		if pid != "" and pid not in unlocked_plants:
			unlocked_plants.append(pid)


func get_flat_plant_bonus(plant_id: String, stat: String) -> float:
	if flat_plant_bonuses.has(plant_id):
		return float(flat_plant_bonuses[plant_id].get(stat, 0.0))
	return 0.0


# =============================================================================
# 兼容旧接口（供旧测试场景与难度调用保持无报错）
# =============================================================================

func apply_difficulty(depth: int) -> void:
	var idx := clampi(depth, 0, DIFFICULTY_TABLE.size() - 1)
	var cfg: Dictionary = DIFFICULTY_TABLE[idx]
	zombie_hp_multiplier = cfg.get("hp_mult", 1.0)
	zombie_speed_multiplier = cfg.get("spd_mult", 1.0)
	environment_modifiers = cfg.get("env", []).duplicate()


func get_difficulty_config() -> Dictionary:
	return DIFFICULTY_TABLE[clampi(run_depth, 0, DIFFICULTY_TABLE.size() - 1)]


func has_environment(modifier: String) -> bool:
	return modifier in environment_modifiers


func get_upgrade_value(_plant_id: String, _stat: String) -> float:
	return 1.0


func add_upgrade(plant_id: String, stat: String, value: float) -> void:
	if stat == "sun_cost":
		if not flat_plant_bonuses.has(plant_id):
			flat_plant_bonuses[plant_id] = {}
		flat_plant_bonuses[plant_id]["sun_cost"] = float(flat_plant_bonuses[plant_id].get("sun_cost", 0.0)) + value
	elif stat == "all":
		apply_stat_deltas({"damage_pct": value, "attack_speed_pct": value * 0.6, "plant_hp_pct": value})
	elif stat in StatPipeline.STAT_KEYS:
		apply_stat_deltas({stat: value})


func add_permanent_upgrade(_plant_id: String, _stat: String, _value: float) -> void:
	pass


func unlock_plant(plant_id: String) -> void:
	add_plant_card(plant_id, 1, true)


func add_item(item_id: String) -> void:
	owned_items.append(item_id)


func ensure_map_initialized() -> Array:
	if current_map.is_empty():
		var layers := MapNode.generate_map(5, 0)
		if layers.size() > 0 and layers[0].size() > 0:
			var start_node: MapNode = layers[0][0]
			start_node.is_visited = true
			current_map = {"layers": layers, "current_layer": 0, "current_node": start_node, "pending_node": null}
			path_history = [start_node]
	return current_map.get("layers", [])


func get_current_map_node() -> MapNode:
	return current_map.get("current_node", null) as MapNode


func get_current_layer() -> int:
	return int(current_map.get("current_layer", 0))


func select_pending_node(node: MapNode) -> void:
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
