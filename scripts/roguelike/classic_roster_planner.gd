extends RefCounted
class_name ClassicRosterPlanner

## 原版 PvZ1 自然刷怪池权重、阶段上限与平滑预算分配器（零 Autoload 静态引用）

const BASE_THREAT_COSTS := {
	"basic": 10, "flag": 10, "imp": 10, "backup_dancer": 10, "disco_backup_dancer": 15,
	"cone": 20, "polevault": 20, "balloon": 20,
	"dolphin_rider": 30, "jackinthebox": 30, "yeti_treasure": 30,
	"bucket": 40, "screendoor": 40, "pogo": 40, "bobsled": 40, "digger": 40, "ladder": 40,
	"dancing": 50, "catapult": 50,
	"football": 70, "zomboni": 70, "newspaper": 60,
	"gargantuar": 100, "disco_dancing": 100,
	"frontyard_bucket_breaker": 80, "frontyard_tackle_captain": 90, "frost_rime_guard": 95, "frost_ice_roller": 100,
	"baiguling_skull": 24, "baiguling_banner": 45, "baiguling_acolyte": 42, "baiguling_lord": 100,
	"canal_diver": 25, "canal_lifeguard": 30, "canal_harpooner": 35, "canal_sailor": 50,
	"garden_official": 30, "garden_stilt_walker": 38, "garden_fire_breather": 40,
	"garden_tanghulu": 42, "garden_lantern": 44, "garden_face_changer": 45, "garden_taiji": 45,
}

const BASE_WEIGHTS := {
	"basic": 40.0, "imp": 22.0, "backup_dancer": 10.0, "disco_backup_dancer": 10.0,
	"cone": 42.0, "newspaper": 15.0, "polevault": 26.0,
	"bucket": 34.0, "screendoor": 28.0, "dolphin_rider": 28.0, "pogo": 18.0, "bobsled": 16.0,
	"balloon": 22.0, "ladder": 20.0, "jackinthebox": 18.0, "digger": 18.0,
	"dancing": 14.0, "catapult": 12.0,
	"football": 12.0, "zomboni": 10.0, "gargantuar": 7.0, "disco_dancing": 7.0,
	"frontyard_bucket_breaker": 9.0, "frontyard_tackle_captain": 8.0, "frost_rime_guard": 7.5, "frost_ice_roller": 7.0,
	"baiguling_skull": 24.0, "baiguling_banner": 16.0, "baiguling_acolyte": 16.0, "baiguling_lord": 8.0,
	"canal_diver": 26.0, "canal_lifeguard": 22.0, "canal_harpooner": 20.0, "canal_sailor": 14.0,
	"garden_official": 24.0, "garden_stilt_walker": 18.0, "garden_fire_breather": 18.0,
	"garden_tanghulu": 18.0, "garden_lantern": 17.0, "garden_face_changer": 16.0, "garden_taiji": 16.0,
}

const REPEAT_DECAY := [0.96, 0.90, 0.78, 0.55]


static func get_base_threat_cost(zid: String) -> int:
	return int(BASE_THREAT_COSTS.get(zid, 20))


static func get_weight(zd: ZombieData, node: MapNode, count: int) -> float:
	if zd == null:
		return 0.1
	var zid := zd.zombie_id
	var w := float(BASE_WEIGHTS.get(zid, 16.0))
	if node != null:
		if node.terrain_preset in ["ice_lanes", "frost_basin"] and zid in ["bobsled", "zomboni"]:
			w *= 1.45
		elif node.terrain_preset in ["pool", "pool_canal"] and zid in ["dolphin_rider", "canal_diver", "canal_lifeguard", "canal_harpooner", "canal_sailor"]:
			w *= 1.35
		elif node.terrain_preset == "chinese_garden" and zid.begins_with("garden_"):
			w *= 1.65
		elif node.terrain_preset == "baiguling_ridge" and zid.begins_with("baiguling_"):
			w *= 1.45
		if node.act_index == 2 and zid in ["gargantuar", "disco_dancing", "baiguling_lord"]:
			w *= 0.75
	var rank := clampi(int(ZombieSpawnRanks.classify(zd)), 0, 3)
	if node != null:
		if node.node_type == MapNode.NodeType.ELITE:
			w *= 1.28 if rank == 3 else (1.14 if rank == 2 else (0.84 if rank == 0 else 1.0))
		elif node.node_type == MapNode.NodeType.BOSS:
			w *= 1.36 if rank == 3 else (1.18 if rank == 2 else (0.80 if rank == 0 else 1.0))
		var diff := str(node.wave_mod.get("rank_difficulty", "normal"))
		if diff == "hard":
			w *= 1.18 if rank == 3 else (1.08 if rank == 2 else 1.0)
		elif diff == "nightmare":
			w *= 1.32 if rank == 3 else (1.15 if rank == 2 else 1.0)
	var decay := float(REPEAT_DECAY[rank])
	return maxf(0.1, w * pow(decay, float(maxi(0, count))))


static func get_mech_cap(node: MapNode, ascension: int, stage: int) -> int:
	if not ZombieNaturalPool.expanded():
		if stage == 7 or node.act_index >= 3:
			return 8
		if node.act_index == 2:
			return 6 if (node.node_type != MapNode.NodeType.BATTLE or ascension >= 5) else 5
		if node.node_type != MapNode.NodeType.BATTLE:
			return 2 if node.col <= 2 else 4
		return 1 if node.col <= 2 else (2 if node.col == 3 else 3)
	if stage == 7:
		return 6
	if node.act_index <= 1:
		return 1 if node.node_type == MapNode.NodeType.BATTLE else 2
	if node.act_index == 2:
		return 3 if node.node_type == MapNode.NodeType.BATTLE else 6
	return 5 if node.node_type == MapNode.NodeType.BATTLE else 6


static func get_classic_level_cap(zid: String, act: int, col: int, is_elite: bool, is_boss: bool) -> int:
	if CombatPoolHelper.is_demoted_elite(zid):
		return CombatPoolHelper.get_demoted_elite_cap(zid, act, col, is_elite, is_boss)
	var high := is_elite or is_boss
	match zid:
		"gargantuar", "disco_dancing", "baiguling_lord":
			if act <= 1: return 0
			if act == 2: return 0 if col <= 3 else (2 if high else 1)
			return (2 if high else 1) if col <= 5 else (3 if high else 2)
		"zomboni", "catapult":
			if act <= 1: return 0
			return (3 if high else 2) if act == 2 else (4 if high else 3)
		"football", "newspaper":
			return (2 if high else 1) if act <= 1 else ((3 if high else 2) if act == 2 else (4 if high else 3))
		"jackinthebox":
			return (2 if high else 1) if act <= 1 else ((3 if high else 2) if act == 2 else (4 if high else 3))
		"dancing":
			return (2 if high else 1) if act <= 1 else ((3 if high else 2) if act == 2 else (4 if high else 3))
		"balloon", "digger", "ladder", "pogo", "bobsled":
			return (3 if high else 2) if act <= 1 else ((4 if high else 3) if act == 2 else (5 if high else 4))
		"garden_lantern", "garden_fire_breather", "garden_face_changer", "garden_stilt_walker", "garden_tanghulu", "garden_taiji":
			return (3 if high else 2) if act <= 1 else ((4 if high else 3) if act == 2 else (5 if high else 4))
		"backup_dancer", "disco_backup_dancer":
			return 2
		_:
			return EncounterSquadCatalog.get_zombie_level_cap(zid, act, is_elite, is_boss)


static func _cost_of(zd: ZombieData) -> int:
	return maxi(8, zd.threat_cost)


static func _pick_weighted_index(items: Array[ZombieData], node: MapNode, counts: Dictionary, rng: RandomNumberGenerator) -> int:
	if items.is_empty(): return -1
	var weights := PackedFloat32Array()
	for zd in items:
		weights.append(get_weight(zd, node, int(counts.get(zd.zombie_id, 0))))
	return rng.rand_weighted(weights)


static func _pick_by_ids(bucket: Array[ZombieData], ids: Array[String]) -> Array[ZombieData]:
	var out: Array[ZombieData] = []
	for zid in ids:
		for zd in bucket:
			if zd.zombie_id == zid:
				out.append(zd); break
	return out


static func _can_add(zd: ZombieData, state: Dictionary) -> bool:
	if zd == null: return false
	var cost := _cost_of(zd)
	if cost > int(state["rem"]): return false
	var cap := get_classic_level_cap(zd.zombie_id, int(state["act"]), int(state["col"]), bool(state["is_elite"]), bool(state["is_boss"]))
	if int((state["counts"] as Dictionary).get(zd.zombie_id, 0)) >= cap: return false
	var rank := int(ZombieSpawnRanks.classify(zd))
	if rank >= 2 and int(state["high_spent"]) + cost > int(state["high_budget"]): return false
	if rank == 3 and (int(state["elite_count"]) >= int(state["max_t3"]) or int(state["elite_spent"]) + cost > int(state["elite_budget"])): return false
	return true


static func _try_add(zd: ZombieData, node: MapNode, state: Dictionary) -> bool:
	if not _can_add(zd, state): return false
	var cost := _cost_of(zd)
	var rank := int(ZombieSpawnRanks.classify(zd))
	if rank == 3:
		state["elite_count"] = int(state["elite_count"]) + 1
		state["elite_spent"] = int(state["elite_spent"]) + cost
	if rank >= 2: state["high_spent"] = int(state["high_spent"]) + cost
	state["rem"] = int(state["rem"]) - cost
	var counts: Dictionary = state["counts"]
	counts[zd.zombie_id] = int(counts.get(zd.zombie_id, 0)) + 1
	node.spawn_entries.append({"id": zd.zombie_id, "golden": false})
	return true


static func _seed_unique_list(items: Array[ZombieData], node: MapNode, state: Dictionary) -> void:
	var counts: Dictionary = state["counts"]
	for zd in items:
		if int(counts.get(zd.zombie_id, 0)) == 0:
			_try_add(zd, node, state)


static func _seed_t3(cands: Array[ZombieData], target: int, node: MapNode, state: Dictionary, rng: RandomNumberGenerator) -> void:
	var pool: Array[ZombieData] = cands.duplicate()
	var added := 0
	while added < target and not pool.is_empty():
		var left := target - added - 1
		var rem_elite := int(state["elite_budget"]) - int(state["elite_spent"])
		var reserve := 0
		if left > 0:
			var costs: Array[int] = []
			for z in pool: costs.append(_cost_of(z))
			costs.sort()
			for i in range(mini(left, costs.size())): reserve += costs[i]
		var afford: Array[ZombieData] = []
		for z in pool:
			if _cost_of(z) <= rem_elite - reserve: afford.append(z)
		var pick_pool: Array[ZombieData] = afford if not afford.is_empty() else pool
		var idx := _pick_weighted_index(pick_pool, node, state["counts"] as Dictionary, rng)
		if idx < 0: break
		var picked := pick_pool[idx]
		pool.erase(picked)
		if _try_add(picked, node, state):
			added += 1; continue
		var sorted := pool.duplicate()
		sorted.sort_custom(func(a: ZombieData, b: ZombieData) -> bool: return _cost_of(a) < _cost_of(b))
		var found := false
		for alt in sorted:
			if _try_add(alt, node, state):
				pool.erase(alt); added += 1; found = true; break
		if not found: break


static func _order_t2_for_seed(b2: Array[ZombieData], node: MapNode, rng: RandomNumberGenerator) -> Array[ZombieData]:
	var shuffled: Array[ZombieData] = b2.duplicate()
	RunRngService.shuffle_array(shuffled, rng)
	var pref: Array[ZombieData] = []
	var rest: Array[ZombieData] = []
	var p: String = node.terrain_preset if node != null else ""
	for zd in shuffled:
		var zid := zd.zombie_id
		var hit := (p == "chinese_garden" and zid.begins_with("garden_")) \
			or (p in ["pool", "pool_canal"] and (zid.begins_with("canal_") or zid == "dolphin_rider")) \
			or (p == "baiguling_ridge" and zid.begins_with("baiguling_"))
		if hit: pref.append(zd)
		else: rest.append(zd)
	return pref + rest


static func fill_classic_budget(node: MapNode, pool: Array, total_budget: int, rng: RandomNumberGenerator) -> void:
	var by_rank: Array = [[], [], [], []]
	for item in pool:
		var zd := item as ZombieData
		if zd == null or zd.zombie_id in ["flag", "yeti_treasure"] or zd.zombie_id in SquadPoolExtended.BOSS_ONLY_IDS: continue
		var r := int(ZombieSpawnRanks.classify(zd))
		if r >= 0 and r <= 3: (by_rank[r] as Array).append(zd)
	var rules := SpawnBudgetGuard.limits(node)
	var majors := WaveBatchSplitter.get_major_wave_indices(node.sub_waves)
	var capacity := 0
	for i in range(node.sub_waves): capacity += SpawnBudgetGuard.wave_cap(i, node.sub_waves, majors, rules)
	var act := node.act_index; var col := node.col
	var state := {
		"rem": total_budget, "high_spent": 0, "high_budget": floori(total_budget * 0.72),
		"elite_spent": 0, "elite_budget": floori(total_budget * float(rules["share"])),
		"elite_count": 0, "max_t3": mini(int(rules["total"]), capacity), "act": act, "col": col,
		"is_elite": node.node_type == MapNode.NodeType.ELITE, "is_boss": node.node_type == MapNode.NodeType.BOSS, "counts": {},
	}
	var b0: Array[ZombieData] = []; b0.assign(by_rank[0] as Array)
	var b1: Array[ZombieData] = []; b1.assign(by_rank[1] as Array)
	var b2: Array[ZombieData] = []; b2.assign(by_rank[2] as Array)
	var b3: Array[ZombieData] = []; b3.assign(by_rank[3] as Array)
	for b_zd in _pick_by_ids(b0, ["basic"]):
		_try_add(b_zd, node, state); _try_add(b_zd, node, state)
	for c_zd in _pick_by_ids(b1, ["cone"]): _try_add(c_zd, node, state)
	var is_high := node.node_type != MapNode.NodeType.BATTLE
	var diff_bonus := 1 if str(node.wave_mod.get("rank_difficulty", "normal")) in ["hard", "nightmare"] else 0
	if bool(node.wave_mod.get("travel_mode", false)):
		_seed_unique_list(b0 + b1, node, state)
		_seed_t3(b3, mini(b3.size(), mini(int(state["max_t3"]), 8)), node, state, rng)
		_seed_unique_list(_order_t2_for_seed(b2, node, rng), node, state)
	elif act >= 3:
		_seed_unique_list(b0 + b1, node, state)
		_seed_t3(b3, mini(b3.size(), int(state["max_t3"])), node, state, rng)
		_seed_unique_list(_order_t2_for_seed(b2, node, rng), node, state)
	elif act == 2:
		_seed_unique_list(_pick_by_ids(b0, ["basic", "imp"]) + b1, node, state)
		var t3_base := (5 if col <= 4 else 7) if is_high else (3 if col <= 4 else 5)
		_seed_t3(b3, mini(b3.size(), mini(int(state["max_t3"]), t3_base + diff_bonus)), node, state, rng)
		_seed_unique_list(_order_t2_for_seed(b2, node, rng), node, state)
		var cnts: Dictionary = state["counts"]
		if int(cnts.get("dancing", 0)) > 0: _seed_unique_list(_pick_by_ids(b0, ["backup_dancer"]), node, state)
		if int(cnts.get("disco_dancing", 0)) > 0: _seed_unique_list(_pick_by_ids(b0, ["disco_backup_dancer"]), node, state)
		for zd in b0 + b3:
			if cnts.size() >= 10: break
			if int(cnts.get(zd.zombie_id, 0)) == 0: _try_add(zd, node, state)
	else:
		var t2_allow: Array[String] = ["bucket"]
		if col >= 3: t2_allow.append("screendoor")
		if col >= 4: t2_allow.append_array(["pogo", "dolphin_rider"])
		if node.terrain_preset == "chinese_garden":
			if col >= 3: t2_allow.append_array(["garden_stilt_walker", "garden_fire_breather", "garden_tanghulu"])
			if col >= 4: t2_allow.append_array(["garden_lantern", "garden_face_changer", "garden_taiji"])
		_seed_unique_list(_pick_by_ids(b0, ["basic", "imp"]) + b1 + _pick_by_ids(b2, t2_allow), node, state)
		var a1_t3 := 0 if col <= 2 else (((2 if col <= 5 else 4) if is_high else (1 if col <= 5 else 2)) + (diff_bonus if col >= 4 else 0))
		_seed_t3(b3, mini(b3.size(), mini(int(state["max_t3"]), a1_t3)), node, state, rng)
	var fallback_basic: Array[ZombieData] = _pick_by_ids(b0, ["basic"])
	while int(state["rem"]) >= 10:
		var wanted := int(ZombieSpawnRanks.roll_rank(node, rng))
		var added := false
		for rk in range(wanted, -1, -1):
			var cands: Array[ZombieData] = []
			for item in (by_rank[rk] as Array):
				var zd := item as ZombieData
				if _can_add(zd, state): cands.append(zd)
			if cands.is_empty(): continue
			var picked := cands[_pick_weighted_index(cands, node, state["counts"] as Dictionary, rng)]
			if _try_add(picked, node, state):
				node.set_meta("rank_streak", int(node.get_meta("rank_streak", 0)) + 1 if rk == 3 else 0)
				if rk == 3: node.set_meta("natural_elite", 1)
				node.set_meta("rank_spent", int(node.get_meta("rank_spent", 0)) + _cost_of(picked))
				added = true; break
		if not added:
			if not fallback_basic.is_empty() and _try_add(fallback_basic[0], node, state): node.set_meta("rank_streak", 0)
			else: break
