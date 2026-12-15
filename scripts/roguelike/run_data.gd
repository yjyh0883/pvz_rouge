extends Node

## 肉鸽局内数据 (RunData) - 自动加载单例
## 管理土豆兄弟式 10 波制局内状态：流派、主题、6维属性、6格二合一卡槽与大脑经验进化

const BASE_CARD_SLOTS := 6
const MAX_CARD_SLOTS := 12
const MAX_DECK_SIZE := 12
const MAX_ROSTER_SIZE := 24
const MAX_RUN_LIVES := 5
const DEFAULT_PLANTS := ["peashooter", "sunflower", "wallnut", "snow_pea"]

var selected_theme_id: String = "day_frontyard"; var selected_hero_id: String = "gardener"; var selected_brain_id: String = ""; var brain_state: Dictionary = {}; var difficulty_id: String = "normal"
var saved_shop_offers: Array[Dictionary] = []; var current_act: int = 1; var max_acts: int = TowerActConfig.TOTAL_ACTS
var current_wave: int = 1; var max_waves: int = 10
var run_lives: int = MAX_RUN_LIVES; var wave_start_lives: int = MAX_RUN_LIVES; var carryover_sun: int = 0
var damaged_mower_rows: Array[int] = []; var wave_mowers_used: int = 0
var cleared_acts: Array[int] = []; var boss_relics: Array[String] = []
var acquired_buff_log: Array[Dictionary] = []; var last_defeat_context: Dictionary = {}
var act_boss_pending_advance: bool = false
var brain_cells: int = 0; var player_level: int = 1; var pending_level_ups: int = 0
var xp_mult: float = 1.0; var starting_sun_bonus: int = 0
var gold: int = 35; var total_gold_earned: int = 0; var total_gold_spent: int = 0; var wave_yeti_gold: int = 0
var card_slots: int = BASE_CARD_SLOTS; var battle_loadout: Array[String] = []
var deck: Array[Dictionary] = []; var owned_items: Array[String] = []
var stats: Dictionary = {}; var flat_plant_bonuses: Dictionary = {}
var next_wave_mod: Dictionary = {}; var next_env_hazard: Dictionary = {}; var last_wave_settlement: Dictionary = {}
var locked_shop_offers: Array[Dictionary] = []
var free_rerolls: int = 0; var shop_reroll_count: int = 0
var shop_discount_mult: float = 1.0; var shop_offer_count: int = 4; var shop_heal_used: bool = false
var current_map: Dictionary = {}; var current_node_index: int = 0; var visited_nodes: Array = []; var path_history: Array = []
var permanent_upgrades: Dictionary = {}; var run_upgrades: Dictionary = {}; var unlocked_plants: Array = []; var inventory: Array = []
var zombie_hp_multiplier: float = 1.0; var zombie_speed_multiplier: float = 1.0; var environment_modifiers: Array = []
var total_zombies_killed: int = 0; var total_sun_collected: int = 0
var total_plants_placed: int = 0; var total_brain_cells: int = 0; var run_depth: int = 0; var last_run_victory: bool = false

const DIFFICULTY_TABLE := [
	{"waves": 2, "total_count": 8,  "hp_mult": 1.0,  "spd_mult": 1.0,  "weights": {"basic": 100}, "env": []},
	{"waves": 3, "total_count": 14, "hp_mult": 1.15, "spd_mult": 1.05, "weights": {"basic": 80, "flag": 20}, "env": []},
	{"waves": 3, "total_count": 20, "hp_mult": 1.32, "spd_mult": 1.10, "weights": {"basic": 65, "flag": 15, "cone": 20}, "env": ["low_sun"]},
	{"waves": 4, "total_count": 28, "hp_mult": 1.52, "spd_mult": 1.15, "weights": {"basic": 55, "flag": 15, "cone": 30}, "env": ["low_sun"]},
	{"waves": 4, "total_count": 40, "hp_mult": 1.80, "spd_mult": 1.20, "weights": {"basic": 45, "flag": 15, "cone": 40}, "env": ["low_sun"]},
]


func _ready() -> void: reset_run()
func reset_run() -> void: start_brotato_run("gardener", "day_frontyard", "normal")


func start_brotato_run(hero_id: String, theme_id: String, diff_id: String = "normal") -> void:
	selected_hero_id = hero_id; selected_brain_id = ""; brain_state = {}
	selected_theme_id = theme_id
	difficulty_id = diff_id
	saved_shop_offers.clear(); locked_shop_offers.clear()
	current_act = 1; max_acts = TowerActConfig.TOTAL_ACTS
	cleared_acts.clear(); boss_relics.clear(); acquired_buff_log.clear()
	last_defeat_context = {}; act_boss_pending_advance = false
	current_wave = 1; max_waves = MapGenerator.TOTAL_STEPS
	run_lives = clampi(int(DifficultyConfig.get_tier(diff_id).get("starting_lives", MAX_RUN_LIVES)), 1, MAX_RUN_LIVES); wave_start_lives = run_lives; carryover_sun = 0
	damaged_mower_rows.clear(); wave_mowers_used = 0
	brain_cells = 0; player_level = 1; pending_level_ups = 0; xp_mult = 1.0; starting_sun_bonus = 0
	card_slots = BASE_CARD_SLOTS; battle_loadout.clear()
	deck.clear(); owned_items.clear(); flat_plant_bonuses.clear(); last_wave_settlement = {}
	free_rerolls = 0; shop_reroll_count = 0; shop_discount_mult = 1.0; shop_offer_count = 4; shop_heal_used = false
	stats = {"damage_pct": 0.0, "attack_speed_pct": 0.0, "crit_chance": 0.0, "plant_hp_pct": 0.0, "sun_efficiency": 0.0, "harvesting": 0.0}

	var hero := DataRegistry.get_hero(hero_id)
	gold = EconomyService.get_starting_gold(hero, diff_id)
	total_gold_earned = gold; total_gold_spent = 0; wave_yeti_gold = 0
	if hero:
		xp_mult = hero.xp_mult; starting_sun_bonus = hero.starting_sun_bonus
		apply_stat_deltas(hero.stat_bonuses)
		for card in hero.initial_cards:
			add_plant_card(str(card.get("plant_id", "peashooter")), int(card.get("star", 1)), false)
	else:
		add_plant_card("peashooter", 1, false); add_plant_card("sunflower", 1, false)
	_sync_unlocked_plants()
	next_wave_mod = ShopService.roll_wave_mod(1, theme_id); next_env_hazard = EnvironmentService.roll_hazard(1, theme_id)
	current_map = {}; current_node_index = 0; visited_nodes = []; path_history = []
	run_upgrades = {}; inventory = []; run_depth = 0; apply_difficulty(0)
	total_zombies_killed = 0; total_sun_collected = 0; total_plants_placed = 0; total_brain_cells = 0; last_run_victory = false

func start_brain_run(brain_id: String, plant_ids: Array, theme_id: String, diff_id: String = "normal") -> void: BrainTraitService.init_run(self, brain_id, plant_ids, theme_id, diff_id)


func get_xp_for_next_level() -> int:
	return BrainExpService.get_exp_to_next_level(player_level, xp_mult)


func add_brain_cells(amount: int) -> Dictionary:
	var old_lv := player_level
	var old_cells := brain_cells
	if amount > 0:
		if "tree_wisdom_food" in owned_items: amount = int(round(float(amount) * 1.35))
		brain_cells += amount
		total_brain_cells += amount
		while brain_cells >= get_xp_for_next_level():
			brain_cells -= get_xp_for_next_level()
			player_level += 1
			pending_level_ups += 1
		EventBus.brain_changed.emit(brain_cells, amount)
	return {"old_level": old_lv, "new_level": player_level, "gained_levels": player_level - old_lv, "old_cells": old_cells, "new_cells": brain_cells, "added": amount}


func add_brains(amount: int) -> void: add_brain_cells(amount)
func can_afford_gold(cost: int) -> bool: return gold >= maxi(0, cost)

func add_gold(amount: int) -> void:
	if amount <= 0: return
	gold += amount; total_gold_earned += amount
	EventBus.gold_changed.emit(gold, amount)

func spend_gold(cost: int) -> bool:
	var c := maxi(0, cost)
	if gold < c: return false
	if c > 0:
		gold -= c; total_gold_spent += c
		EventBus.gold_changed.emit(gold, -c)
	return true


func apply_stat_deltas(mods: Dictionary) -> void:
	for k in mods:
		if str(k) == "all":
			var v := float(mods[k])
			for ak in ["damage_pct", "attack_speed_pct", "plant_hp_pct", "sun_efficiency"]:
				stats[ak] = float(stats.get(ak, 0.0)) + v
		else:
			stats[k] = float(stats.get(k, 0.0)) + float(mods[k])


func find_plant_slot(plant_id: String) -> int: return PlantGrowthService.find_plant_slot(deck, plant_id)
func can_merge_plant(plant_id: String, _star: int = 1) -> int: return can_upgrade_plant(plant_id)
func resolve_deck_slot(slot_idx: int) -> Dictionary: return PlantGrowthService.resolve_slot_effective(deck, slot_idx)
func cycle_imitater_target(slot_idx: int) -> String: return PlantGrowthService.cycle_imitater_target(deck, slot_idx)

func can_upgrade_plant(plant_id: String) -> int:
	var idx := find_plant_slot(plant_id)
	return idx if (idx >= 0 and int(deck[idx].get("star", 1)) < PlantGrowthService.MAX_TIER) else -1

func add_card_slots(delta: int) -> int:
	if delta <= 0: return 0
	var before := card_slots
	card_slots = clampi(card_slots + delta, BASE_CARD_SLOTS, MAX_CARD_SLOTS)
	var gained := card_slots - before
	if gained > 0:
		battle_loadout = LoadoutService.sanitize_loadout(deck, battle_loadout, card_slots)
		record_buff_acquired("卡槽扩容 +%d" % gained, "出战卡槽上限提升至 %d/%d" % [card_slots, MAX_CARD_SLOTS], "slot")
	return gained
func get_battle_deck() -> Array[Dictionary]: return LoadoutService.resolve_battle_deck(deck, battle_loadout, card_slots)
func resolve_battle_slot(slot_idx: int) -> Dictionary: return LoadoutService.resolve_battle_slot(deck, battle_loadout, card_slots, slot_idx)
func set_battle_loadout(ids: Array) -> void: battle_loadout = LoadoutService.sanitize_loadout(deck, ids, card_slots)
func acquire_item(it: ItemData) -> int:
	if it == null: return 0
	owned_items.append(it.item_id)
	apply_stat_deltas(it.stat_mods)
	var gained := add_card_slots(it.slot_bonus)
	record_buff_acquired(it.item_name, it.description, "item")
	return gained

func add_plant_card(plant_id: String, star: int = 1, _allow_merge: bool = true) -> String:
	var res := PlantGrowthService.apply_card_to_deck(deck, plant_id, star, MAX_ROSTER_SIZE)
	var cells := int(res.get("brain_cells", 0))
	if cells > 0: add_brain_cells(cells)
	var st := str(res.get("status", "full"))
	if st == "max_overflow": add_gold(EconomyService.MAX_OVERFLOW_GOLD)
	elif st in ["added", "upgraded", "exp_added"]:
		var pd := DataRegistry.get_plant(plant_id)
		record_buff_acquired(pd.plant_name if pd else plant_id, "植物收集/进阶", "plant")
	battle_loadout = LoadoutService.on_plant_added(deck, battle_loadout, plant_id, card_slots)
	_sync_unlocked_plants()
	return st

func _calc_slot_refund_gold(slot: Dictionary) -> int:
	var pd := DataRegistry.get_plant(str(slot.get("plant_id", "")))
	var base_p := pd.shop_price if pd != null else 28
	return EconomyService.get_plant_refund_gold(base_p, int(slot.get("star", 1)), int(slot.get("exp", 0)))

func replace_plant_slot(replace_idx: int, plant_id: String, star: int = 1) -> Dictionary:
	if replace_idx < 0 or replace_idx >= deck.size(): return {"ok": false}
	var old_gold := _calc_slot_refund_gold(deck[replace_idx])
	var res := PlantGrowthService.replace_slot_in_deck(deck, replace_idx, plant_id, star)
	if not bool(res.get("ok", false)): return res
	var refund := int(res.get("refund", 0))
	battle_loadout = LoadoutService.sanitize_loadout(deck, battle_loadout, card_slots)
	_sync_unlocked_plants()
	if old_gold > 0: add_gold(old_gold)
	res["gold_refund"] = old_gold; res["exp_refund"] = refund
	if refund > 0: res["exp_result"] = add_brain_cells(refund)
	return res

func decompose_deck_slot(idx: int) -> Dictionary:
	if deck.size() <= 1 or idx < 0 or idx >= deck.size(): return {}
	var slot: Dictionary = deck[idx]
	var gain := PlantGrowthService.get_decompose_exp(int(slot.get("star", 1)), int(slot.get("exp", 0)))
	var gold_gain := _calc_slot_refund_gold(slot)
	deck.remove_at(idx)
	PlantGrowthService.sanitize_imitater_targets(deck)
	battle_loadout = LoadoutService.sanitize_loadout(deck, battle_loadout, card_slots)
	_sync_unlocked_plants()
	if gold_gain > 0: add_gold(gold_gain)
	var res := add_brain_cells(gain)
	res["gold_refund"] = gold_gain; res["exp_refund"] = gain
	return res

func _sync_unlocked_plants() -> void:
	unlocked_plants.clear()
	for slot in deck:
		var pid := str(slot.get("plant_id", ""))
		if pid != "" and pid not in unlocked_plants: unlocked_plants.append(pid)

func get_flat_plant_bonus(plant_id: String, stat: String) -> float:
	return float(flat_plant_bonuses[plant_id].get(stat, 0.0)) if flat_plant_bonuses.has(plant_id) else 0.0


func apply_difficulty(depth: int) -> void:
	var cfg: Dictionary = DIFFICULTY_TABLE[clampi(depth, 0, DIFFICULTY_TABLE.size() - 1)]
	zombie_hp_multiplier = cfg.get("hp_mult", 1.0); zombie_speed_multiplier = cfg.get("spd_mult", 1.0)
	environment_modifiers = cfg.get("env", []).duplicate()
func get_difficulty_config() -> Dictionary: return DIFFICULTY_TABLE[clampi(run_depth, 0, DIFFICULTY_TABLE.size() - 1)]
func has_environment(modifier: String) -> bool: return modifier in environment_modifiers
func get_upgrade_value(_plant_id: String, _stat: String) -> float: return 1.0
func add_permanent_upgrade(_plant_id: String, _stat: String, _value: float) -> void: pass
func unlock_plant(plant_id: String) -> void: add_plant_card(plant_id, 1, true)
func add_item(item_id: String) -> void: owned_items.append(item_id)

func add_upgrade(plant_id: String, stat: String, value: float) -> void:
	if stat == "sun_cost":
		if not flat_plant_bonuses.has(plant_id): flat_plant_bonuses[plant_id] = {}
		flat_plant_bonuses[plant_id]["sun_cost"] = float(flat_plant_bonuses[plant_id].get("sun_cost", 0.0)) + value
	elif stat == "all": apply_stat_deltas({"damage_pct": value, "attack_speed_pct": value * 0.6, "plant_hp_pct": value})
	elif stat in StatPipeline.STAT_KEYS: apply_stat_deltas({stat: value})

func ensure_map_initialized() -> Array:
	if current_map.is_empty():
		var layers := MapGenerator.generate_run_map(selected_theme_id, 0, difficulty_id, current_act)
		if layers.size() > 0 and layers[0].size() > 0:
			var start_node: MapNode = layers[0][0]; start_node.is_visited = true
			current_map = {"layers": layers, "current_layer": 0, "current_node": start_node, "pending_node": null}
			path_history = [start_node]
	return current_map.get("layers", [])
func get_current_map_node() -> MapNode: return current_map.get("current_node", null) as MapNode
func get_pending_map_node() -> MapNode: return current_map.get("pending_node", null) as MapNode
func get_current_layer() -> int: return int(current_map.get("current_layer", 0))
func get_global_floor() -> int: return current_wave if current_map.is_empty() else ((current_act - 1) * MapGenerator.TOTAL_STEPS + get_current_layer())
func get_total_floors() -> int: return max_waves if current_map.is_empty() else (max_acts * MapGenerator.TOTAL_STEPS)

func select_pending_node(node: MapNode) -> void:
	ensure_map_initialized()
	current_map["pending_node"] = node
	current_wave = maxi(1, node.wave_num if node.wave_num > 0 else node.col)
	if not node.wave_mod.is_empty(): next_wave_mod = node.wave_mod.duplicate(true)
	if not node.env_hazard.is_empty(): next_env_hazard = node.env_hazard.duplicate(true)
	visited_nodes.append(node)

func complete_pending_node() -> bool:
	var pending := current_map.get("pending_node", null) as MapNode
	if pending == null: return false
	pending.is_visited = true; pending.is_available = false
	current_map["current_node"] = pending; current_map["current_layer"] = pending.col
	current_map["pending_node"] = null; path_history.append(pending); current_node_index += 1
	return true

func record_buff_acquired(title: String, detail: String, kind: String = "buff") -> void:
	acquired_buff_log.append({"title": title, "detail": detail, "kind": kind, "floor": get_global_floor()})
	if acquired_buff_log.size() > 24: acquired_buff_log.remove_at(0)

func apply_boss_relic(relic_id: String) -> Dictionary:
	return TowerActConfig.apply_boss_relic(self, relic_id)

func advance_to_next_act() -> bool:
	if not (current_act in cleared_acts): cleared_acts.append(current_act)
	if current_act >= max_acts: return false
	current_act += 1
	act_boss_pending_advance = false
	last_wave_settlement = {}
	heal_run_lives(1); repair_all_mowers()
	current_map.clear(); visited_nodes.clear(); path_history.clear()
	ensure_map_initialized()
	return true

func is_boss_completed() -> bool:
	var cur := get_current_map_node()
	return cur != null and cur.node_type == MapNode.NodeType.BOSS
func consume_carryover_sun() -> int:
	var v := carryover_sun; carryover_sun = 0; return v
func record_battle_outcome(rem_lives: int, rem_sun: int) -> void:
	run_lives = clampi(rem_lives, 0, MAX_RUN_LIVES)
	carryover_sun = mini(BrainTraitService.get_carryover_sun_cap(self), int(floor(float(maxi(0, rem_sun)) * 0.15)))
func heal_run_lives(amount: int) -> int:
	var before := run_lives; run_lives = clampi(run_lives + amount, 0, MAX_RUN_LIVES); return run_lives - before
func mark_mower_damaged(row: int) -> void:
	wave_mowers_used += 1
	if row >= 0 and row < GridManager.ROWS and not (row in damaged_mower_rows): damaged_mower_rows.append(row)
func repair_all_mowers() -> int:
	var n := damaged_mower_rows.size(); damaged_mower_rows.clear(); return n
