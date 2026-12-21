extends RefCounted
class_name ConveyorPoolHelper



const TIER_BASIC: Array[String] = ["peashooter", "wallnut", "potato_mine", "spikeweed", "fume_shroom", "snow_pea", "kernel_pult"]
const TIER_TACTICAL: Array[String] = ["repeater", "tall_nut", "explode_o_nut", "chomper", "torchwood", "squash", "blover", "umbrella_leaf", "magnet_shroom", "pumpkin", "starfruit"]
const TIER_HEAVY_ASH: Array[String] = ["threepeater", "giant_wallnut", "cherry_bomb", "jalapeno", "melon_pult"]
const EXCLUDED_IDS: Array[String] = ["sunflower", "sun_shroom", "marigold", "imitater"]
const ASH_IDS: Array[String] = ["cherry_bomb", "jalapeno", "ice_shroom", "squash", "explode_o_nut"]
const WATER_ONLY_IDS: Array[String] = ["lily_pad", "sea_shroom"]
const MAX_SIMULTANEOUS_TIER4: = 1
const ASH_COOLDOWN_CARDS: = 3


static func _dr() -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func _is_candidate_valid(rd: Node, pid: String, act: int, local_layer: int, is_travel: bool, has_water: bool) -> bool:
	if pid == "" or (pid in EXCLUDED_IDS):
		return false
	if (pid in WATER_ONLY_IDS) and not has_water:
		return false
	if not ResourceLoader.exists("res://scenes/plants/%s.tscn" % pid):
		return false
	var dr: = _dr()
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if (dr != null and dr.has_method("get_plant")) else null
	if pd == null:
		return false
	if BrainTraitService.is_plant_banned(rd, pd):
		return false
	if not ProgressionGateService.is_plant_rarity_allowed_for(act, local_layer, StarterShopService.get_plant_rarity(pd), is_travel):
		return false
	if pd.sun_cost > ProgressionGateService.get_conveyor_max_sun_cost(act, local_layer, is_travel):
		return false
	if pd.upgrade_from != "" and ( not is_travel and act < 2):
		return false
	return true


static func _ash_on_cooldown(recent_pids: Array[String]) -> bool:
	var check_n: = mini(ASH_COOLDOWN_CARDS, recent_pids.size())
	for i in range(recent_pids.size() - check_n, recent_pids.size()):
		if recent_pids[i] in ASH_IDS:
			return true
	return false


static func _collect_weighted_pool(rd: Node, recent_pids: Array[String], has_water: bool, allow_ash: bool) -> Array[Dictionary]:
	var p: = ProgressionGateService.resolve_progress(rd)
	var act: = int(p["act"])
	var layer: = int(p["local_layer"])
	var is_travel: = bool(p["is_travel"])
	var ash_ok: = allow_ash and not _ash_on_cooldown(recent_pids)
	var by_id: Dictionary = {}

	var deck_v: Variant = rd.get("deck") if rd != null else []
	if deck_v is Array:
		for sv in (deck_v as Array):
			var pid: = str((sv as Dictionary).get("plant_id", ""))
			if not _is_candidate_valid(rd, pid, act, layer, is_travel, has_water):
				continue
			if ( not ash_ok) and (pid in ASH_IDS):
				continue
			by_id[pid] = 1.35

	var classic_groups: = [
		{"ids": TIER_BASIC, "w": 1.2}, 
		{"ids": TIER_TACTICAL, "w": 0.85}, 
		{"ids": TIER_HEAVY_ASH, "w": 0.45}, 
	]
	for grp in classic_groups:
		var w: = float(grp["w"])
		for cid_v in (grp["ids"] as Array):
			var cid: = str(cid_v)
			if by_id.has(cid):
				continue
			if not _is_candidate_valid(rd, cid, act, layer, is_travel, has_water):
				continue
			if ( not ash_ok) and (cid in ASH_IDS):
				continue
			by_id[cid] = w

	var out: Array[Dictionary] = []
	for k in by_id:
		out.append({"id": str(k), "w": float(by_id[k])})
	return out


static func _pick_weighted(entries: Array[Dictionary], fallback: String = "peashooter") -> String:
	if entries.is_empty():
		return fallback
	var total: = 0.0
	for e in entries:
		total += float(e["w"])
	var roll: = randf() * total
	var acc: = 0.0
	for e in entries:
		acc += float(e["w"])
		if roll <= acc:
			return str(e["id"])
	return str(entries[entries.size() - 1]["id"])


static func pick_opening_plant_id(rd: Node, slot_idx: int, recent_pids: Array[String], has_water: bool = false) -> String:
	var p: = ProgressionGateService.resolve_progress(rd)
	var act: = int(p["act"])
	var layer: = int(p["local_layer"])
	var is_travel: = bool(p["is_travel"])
	if slot_idx == 0:
		var attackers: Array[Dictionary] = []
		for pid in ["peashooter", "snow_pea", "fume_shroom", "repeater"]:
			if _is_candidate_valid(rd, pid, act, layer, is_travel, has_water):
				attackers.append({"id": pid, "w": 1.0})
		return _pick_weighted(attackers, "peashooter")
	if slot_idx == 1:
		var defs: Array[Dictionary] = []
		for pid in ["wallnut", "potato_mine", "spikeweed", "kernel_pult", "tall_nut"]:
			if _is_candidate_valid(rd, pid, act, layer, is_travel, has_water):
				defs.append({"id": pid, "w": 1.0})
		return _pick_weighted(defs, "wallnut")
	return pick_plant_id(rd, recent_pids, has_water, false)


static func pick_plant_id(rd: Node, recent_pids: Array[String], has_water: bool = false, allow_ash: bool = true) -> String:
	var pool: = _collect_weighted_pool(rd, recent_pids, has_water, allow_ash)
	if pool.is_empty() and allow_ash:
		pool = _collect_weighted_pool(rd, [], has_water, true)
	return _pick_weighted(pool, "peashooter")


static func resolve_star(rd: Node, pid: String, belt_cards: Array = [], rng: RandomNumberGenerator = null) -> int:
	var p: = ProgressionGateService.resolve_progress(rd)
	var cap: = ProgressionGateService.get_tier_cap_for(int(p["act"]), int(p["local_layer"]), bool(p["is_travel"]))
	if cap <= 1:
		return 1
	var base: = 1
	var deck_v: Variant = rd.get("deck") if rd != null else []
	if deck_v is Array:
		for sv in (deck_v as Array):
			if str((sv as Dictionary).get("plant_id", "")) == pid:
				base = maxi(base, int((sv as Dictionary).get("star", 1)))
	base = mini(cap, base)
	var roll: = rng.randf() if rng != null else randf()
	if base < cap and roll < ProgressionGateService.get_conveyor_bonus_chance(int(p["act"]), int(p["local_layer"]), bool(p["is_travel"])):
		base += 1
	if base >= 4:
		var t4_cnt: = 0
		for cv in belt_cards:
			if cv is Dictionary and int((cv as Dictionary).get("star", 1)) >= 4:
				t4_cnt += 1
		if t4_cnt >= MAX_SIMULTANEOUS_TIER4:
			base = 3
	return clampi(base, 1, cap)
