extends Node




const BASE_CARD_SLOTS: = 6
const MAX_CARD_SLOTS: = 12
const MAX_DECK_SIZE: = 12
const MAX_ROSTER_SIZE: = 24
const MAX_RUN_LIVES: = 5
const DEFAULT_PLANTS: = ["peashooter", "sunflower", "wallnut", "snow_pea"]

var selected_theme_id: String = "day_frontyard"; var selected_hero_id: String = "gardener"; var selected_brain_id: String = ""; var brain_state: Dictionary = {}; var run_modifiers: Dictionary = {}; var difficulty_id: String = "normal"; var run_seed: int = 0; var rng_counters: Dictionary = {}
var saved_shop_offers: Array[Dictionary] = []; var current_act: int = 1; var max_acts: int = TowerActConfig.TOTAL_ACTS
var current_wave: int = 1; var max_waves: int = 10
var run_lives: int = MAX_RUN_LIVES; var wave_start_lives: int = MAX_RUN_LIVES; var carryover_sun: int = 0
var damaged_mower_rows: Array[int] = []; var wave_mowers_used: int = 0
var cleared_acts: Array[int] = []; var boss_relics: Array[String] = []
var acquired_buff_log: Array[Dictionary] = []; var last_defeat_context: Dictionary = {}
var act_boss_pending_advance: bool = false
var brain_cells: int = 0; var player_level: int = 1; var pending_level_ups: int = 0; var brain_traits: Array[String] = []
var xp_mult: float = 1.0; var starting_sun_bonus: int = 0
var telemetry_state: Dictionary = {}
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

const DIFFICULTY_TABLE: = [
	{"waves": 2, "total_count": 8, "hp_mult": 1.0, "spd_mult": 1.0, "weights": {"basic": 100}, "env": []}, 
	{"waves": 3, "total_count": 14, "hp_mult": 1.15, "spd_mult": 1.05, "weights": {"basic": 80, "flag": 20}, "env": []}, 
	{"waves": 3, "total_count": 20, "hp_mult": 1.32, "spd_mult": 1.1, "weights": {"basic": 65, "flag": 15, "cone": 20}, "env": ["low_sun"]}, 
	{"waves": 4, "total_count": 28, "hp_mult": 1.52, "spd_mult": 1.15, "weights": {"basic": 55, "flag": 15, "cone": 30}, "env": ["low_sun"]}, 
	{"waves": 4, "total_count": 40, "hp_mult": 1.8, "spd_mult": 1.2, "weights": {"basic": 45, "flag": 15, "cone": 40}, "env": ["low_sun"]}, 
]


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset_run()

func _notification(what: int) -> void :
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		UnlockService.flush()

func _input(event: InputEvent) -> void :
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F10:
		BugReportExporter.export_and_notify(get_tree())
		get_viewport().set_input_as_handled()
func reset_run() -> void : start_brotato_run("gardener", "day_frontyard", "normal")


func start_brotato_run(hero_id: String, theme_id: String, diff_id: String = "normal", seed_val: int = 0) -> void :
	telemetry_state = {}
	RunRngService.reset_run_rng(self, seed_val);BattleMetricsService.reset_run_history();selected_hero_id = hero_id;selected_brain_id = "";brain_state = {};run_modifiers = {}
	selected_theme_id = theme_id
	difficulty_id = diff_id
	saved_shop_offers.clear();locked_shop_offers.clear()
	current_act = 1;max_acts = TowerActConfig.TOTAL_ACTS
	RunTimeService.ensure_state(self)
	cleared_acts.clear();boss_relics.clear();acquired_buff_log.clear()
	last_defeat_context = {};act_boss_pending_advance = false
	current_wave = 1;max_waves = MapGenerator.TOTAL_STEPS
	run_lives = clampi(int(DifficultyConfig.get_tier(diff_id).get("starting_lives", MAX_RUN_LIVES)), 1, MAX_RUN_LIVES);wave_start_lives = run_lives;carryover_sun = 0
	damaged_mower_rows.clear();wave_mowers_used = 0
	brain_cells = 0;player_level = 1;pending_level_ups = 0;brain_traits.clear();xp_mult = 1.0;starting_sun_bonus = 0
	card_slots = BASE_CARD_SLOTS;battle_loadout.clear()
	deck.clear();owned_items.clear();flat_plant_bonuses.clear();last_wave_settlement = {}
	free_rerolls = 0;shop_reroll_count = 0;shop_discount_mult = 1.0;shop_offer_count = 4;shop_heal_used = false
	stats = {"damage_pct": 0.0, "attack_speed_pct": 0.0, "crit_chance": 0.0, "plant_hp_pct": 0.0, "sun_efficiency": 0.0, "harvesting": 0.0}

	var hero: = DataRegistry.get_hero(hero_id)
	gold = EconomyService.get_starting_gold(hero, diff_id)
	total_gold_earned = gold;total_gold_spent = 0;wave_yeti_gold = 0
	if hero:
		xp_mult = hero.xp_mult;starting_sun_bonus = hero.starting_sun_bonus
		apply_stat_deltas(hero.stat_bonuses)
		for card in hero.initial_cards:
			add_plant_card(str(card.get("plant_id", "peashooter")), int(card.get("star", 1)), false)
	else:
		add_plant_card("peashooter", 1, false);add_plant_card("sunflower", 1, false)
	_sync_unlocked_plants()
	next_wave_mod = ShopService.roll_wave_mod(1, theme_id, RunRngService.next_for_run(self, "wave_mod", 1));next_env_hazard = EnvironmentService.roll_hazard(1, theme_id)
	current_map = {};current_node_index = 0;visited_nodes = [];path_history = []
	run_upgrades = {};inventory = [];run_depth = 0;apply_difficulty(0)
	total_zombies_killed = 0;total_sun_collected = 0;total_plants_placed = 0;total_brain_cells = 0;last_run_victory = false

func start_brain_run(brain_id: String, plant_ids: Array, theme_id: String, diff_id: String = "normal", seed_val: int = 0) -> void : BrainTraitService.init_run(self, brain_id, plant_ids, theme_id, diff_id, seed_val)


func get_xp_for_next_level() -> int:
	return BrainExpService.get_exp_to_next_level(player_level, xp_mult)


func add_brain_cells(amount: int) -> Dictionary:
	var old_lv: = player_level
	var old_cells: = brain_cells
	if amount > 0:
		if "tree_wisdom_food" in owned_items: amount = int(round(float(amount) * 1.25))
		brain_cells += amount
		total_brain_cells += amount
		while brain_cells >= get_xp_for_next_level():
			brain_cells -= get_xp_for_next_level()
			player_level += 1
			pending_level_ups += 1
		EventBus.brain_changed.emit(brain_cells, amount)
	return {"old_level": old_lv, "new_level": player_level, "gained_levels": player_level - old_lv, "old_cells": old_cells, "new_cells": brain_cells, "added": amount}


func add_brains(amount: int) -> void : add_brain_cells(amount)
func can_afford_gold(cost: int) -> bool: return gold >= maxi(0, cost)

func add_gold(amount: int) -> void :
	if amount <= 0: return
	gold += amount;total_gold_earned += amount;UnlockService.add_stat("total_gold_earned", amount, false)
	EventBus.gold_changed.emit(gold, amount)

func spend_gold(cost: int) -> bool:
	var c: = maxi(0, cost)
	if gold < c: return false
	if c > 0:
		gold -= c;total_gold_spent += c
		EventBus.gold_changed.emit(gold, - c)
	return true


func apply_stat_deltas(mods: Dictionary) -> void : RunDataDeckHelper.apply_stat_deltas(self, mods)
func find_plant_slot(plant_id: String) -> int: return PlantGrowthService.find_plant_slot(deck, plant_id)
func can_merge_plant(plant_id: String, _star: int = 1) -> int: return can_upgrade_plant(plant_id)
func resolve_deck_slot(slot_idx: int) -> Dictionary: return PlantGrowthService.resolve_slot_effective(deck, slot_idx)
func cycle_imitater_target(slot_idx: int) -> String: return PlantGrowthService.cycle_imitater_target(deck, slot_idx)
func can_upgrade_plant(plant_id: String) -> int:
	var idx: = find_plant_slot(plant_id)
	return idx if (idx >= 0 and int(deck[idx].get("star", 1)) < PlantGrowthService.MAX_TIER) else -1
func add_card_slots(delta: int) -> int: return RunDataDeckHelper.add_card_slots(self, delta, BASE_CARD_SLOTS, MAX_CARD_SLOTS)
func get_battle_deck() -> Array[Dictionary]: return LoadoutService.resolve_battle_deck(deck, battle_loadout, card_slots)
func resolve_battle_slot(slot_idx: int) -> Dictionary: return LoadoutService.resolve_battle_slot(deck, battle_loadout, card_slots, slot_idx)
func set_battle_loadout(ids: Array) -> void : battle_loadout = LoadoutService.sanitize_loadout(deck, ids, card_slots)
func acquire_item(it: ItemData) -> int: return RunDataDeckHelper.acquire_item(self, it)
func add_plant_card(plant_id: String, star: int = 1, _allow_merge: bool = true) -> String: return RunDataDeckHelper.add_plant_card(self, plant_id, star, MAX_ROSTER_SIZE)
func _calc_slot_refund_gold(slot: Dictionary) -> int: return RunDataDeckHelper.calc_slot_refund_gold(slot)
func replace_plant_slot(replace_idx: int, plant_id: String, star: int = 1) -> Dictionary: return RunDataDeckHelper.replace_plant_slot(self, replace_idx, plant_id, star)
func decompose_deck_slot(idx: int) -> Dictionary: return RunDataDeckHelper.decompose_deck_slot(self, idx)

func _sync_unlocked_plants() -> void :
	unlocked_plants.clear()
	for slot in deck:
		var pid: = str(slot.get("plant_id", ""))
		if pid != "" and pid not in unlocked_plants: unlocked_plants.append(pid)

func get_flat_plant_bonus(plant_id: String, stat: String) -> float:
	return float(flat_plant_bonuses[plant_id].get(stat, 0.0)) if flat_plant_bonuses.has(plant_id) else 0.0


func apply_difficulty(depth: int) -> void :
	var cfg: Dictionary = DIFFICULTY_TABLE[clampi(depth, 0, DIFFICULTY_TABLE.size() - 1)]
	zombie_hp_multiplier = cfg.get("hp_mult", 1.0);zombie_speed_multiplier = cfg.get("spd_mult", 1.0)
	environment_modifiers = cfg.get("env", []).duplicate()
func get_difficulty_config() -> Dictionary: return DIFFICULTY_TABLE[clampi(run_depth, 0, DIFFICULTY_TABLE.size() - 1)]
func has_environment(modifier: String) -> bool: return modifier in environment_modifiers
func get_upgrade_value(_plant_id: String, _stat: String) -> float: return 1.0
func add_permanent_upgrade(_plant_id: String, _stat: String, _value: float) -> void : pass
func unlock_plant(plant_id: String) -> void : add_plant_card(plant_id, 1, true)
func add_item(item_id: String) -> void : owned_items.append(item_id)

func add_upgrade(plant_id: String, stat: String, value: float) -> void :
	if stat == "sun_cost":
		if not flat_plant_bonuses.has(plant_id): flat_plant_bonuses[plant_id] = {}
		flat_plant_bonuses[plant_id]["sun_cost"] = float(flat_plant_bonuses[plant_id].get("sun_cost", 0.0)) + value
	elif stat == "all": apply_stat_deltas({"damage_pct": value, "attack_speed_pct": value * 0.6, "plant_hp_pct": value})
	elif stat in StatPipeline.STAT_KEYS: apply_stat_deltas({stat: value})

func ensure_map_initialized() -> Array: return RunDataDeckHelper.ensure_map_initialized(self)
func get_current_map_node() -> MapNode: return current_map.get("current_node", null) as MapNode
func get_pending_map_node() -> MapNode: return current_map.get("pending_node", null) as MapNode
func get_current_layer() -> int: return int(current_map.get("current_layer", 0))
func get_global_floor() -> int: return current_wave if current_map.is_empty() else EndingRouteService.get_global_floor(current_act, get_current_layer())
func get_total_floors() -> int: return max_waves if current_map.is_empty() else EndingRouteService.get_total_floors(max_acts)
func select_pending_node(node: MapNode) -> void : RunDataDeckHelper.select_pending_node(self, node)
func complete_pending_node() -> bool: return RunDataDeckHelper.complete_pending_node(self)

func record_buff_acquired(title: String, detail: String, kind: String = "buff") -> void :
	acquired_buff_log.append({"title": title, "detail": detail, "kind": kind, "floor": get_global_floor()})
	if acquired_buff_log.size() > 24: acquired_buff_log.remove_at(0)

func apply_boss_relic(relic_id: String) -> Dictionary:
	UnlockService.mark_discovered("relic", relic_id, true, false)
	return TowerActConfig.apply_boss_relic(self, relic_id)

func advance_to_next_act() -> bool:
	if not (current_act in cleared_acts): cleared_acts.append(current_act)
	if current_act >= max_acts: return false
	current_act += 1
	RunTimeService.advance_to_next_morning(self, current_act)
	act_boss_pending_advance = false
	last_wave_settlement = {}
	heal_run_lives(1);repair_all_mowers()
	current_map.clear();visited_nodes.clear();path_history.clear()
	BossCurseService.apply_post_boss_transition(self, RunMetaHelper.get_act_boss_id(self))
	SecretSeedService.on_act_advance(self, current_act)
	ensure_map_initialized()
	return true

func is_boss_completed() -> bool:
	var cur: = get_current_map_node()
	return cur != null and cur.is_act_boss()
func consume_carryover_sun() -> int:
	var v: = carryover_sun;carryover_sun = 0;return v
func record_battle_outcome(rem_lives: int, rem_sun: int) -> void :
	run_lives = clampi(rem_lives, 0, RunModifierHelper.get_max_lives(self))
	carryover_sun = mini(BrainTraitService.get_carryover_sun_cap(self), int(floor(float(maxi(0, rem_sun)) * 0.15)))
func heal_run_lives(amount: int) -> int:
	var before: = run_lives;run_lives = clampi(run_lives + amount, 0, RunModifierHelper.get_max_lives(self));return run_lives - before
func mark_mower_damaged(row: int) -> void :
	wave_mowers_used += 1
	if row >= 0 and row < GridManager.ROWS and not (row in damaged_mower_rows) and not (row in RunModifierHelper.get_removed_mower_rows(self)): damaged_mower_rows.append(row)
func repair_all_mowers() -> int:
	var n: = damaged_mower_rows.size();damaged_mower_rows.clear();return n
