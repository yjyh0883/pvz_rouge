extends RefCounted
class_name TravelSaveService

## 旅行无尽模式独立存档与恢复服务（完全隔离 user://pvz_active_run.json，零 Autoload 静态引用）

const SAVE_FILE := "user://pvz_travel_run.json"


static func has_saved_travel() -> bool:
	if not FileAccess.file_exists(SAVE_FILE):
		return false
	var f := FileAccess.open(SAVE_FILE, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return false
	var d := parsed as Dictionary
	var rm: Variant = d.get("run_modifiers", {})
	var tr: Variant = (rm as Dictionary).get("travel", {}) if rm is Dictionary else {}
	return int(d.get("version", 0)) == 1 and tr is Dictionary and bool((tr as Dictionary).get("active", false))


static func get_saved_summary() -> Dictionary:
	var f := FileAccess.open(SAVE_FILE, FileAccess.READ) if FileAccess.file_exists(SAVE_FILE) else null
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return {}
	var d := parsed as Dictionary
	var rm: Dictionary = d.get("run_modifiers", {}) as Dictionary if d.get("run_modifiers") is Dictionary else {}
	var tr: Dictionary = rm.get("travel", {}) as Dictionary if rm.get("travel") is Dictionary else {}
	return {
		"round": int(tr.get("round", 1)),
		"max_cleared_round": int(tr.get("max_cleared_round", 0)),
		"scene_id": str(tr.get("scene_id", "sun_frontyard")),
		"brain_id": str(d.get("selected_brain_id", "")),
		"hero_id": str(d.get("selected_hero_id", "gardener")),
		"difficulty_id": str(d.get("difficulty_id", "normal")),
		"run_lives": int(d.get("run_lives", 5)),
		"player_level": int(d.get("player_level", 1)),
		"plant_count": (tr.get("board_snapshot", []) as Array).size() if tr.get("board_snapshot") is Array else 0,
	}


static func clear_save() -> void:
	if FileAccess.file_exists(SAVE_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_FILE))


static func save_travel(rd: Node) -> bool:
	if rd == null:
		return false
	var rm: Variant = rd.get("run_modifiers")
	if not (rm is Dictionary) or not bool(((rm as Dictionary).get("travel", {}) as Dictionary).get("active", false)):
		return false
	var serialized_locked: Array = []
	if rd.get("locked_shop_offers") is Array:
		for lo in (rd.get("locked_shop_offers") as Array):
			if lo is Dictionary:
				serialized_locked.append((lo as Dictionary).duplicate(true))
	var serialized_offers: Array = []
	if rd.get("saved_shop_offers") is Array:
		for o in (rd.get("saved_shop_offers") as Array):
			if o is Dictionary:
				serialized_offers.append((o as Dictionary).duplicate(true))
	var data := {
		"version": 1,
		"telemetry": RunTelemetryService.save_state(rd),
		"selected_hero_id": str(rd.get("selected_hero_id")),
		"selected_brain_id": str(rd.get("selected_brain_id")),
		"brain_state": (rd.get("brain_state") as Dictionary).duplicate(true),
		"selected_theme_id": str(rd.get("selected_theme_id")),
		"difficulty_id": str(rd.get("difficulty_id")),
		"run_seed": int(rd.get("run_seed")),
		"rng_counters": (rd.get("rng_counters") as Dictionary).duplicate(true),
		"current_act": int(rd.get("current_act")),
		"max_acts": int(rd.get("max_acts")),
		"cleared_acts": (rd.get("cleared_acts") as Array).duplicate(true),
		"boss_relics": (rd.get("boss_relics") as Array).duplicate(true),
		"acquired_buff_log": (rd.get("acquired_buff_log") as Array).duplicate(true),
		"current_wave": int(rd.get("current_wave")),
		"max_waves": int(rd.get("max_waves")),
		"run_lives": int(rd.get("run_lives")),
		"wave_start_lives": int(rd.get("wave_start_lives")),
		"carryover_sun": int(rd.get("carryover_sun")),
		"brain_cells": int(rd.get("brain_cells")),
		"player_level": int(rd.get("player_level")),
		"pending_level_ups": int(rd.get("pending_level_ups")),
		"brain_traits": (rd.get("brain_traits") as Array).duplicate(false),
		"xp_mult": float(rd.get("xp_mult")),
		"starting_sun_bonus": int(rd.get("starting_sun_bonus")),
		"gold": int(rd.get("gold")),
		"total_gold_earned": int(rd.get("total_gold_earned")),
		"total_gold_spent": int(rd.get("total_gold_spent")),
		"card_slots": int(rd.get("card_slots")),
		"battle_loadout": (rd.get("battle_loadout") as Array).duplicate(true),
		"deck": (rd.get("deck") as Array).duplicate(true),
		"owned_items": (rd.get("owned_items") as Array).duplicate(true),
		"damaged_mower_rows": (rd.get("damaged_mower_rows") as Array).duplicate(true),
		"stats": (rd.get("stats") as Dictionary).duplicate(true),
		"flat_plant_bonuses": (rd.get("flat_plant_bonuses") as Dictionary).duplicate(true),
		"run_upgrades": (rd.get("run_upgrades") as Dictionary).duplicate(true),
		"run_modifiers": (rm as Dictionary).duplicate(true),
		"free_rerolls": int(rd.get("free_rerolls")),
		"shop_reroll_count": int(rd.get("shop_reroll_count")),
		"shop_discount_mult": float(rd.get("shop_discount_mult")),
		"shop_offer_count": int(rd.get("shop_offer_count")),
		"shop_heal_used": bool(rd.get("shop_heal_used")),
		"locked_shop_offers": serialized_locked,
		"saved_shop_offers": serialized_offers,
		"last_wave_settlement": (rd.get("last_wave_settlement") as Dictionary).duplicate(true),
		"total_zombies_killed": int(rd.get("total_zombies_killed")),
		"total_sun_collected": int(rd.get("total_sun_collected")),
		"total_plants_placed": int(rd.get("total_plants_placed")),
		"total_brain_cells": int(rd.get("total_brain_cells")),
	}
	var f := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


static func load_into_run_data(rd: Node) -> bool:
	var f := FileAccess.open(SAVE_FILE, FileAccess.READ) if FileAccess.file_exists(SAVE_FILE) else null
	if f == null or rd == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return false
	var d := parsed as Dictionary
	if int(d.get("version", 0)) != 1:
		return false
	for k in ["selected_hero_id", "selected_brain_id", "selected_theme_id", "difficulty_id", "run_seed", "current_act", "max_acts",
		"current_wave", "max_waves", "run_lives", "wave_start_lives", "carryover_sun", "brain_cells", "player_level",
		"pending_level_ups", "xp_mult", "starting_sun_bonus", "gold", "total_gold_earned", "total_gold_spent", "card_slots",
		"free_rerolls", "shop_reroll_count", "shop_discount_mult", "shop_offer_count", "shop_heal_used",
		"total_zombies_killed", "total_sun_collected", "total_plants_placed", "total_brain_cells"]:
		if d.has(k):
			rd.set(k, d[k])
	var ca_typed: Array[int] = []
	for ca in d.get("cleared_acts", []): ca_typed.append(int(ca))
	rd.set("cleared_acts", ca_typed)
	var br_typed: Array[String] = []
	for br in d.get("boss_relics", []): br_typed.append(str(br))
	rd.set("boss_relics", br_typed)
	var bt_typed: Array[String] = []
	for bt in d.get("brain_traits", []): bt_typed.append(str(bt))
	rd.set("brain_traits", bt_typed)
	var bl_typed: Array[Dictionary] = []
	for bl in d.get("acquired_buff_log", []):
		if bl is Dictionary: bl_typed.append((bl as Dictionary).duplicate(true))
	rd.set("acquired_buff_log", bl_typed)
	var deck_typed: Array[Dictionary] = []
	for s in d.get("deck", []):
		if s is Dictionary:
			deck_typed.append(PlantGrowthService.normalize_slot(s as Dictionary))
	PlantGrowthService.sanitize_imitater_targets(deck_typed)
	rd.set("deck", deck_typed)
	var lo_raw: Array = d.get("battle_loadout", []) if d.get("battle_loadout") is Array else []
	rd.set("battle_loadout", LoadoutService.sanitize_loadout(deck_typed, lo_raw, int(rd.get("card_slots"))))
	var items_typed: Array[String] = []
	for it in d.get("owned_items", []): items_typed.append(str(it))
	rd.set("owned_items", items_typed)
	var mowers_typed: Array[int] = []
	for mr in d.get("damaged_mower_rows", []): mowers_typed.append(int(mr))
	rd.set("damaged_mower_rows", mowers_typed)
	for dk in ["stats", "flat_plant_bonuses", "run_upgrades", "brain_state", "run_modifiers", "rng_counters", "last_wave_settlement"]:
		if d.has(dk) and d[dk] is Dictionary:
			rd.set(dk, (d[dk] as Dictionary).duplicate(true))
	for ak in ["locked_shop_offers", "saved_shop_offers"]:
		var arr_typed: Array[Dictionary] = []
		for o in d.get(ak, []):
			if o is Dictionary: arr_typed.append((o as Dictionary).duplicate(true))
		rd.set(ak, arr_typed)
	rd.set("current_map", {})
	rd.set("visited_nodes", [])
	rd.set("path_history", [])
	RunTelemetryService.resume(rd, d.get("telemetry", {}))
	rd.call("_sync_unlocked_plants")
	return true
