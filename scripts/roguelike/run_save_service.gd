extends RefCounted
class_name RunSaveService

const SAVE_FILE: = "user://pvz_active_run.json"
static var active_save_path: String = SAVE_FILE
static var legacy_backup_path: String = LegacyRunCompatService.BACKUP_PATH
static func _is_valid_run_json(txt: String) -> bool:
	var p: Variant = JSON.parse_string(txt)
	return p is Dictionary and int((p as Dictionary).get("version", 0)) == 1

static func has_saved_run() -> bool:
	return SaveStorageHelper.read_text_with_backup(active_save_path, _is_valid_run_json) != ""

static func get_legacy_status() -> Dictionary:
	var raw := SaveStorageHelper.read_text_with_backup(active_save_path, _is_valid_run_json)
	var legacy := LegacyRunCompatService.is_legacy_text(raw)
	return {"legacy": legacy, "backed_up": LegacyRunCompatService.backup_legacy(raw, legacy_backup_path) if legacy else false}

static func discard_legacy_run() -> bool:
	var status := get_legacy_status()
	if not bool(status.get("legacy", false)) or not bool(status.get("backed_up", false)): return false
	SaveStorageHelper.remove_with_backup(active_save_path)
	return not has_saved_run()


static func get_saved_summary() -> Dictionary:
	var raw: = SaveStorageHelper.read_text_with_backup(active_save_path, _is_valid_run_json)
	var parsed: Variant = JSON.parse_string(raw) if raw != "" else null
	if not (parsed is Dictionary):
		return {}
	var d: = parsed as Dictionary
	var cmap: Dictionary = d.get("map", {})
	var act_i: = int(d.get("current_act", 1))
	var max_a: = int(d.get("max_acts", TowerActConfig.TOTAL_ACTS))
	var per_act: = int(d.get("max_waves", 7))
	var cur_l: = int(cmap.get("current_layer", 0))
	return {
		"hero_id": str(d.get("selected_hero_id", "gardener")), "brain_id": str(d.get("selected_brain_id", "")), 
		"difficulty_id": str(d.get("difficulty_id", "normal")), 
		"current_act": act_i, "max_acts": max_a, 
		"current_layer": cur_l, "max_waves": per_act, 
		"global_floor": (act_i - 1) * per_act + cur_l, "total_floors": max_a * per_act, 
		"act_name": str(TowerActConfig.get_act(act_i)["name"]), 
		"run_lives": int(d.get("run_lives", 5)), 
		"player_level": int(d.get("player_level", 1)), 
		"resume_scene": str(d.get("resume_scene", "res://scenes/level_select.tscn")), 
	}


static func clear_save() -> void :
	if not bool(get_legacy_status().get("legacy", false)): SaveStorageHelper.remove_with_backup(active_save_path)


static func save_run(run_data: Node, resume_scene: String, shop_offers: Array = []) -> bool:
	if run_data == null or bool(get_legacy_status().get("legacy", false)):
		return false
	var cmap: Dictionary = run_data.get("current_map") if run_data.get("current_map") is Dictionary else {}
	if cmap.is_empty():
		return false

	var serialized_offers: Array = []
	for o in shop_offers:
		if o is Dictionary:
			serialized_offers.append((o as Dictionary).duplicate(true))

	var serialized_locked: Array = []
	if run_data.get("locked_shop_offers") is Array:
		for lo in (run_data.get("locked_shop_offers") as Array):
			if lo is Dictionary:
				serialized_locked.append((lo as Dictionary).duplicate(true))

	var data: = {
		"version": 1, 
		"telemetry": RunTelemetryService.save_state(run_data), 
		"resume_scene": resume_scene, 
		"selected_hero_id": str(run_data.get("selected_hero_id")), 
		"selected_brain_id": str(run_data.get("selected_brain_id")), 
		"brain_state": (run_data.get("brain_state") as Dictionary).duplicate(true), 
		"selected_theme_id": str(run_data.get("selected_theme_id")), 
		"difficulty_id": str(run_data.get("difficulty_id")), 
		"run_seed": int(run_data.get("run_seed")), 
		"rng_counters": (run_data.get("rng_counters") as Dictionary).duplicate(true), 
		"current_act": int(run_data.get("current_act")), 
		"max_acts": int(run_data.get("max_acts")), 
		"cleared_acts": (run_data.get("cleared_acts") as Array).duplicate(true), 
		"boss_relics": (run_data.get("boss_relics") as Array).duplicate(true), 
		"acquired_buff_log": (run_data.get("acquired_buff_log") as Array).duplicate(true), 
		"act_boss_pending_advance": bool(run_data.get("act_boss_pending_advance")), 
		"current_wave": int(run_data.get("current_wave")), 
		"max_waves": int(run_data.get("max_waves")), 
		"run_lives": int(run_data.get("run_lives")), 
		"wave_start_lives": int(run_data.get("wave_start_lives")), 
		"carryover_sun": int(run_data.get("carryover_sun")), 
		"brain_cells": int(run_data.get("brain_cells")), 
		"player_level": int(run_data.get("player_level")), 
		"pending_level_ups": int(run_data.get("pending_level_ups")), 
		"brain_traits": (run_data.get("brain_traits") as Array).duplicate(false), 
		"xp_mult": float(run_data.get("xp_mult")), 
		"starting_sun_bonus": int(run_data.get("starting_sun_bonus")), 
		"gold": int(run_data.get("gold")), 
		"total_gold_earned": int(run_data.get("total_gold_earned")), 
		"total_gold_spent": int(run_data.get("total_gold_spent")), 
		"card_slots": int(run_data.get("card_slots")), 
		"battle_loadout": (run_data.get("battle_loadout") as Array).duplicate(true), 
		"deck": (run_data.get("deck") as Array).duplicate(true), 
		"owned_items": (run_data.get("owned_items") as Array).duplicate(true), 
		"damaged_mower_rows": (run_data.get("damaged_mower_rows") as Array).duplicate(true), 
		"stats": (run_data.get("stats") as Dictionary).duplicate(true), 
		"flat_plant_bonuses": (run_data.get("flat_plant_bonuses") as Dictionary).duplicate(true), 
		"run_upgrades": (run_data.get("run_upgrades") as Dictionary).duplicate(true), 
		"run_modifiers": (run_data.get("run_modifiers") as Dictionary).duplicate(true), 
		"free_rerolls": int(run_data.get("free_rerolls")), 
		"shop_reroll_count": int(run_data.get("shop_reroll_count")), 
		"shop_discount_mult": float(run_data.get("shop_discount_mult")), 
		"shop_offer_count": int(run_data.get("shop_offer_count")), 
		"shop_heal_used": bool(run_data.get("shop_heal_used")), 
		"locked_shop_offers": serialized_locked, 
		"last_wave_settlement": (run_data.get("last_wave_settlement") as Dictionary).duplicate(true), 
		"next_wave_mod": (run_data.get("next_wave_mod") as Dictionary).duplicate(true), 
		"next_env_hazard": (run_data.get("next_env_hazard") as Dictionary).duplicate(true), 
		"total_zombies_killed": int(run_data.get("total_zombies_killed")), 
		"total_sun_collected": int(run_data.get("total_sun_collected")), 
		"total_plants_placed": int(run_data.get("total_plants_placed")), 
		"total_brain_cells": int(run_data.get("total_brain_cells")), 
		"shop_offers": serialized_offers, 
		"map": _serialize_map(cmap, run_data.get("path_history") as Array), 
	}
	return SaveStorageHelper.write_text_atomic(active_save_path, JSON.stringify(data), true)


static func _serialize_map(cmap: Dictionary, history: Array) -> Dictionary:
	var layers_out: Array = []
	for layer in cmap.get("layers", []):
		var l_out: Array = []
		for node in layer:
			l_out.append(_serialize_node(node as MapNode))
		layers_out.append(l_out)
	var cur: = cmap.get("current_node", null) as MapNode
	var hist_ids: Array = []
	for hn in history:
		if hn is MapNode:
			hist_ids.append((hn as MapNode).node_id)
	return {
		"layers": layers_out, 
		"current_layer": int(cmap.get("current_layer", 0)), 
		"current_node_id": cur.node_id if cur else "start", 
		"path_history_ids": hist_ids, 
	}


static func _serialize_node(n: MapNode) -> Dictionary:
	var conn_ids: Array = []
	for c in n.connected_nodes:
		if c is MapNode:
			conn_ids.append((c as MapNode).node_id)
	return {
		"node_type": int(n.node_type), "node_id": n.node_id, "node_name": n.node_name, 
		"description": n.description, "is_visited": n.is_visited, "is_available": n.is_available, 
		"row": n.row, "col": n.col, "act_index": n.act_index, "wave_num": n.wave_num, "time_of_day": n.time_of_day, 
		"terrain_preset": n.terrain_preset, "env_hazard": n.env_hazard.duplicate(true), 
		"wave_mod": n.wave_mod.duplicate(true), "spawn_entries": n.spawn_entries.duplicate(true), 
		"zombie_preview": n.zombie_preview.duplicate(true), "sub_waves": n.sub_waves, 
		"wave_summary": n.wave_summary, "reward_preview": n.reward_preview, 
		"tactical_tip": n.tactical_tip, "event_id": n.event_id, "risk_level": n.risk_level, 
		"connected_ids": conn_ids, 
	}


static func load_into_run_data(run_data: Node) -> String:
	var raw: = SaveStorageHelper.read_text_with_backup(active_save_path, _is_valid_run_json)
	if raw == "" or run_data == null:
		return ""
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return ""
	var d: = parsed as Dictionary
	if int(d.get("version", 0)) != 1: return ""
	if LegacyRunCompatService.is_legacy_data(d):
		LegacyRunCompatService.backup_legacy(raw, legacy_backup_path); return ""

	for k in ["selected_hero_id", "selected_brain_id", "selected_theme_id", "difficulty_id", "run_seed", "current_act", "max_acts", "act_boss_pending_advance", 
		"current_wave", "max_waves", "run_lives", "wave_start_lives", "carryover_sun", "brain_cells", "player_level", 
		"pending_level_ups", "xp_mult", "starting_sun_bonus", "gold", "total_gold_earned", "total_gold_spent", "card_slots", 
		"free_rerolls", "shop_reroll_count", "shop_discount_mult", "shop_offer_count", "shop_heal_used", 
		"total_zombies_killed", "total_sun_collected", "total_plants_placed", "total_brain_cells"]:
		if d.has(k):
			run_data.set(k, d[k])
	if not d.has("selected_brain_id"): run_data.set("selected_brain_id", "")
	if str(run_data.get("selected_brain_id")) == "gambler": run_data.set("selected_brain_id", "chaos_seed")
	if str(run_data.get("selected_hero_id")) == "gambler": run_data.set("selected_hero_id", "chaos_seed")
	if not d.has("brain_state"): run_data.set("brain_state", {})
	if not d.has("card_slots"):
		run_data.set("card_slots", LoadoutService.BASE_CARD_SLOTS)
	var ca_typed: Array[int] = []
	for ca in d.get("cleared_acts", []): ca_typed.append(int(ca))
	run_data.set("cleared_acts", ca_typed)
	var br_typed: Array[String] = []
	for br in d.get("boss_relics", []): br_typed.append(str(br))
	run_data.set("boss_relics", br_typed)
	var bt_typed: Array[String] = []
	for bt in d.get("brain_traits", []):
		if not str(bt).begins_with("gambler_"): bt_typed.append(str(bt))
	run_data.set("brain_traits", bt_typed)
	var bl_typed: Array[Dictionary] = []
	for bl in d.get("acquired_buff_log", []):
		if bl is Dictionary: bl_typed.append((bl as Dictionary).duplicate(true))
	run_data.set("acquired_buff_log", bl_typed)

	var locked_typed: Array[Dictionary] = []
	for lo in d.get("locked_shop_offers", []):
		if lo is Dictionary:
			locked_typed.append((lo as Dictionary).duplicate(true))
	run_data.set("locked_shop_offers", locked_typed)

	var deck_typed: Array[Dictionary] = []
	for s in d.get("deck", []):
		var ns: = PlantGrowthService.normalize_slot(s as Dictionary)
		var existing_idx: = PlantGrowthService.find_plant_slot(deck_typed, str(ns["plant_id"]))
		if existing_idx >= 0:
			PlantGrowthService.apply_card_to_deck(deck_typed, str(ns["plant_id"]), int(ns["star"]), LoadoutService.MAX_ROSTER_SIZE)
		else:
			deck_typed.append(ns)
	PlantGrowthService.sanitize_imitater_targets(deck_typed)
	run_data.set("deck", deck_typed)
	var lo_raw: Array = d.get("battle_loadout", []) if d.get("battle_loadout") is Array else []
	run_data.set("battle_loadout", LoadoutService.sanitize_loadout(deck_typed, lo_raw, int(run_data.get("card_slots"))))
	var items_typed: Array[String] = []
	for it in d.get("owned_items", []):
		items_typed.append(str(it))
	run_data.set("owned_items", items_typed)
	var mowers_typed: Array[int] = []
	for mr in d.get("damaged_mower_rows", []):
		mowers_typed.append(int(mr))
	run_data.set("damaged_mower_rows", mowers_typed)
	for k in ["stats", "flat_plant_bonuses", "run_upgrades", "brain_state", "run_modifiers", "rng_counters", "last_wave_settlement", "next_wave_mod", "next_env_hazard"]:
		if d.has(k) and d[k] is Dictionary:
			run_data.set(k, (d[k] as Dictionary).duplicate(true))
	if int(run_data.get("run_seed")) <= 0:
		RunRngService.reset_run_rng(run_data, 0)

	var offers_typed: Array[Dictionary] = []
	for o in d.get("shop_offers", []):
		if o is Dictionary:
			offers_typed.append((o as Dictionary).duplicate(true))
	run_data.set("saved_shop_offers", offers_typed)

	_restore_map(run_data, d.get("map", {}))
	run_data.call("_sync_unlocked_plants")
	RunTelemetryService.resume(run_data, d.get("telemetry", {}))
	return str(d.get("resume_scene", "res://scenes/level_select.tscn"))


static func _restore_map(run_data: Node, map_d: Dictionary) -> void :
	var lookup: Dictionary = {}
	var layers: Array = []
	var raw_conn: Dictionary = {}
	for layer_raw in map_d.get("layers", []):
		var l_nodes: Array = []
		for nd in layer_raw:
			var n: = _deserialize_node(nd)
			lookup[n.node_id] = n
			raw_conn[n.node_id] = nd.get("connected_ids", [])
			l_nodes.append(n)
		layers.append(l_nodes)
	for nid_v in lookup:
		var nid: = str(nid_v)
		var src: MapNode = lookup[nid]
		for cid in raw_conn.get(nid, []):
			if lookup.has(str(cid)):
				src.connected_nodes.append(lookup[str(cid)])

	var cur_id: = str(map_d.get("current_node_id", "start"))
	var cur_node: MapNode = lookup.get(cur_id, layers[0][0] if layers.size() > 0 and layers[0].size() > 0 else null)
	var hist: Array = []
	for hid in map_d.get("path_history_ids", []):
		if lookup.has(str(hid)):
			hist.append(lookup[str(hid)])
	run_data.set("current_map", {"layers": layers, "current_layer": int(map_d.get("current_layer", 0)), "current_node": cur_node, "pending_node": null})
	run_data.set("path_history", hist)
	run_data.set("visited_nodes", hist.duplicate());ZombieNaturalPool.sanitize_run_map(run_data)


static func _deserialize_node(nd: Dictionary) -> MapNode:
	var n: = MapNode.new()
	n.node_type = int(nd.get("node_type", 0)) as MapNode.NodeType
	for k in ["node_id", "node_name", "description", "is_visited", "is_available", "row", "col", "act_index", 
		"wave_num", "time_of_day", "terrain_preset", "sub_waves", "wave_summary", 
		"reward_preview", "tactical_tip", "event_id", "risk_level"]:
		n.set(k, nd.get(k, n.get(k)))
	n.env_hazard = (nd.get("env_hazard", {}) as Dictionary).duplicate(true)
	n.wave_mod = (nd.get("wave_mod", {}) as Dictionary).duplicate(true)
	for e in nd.get("spawn_entries", []):
		n.spawn_entries.append((e as Dictionary).duplicate(true))
	for zp in nd.get("zombie_preview", []):
		n.zombie_preview.append((zp as Dictionary).duplicate(true))
	if not n.is_combat_node() and n.col > 0 and n.wave_num <= 1:
		n.wave_num = (maxi(1, n.act_index) - 1) * TowerActConfig.LAYERS_PER_ACT + n.col
	return n
