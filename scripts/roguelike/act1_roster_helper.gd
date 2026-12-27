extends RefCounted
class_name Act1RosterHelper

## Act I 渐进式僵尸种类与阶位裁剪器（零 Autoload 静态引用，兼容 --script 数据校验）


static func get_max_non_flag_species(col: int, node_type: int) -> int:
	if node_type == MapNode.NodeType.BOSS:
		return 8
	if col <= 1:
		return 3
	if col == 2:
		return 4
	if col == 3:
		return 5
	if col <= 5:
		return 6 if node_type == MapNode.NodeType.BATTLE else 7
	return 7 if node_type == MapNode.NodeType.BATTLE else 8


static func is_act1_t2_allowed(zid: String, col: int, preset: String) -> bool:
	if zid == "bucket":
		return true
	if col == 2:
		return false
	if zid == "screendoor":
		return col >= 3
	if zid in ["pogo", "dolphin_rider"]:
		return col >= 4
	if zid.begins_with("canal_"):
		return preset in ["pool", "pool_canal"] and col >= 4
	if zid in ["garden_stilt_walker", "garden_fire_breather", "garden_tanghulu"]:
		return preset == "chinese_garden" and col >= 4
	if zid in ["garden_lantern", "garden_face_changer", "garden_taiji"]:
		return preset == "chinese_garden" and col >= 6
	return col >= 5


static func _weighted_pick_one(cands: Array[ZombieData], node: MapNode, rng: RandomNumberGenerator) -> ZombieData:
	if cands.is_empty():
		return null
	var weights := PackedFloat32Array()
	for zd in cands:
		weights.append(ClassicRosterPlanner.get_weight(zd, node, 0))
	var idx := rng.rand_weighted(weights)
	return cands[idx] if idx >= 0 and idx < cands.size() else cands[0]


static func _filter_array_by_ids(arr: Array, allowed_ids: Dictionary) -> Array:
	var kept: Array = []
	for item in arr:
		var zd := item as ZombieData
		if zd != null and allowed_ids.has(zd.zombie_id):
			kept.append(zd)
	return kept


static func curate_classic_act1(node: MapNode, by_rank: Array, state: Dictionary, try_add_fn: Callable, rng: RandomNumberGenerator) -> void:
	var col: int = node.col
	var ntype: int = node.node_type
	var preset: String = node.terrain_preset
	var max_species: int = get_max_non_flag_species(col, ntype)

	var b2_filtered: Array = []
	for item in (by_rank[2] as Array):
		var zd := item as ZombieData
		if zd != null and is_act1_t2_allowed(zd.zombie_id, col, preset):
			b2_filtered.append(zd)
	by_rank[2] = b2_filtered

	var is_high: bool = ntype != MapNode.NodeType.BATTLE
	var t3_cap: int = 0 if (col <= 3 and ntype == MapNode.NodeType.BATTLE) else mini(int(state["max_t3"]), (2 if col <= 5 else 3) if is_high else 1)

	var allowed_ids: Dictionary = {"basic": true, "cone": true}
	if str(node.wave_mod.get("id", "")) == "treasure" and col >= 3:
		allowed_ids["bucket"] = true
	var t3_cands: Array[ZombieData] = []
	for item in (by_rank[3] as Array):
		var zd := item as ZombieData
		if zd != null and not allowed_ids.has(zd.zombie_id):
			t3_cands.append(zd)
	var t3_picks: Array[ZombieData] = []
	var max_t3_types: int = mini(t3_cap, maxi(0, max_species - allowed_ids.size() - 2))
	while t3_picks.size() < max_t3_types and not t3_cands.is_empty():
		var chosen := _weighted_pick_one(t3_cands, node, rng)
		if chosen == null:
			break
		t3_cands.erase(chosen)
		t3_picks.append(chosen)
		allowed_ids[chosen.zombie_id] = true

	var spec_cands: Array[ZombieData] = []
	for rk in [0, 1, 2]:
		for item in (by_rank[rk] as Array):
			var zd := item as ZombieData
			if zd != null and not allowed_ids.has(zd.zombie_id):
				spec_cands.append(zd)

	var spec_order: Array[ZombieData] = []
	if preset == "chinese_garden":
		var g_cands: Array[ZombieData] = []
		for zd in spec_cands:
			if zd.zombie_id.begins_with("garden_"):
				g_cands.append(zd)
		var g_limit: int = mini(3 if col >= 7 else 2, maxi(0, max_species - allowed_ids.size() - 1))
		var g_picked := 0
		while g_picked < g_limit and not g_cands.is_empty():
			var gz := _weighted_pick_one(g_cands, node, rng)
			if gz == null:
				break
			g_cands.erase(gz)
			spec_cands.erase(gz)
			allowed_ids[gz.zombie_id] = true
			spec_order.append(gz)
			g_picked += 1
	elif preset in ["pool", "pool_canal"]:
		var a_cands: Array[ZombieData] = []
		for zd in spec_cands:
			if zd.zombie_id == "dolphin_rider" or zd.zombie_id.begins_with("canal_"):
				a_cands.append(zd)
		var a_limit: int = mini(2, maxi(0, max_species - allowed_ids.size() - 1))
		var a_picked := 0
		while a_picked < a_limit and not a_cands.is_empty():
			var az := _weighted_pick_one(a_cands, node, rng)
			if az == null:
				break
			a_cands.erase(az)
			spec_cands.erase(az)
			allowed_ids[az.zombie_id] = true
			spec_order.append(az)
			a_picked += 1

	while allowed_ids.size() < max_species and not spec_cands.is_empty():
		var sz := _weighted_pick_one(spec_cands, node, rng)
		if sz == null:
			break
		spec_cands.erase(sz)
		allowed_ids[sz.zombie_id] = true
		spec_order.append(sz)

	for rk in [0, 1, 2, 3]:
		by_rank[rk] = _filter_array_by_ids(by_rank[rk] as Array, allowed_ids)

	for tz in t3_picks:
		try_add_fn.call(tz)
	var seed_limit: int = mini(3, maxi(0, allowed_ids.size() - 2))
	for i in range(mini(seed_limit, spec_order.size())):
		try_add_fn.call(spec_order[i])


static func cap_pool_for_act1(pool: Array, col: int, node_type: int, preset: String, rng: RandomNumberGenerator) -> Array:
	var max_species: int = get_max_non_flag_species(col, node_type)
	var kept: Array = []
	var specials: Array = []
	for item in pool:
		var zd := item as ZombieData
		if zd == null or zd.zombie_id == "flag":
			continue
		if zd.zombie_id in ["basic", "cone"]:
			kept.append(zd)
		elif ZombieSpawnRanks.classify(zd) != ZombieSpawnRanks.Rank.T2 or is_act1_t2_allowed(zd.zombie_id, col, preset):
			specials.append(zd)
	RunRngService.shuffle_array(specials, rng)
	var need: int = maxi(0, max_species - kept.size())
	for i in range(mini(need, specials.size())):
		kept.append(specials[i])
	return kept
