extends RefCounted
class_name RunMetaHelper



const NODE_TYPE_ELITE: = 1
const NODE_TYPE_BOSS: = 4
const NODE_TYPE_EVENT: = 6


static func get_ascension(rd: Node) -> int:
	return clampi(int(RunModifierHelper.get_mods(rd).get("ascension", 0)), 0, AscensionConfig.MAX_ASCENSION)

static func set_ascension(rd: Node, lv: int) -> void :
	RunModifierHelper.set_mod(rd, "ascension", clampi(lv, 0, AscensionConfig.MAX_ASCENSION))

static func get_mode_id(rd: Node) -> String:
	return str(RunModifierHelper.get_mods(rd).get("mode_id", ""))

static func get_challenge_id(rd: Node) -> String:
	return str(RunModifierHelper.get_mods(rd).get("challenge_id", ""))

static func get_banned_plants(rd: Node) -> Array[String]:
	return _read_str_arr(RunModifierHelper.get_mods(rd).get("banned_plants", []))

static func add_banned_plants(rd: Node, pids: Array) -> void :
	var cur: = get_banned_plants(rd)
	for pv in pids:
		var pid: = str(pv)
		if pid != "" and not (pid in cur): cur.append(pid)
	RunModifierHelper.set_mod(rd, "banned_plants", cur)

static func get_card_slot_cap(rd: Node) -> int:
	return clampi(int(RunModifierHelper.get_mods(rd).get("card_slot_cap", 12)), 4, 12)

static func set_card_slot_cap(rd: Node, cap: int) -> void :
	var c: = clampi(cap, 4, 12)
	RunModifierHelper.set_mod(rd, "card_slot_cap", c)
	if rd != null and int(rd.get("card_slots")) > c: rd.set("card_slots", c)

static func get_extra_elites(rd: Node) -> int:
	return maxi(0, int(RunModifierHelper.get_mods(rd).get("extra_elites", 0)))

static func is_no_free_reroll(rd: Node) -> bool:
	return bool(RunModifierHelper.get_mods(rd).get("no_free_reroll", false))

static func get_act_boss_id(rd: Node) -> String:
	return str(RunModifierHelper.get_mods(rd).get("act_boss_id", ""))

static func set_act_boss_id(rd: Node, vid: String) -> void :
	RunModifierHelper.set_mod(rd, "act_boss_id", vid)

static func get_announced_acts(rd: Node) -> Array[int]:
	var out: Array[int] = []
	var raw: Variant = RunModifierHelper.get_mods(rd).get("announced_acts", [])
	if raw is Array:
		for av in (raw as Array):
			var ai: = int(av)
			if ai > 0 and not (ai in out): out.append(ai)
	return out

static func mark_act_announced(rd: Node, act_idx: int) -> void :
	var cur: = get_announced_acts(rd)
	if act_idx > 0 and not (act_idx in cur):
		cur.append(act_idx);RunModifierHelper.set_mod(rd, "announced_acts", cur)

static func get_seen_events(rd: Node) -> Array[String]:
	return _read_str_arr(RunModifierHelper.get_mods(rd).get("seen_events", []))

static func mark_event_seen(rd: Node, eid: String) -> void :
	if rd == null or eid == "": return
	var cur: = get_seen_events(rd)
	if not (eid in cur):
		cur.append(eid);RunModifierHelper.set_mod(rd, "seen_events", cur)

static func get_event_chains(rd: Node) -> Dictionary:
	var raw: Variant = RunModifierHelper.get_mods(rd).get("event_chains", {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}

static func set_event_chain(rd: Node, chain_id: String, stage: int) -> void :
	if rd == null or chain_id == "": return
	var ch: = get_event_chains(rd);ch[chain_id] = stage
	RunModifierHelper.set_mod(rd, "event_chains", ch)

static func get_completed_chains(rd: Node) -> Array[String]:
	return _read_str_arr(RunModifierHelper.get_mods(rd).get("completed_chains", []))

static func mark_chain_completed(rd: Node, chain_id: String) -> void :
	if rd == null or chain_id == "": return
	var cur: = get_completed_chains(rd)
	if not (chain_id in cur):
		cur.append(chain_id);RunModifierHelper.set_mod(rd, "completed_chains", cur)

static func get_newly_unlocked(rd: Node) -> Array[String]:
	return _read_str_arr(RunModifierHelper.get_mods(rd).get("newly_unlocked", []))

static func set_newly_unlocked(rd: Node, ids: Array) -> void :
	RunModifierHelper.set_mod(rd, "newly_unlocked", _read_str_arr(ids))


static func get_seen_bosses(rd: Node) -> Array[String]:
	return _read_str_arr(RunModifierHelper.get_mods(rd).get("seen_bosses", []))

static func mark_boss_seen(rd: Node, vid: String) -> void :
	if rd == null or vid == "": return
	var cur: = get_seen_bosses(rd)
	if not (vid in cur):
		cur.append(vid);RunModifierHelper.set_mod(rd, "seen_bosses", cur)

static func _map_season_index(rd: Node) -> int:

	var clock: = load("res://scripts/roguelike/run_time_service.gd") as Script
	var state: Dictionary = clock.call("get_state", rd)
	if state.has("season_index"): return int(state["season_index"])
	var director: = load("res://scripts/roguelike/season_map_director.gd") as Script
	return int(director.call("resolve_season_for_act", int(rd.get("current_act")) if rd != null else 1))


static func build_map_gen_opts(rd: Node) -> Dictionary:
	var asc: = get_ascension(rd)
	return {
		"ascension": asc, 
		"max_lives": RunModifierHelper.get_max_lives(rd),
		"extra_elites": (1 if asc >= 1 else 0) + get_extra_elites(rd) + PowerCurseItemEffects.get_extra_elites_bonus(rd), 
		"seen_events": get_seen_events(rd), 
		"event_chains": get_event_chains(rd), 
		"seen_bosses": get_seen_bosses(rd), 
		"deck": (rd.get("deck") as Array) if (rd != null and rd.get("deck") is Array) else [], 
		"season_index": _map_season_index(rd), 
		"ending_boss_variants": {
			3: EndingRouteCatalog.get_boss_variant_override(3, rd), 
			4: EndingRouteCatalog.get_boss_variant_override(4, rd), 
		}, 
	}


static func sync_act_boss_from_map(rd: Node, layers: Array) -> void :
	if rd == null or layers.is_empty():
		return
	var last_layer: = layers[layers.size() - 1] as Array
	for n_v in last_layer:
		if n_v is Object:
			var obj: = n_v as Object
			if int(obj.get("node_type")) == NODE_TYPE_BOSS:
				var wm: Variant = obj.get("wave_mod")
				if wm is Dictionary:
					var bvid: = str((wm as Dictionary).get("boss_variant_id", ""))
					set_act_boss_id(rd, bvid)
					mark_boss_seen(rd, bvid)
					var act_i: int = maxi(1, int(obj.get("act_index")))
					var bmap_v: Variant = RunModifierHelper.get_mods(rd).get("act_boss_map", {})
					var bmap: Dictionary = (bmap_v as Dictionary).duplicate(true) if bmap_v is Dictionary else {}
					bmap[str(act_i)] = bvid
					RunModifierHelper.set_mod(rd, "act_boss_map", bmap)
				return


static func get_act_boss_map(rd: Node) -> Dictionary:
	var raw: Variant = RunModifierHelper.get_mods(rd).get("act_boss_map", {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func record_act_boss_outcome(rd: Node, act_idx: int, status: String, boss_name: String = "", boss_variant_id: String = "", escape_penalty: int = 0) -> void :
	if rd == null or act_idx <= 0:
		return
	var raw: Variant = RunModifierHelper.get_mods(rd).get("act_boss_outcomes", {})
	var out_map: Dictionary = (raw as Dictionary).duplicate(true) if raw is Dictionary else {}
	out_map[str(act_idx)] = {
		"act": act_idx, "status": status,
		"boss_name": boss_name, "boss_variant_id": boss_variant_id,
		"escape_penalty": maxi(0, escape_penalty),
	}
	RunModifierHelper.set_mod(rd, "act_boss_outcomes", out_map)


static func get_act_boss_outcomes(rd: Node) -> Dictionary:
	var raw: Variant = RunModifierHelper.get_mods(rd).get("act_boss_outcomes", {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func set_settlement_unlocks(rd: Node, items: Array[String]) -> void :
	if rd == null:
		return
	RunModifierHelper.set_mod(rd, "_settlement_new_unlocks", _read_str_arr(items))


static func get_settlement_unlocks(rd: Node) -> Array[String]:
	return _read_str_arr(RunModifierHelper.get_mods(rd).get("_settlement_new_unlocks", []))


static func record_node_completed(rd: Node, node: Object) -> void :
	if rd == null or node == null:
		return
	var nt: = int(node.get("node_type"))
	if nt == NODE_TYPE_ELITE:
		RunModifierHelper.set_mod(rd, "elites_defeated", int(RunModifierHelper.get_mods(rd).get("elites_defeated", 0)) + 1)
	elif nt == NODE_TYPE_EVENT:
		RunModifierHelper.set_mod(rd, "events_completed", int(RunModifierHelper.get_mods(rd).get("events_completed", 0)) + 1)
		mark_event_seen(rd, str(node.get("event_id")))


static func _read_str_arr(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for v in (raw as Array):
			var s: = str(v)
			if s != "" and not (s in out): out.append(s)
	return out
