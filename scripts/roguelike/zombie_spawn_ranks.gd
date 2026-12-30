extends RefCounted
class_name ZombieSpawnRanks

## Base rank is separate from authored boss instances and budgeted affix promotions.
enum Rank { T0, T1, T2, T3, T4 }
const BASE := ["basic", "duck_tube", "flag", "imp", "pansidong_spiderling", "backup_dancer", "disco_backup_dancer"]
const MAIN := ["cone", "duck_cone", "frost_cone", "polevault", "night_sprinter", "canal_diver", "canal_lifeguard", "pansidong_webber", "pansidong_spinner", "sun_thief", "paint_vandal", "leaf_blower", "garden_official", "baiguling_skull", "pansidong_scout", "rainforest_scout"]
const REINFORCED := ["bucket", "duck_bucket", "screendoor", "frost_bucket", "pogo", "bobsled", "dolphin_rider", "canal_netter", "canal_harpooner", "whirlpool_diver", "garden_lantern", "garden_taiji", "garden_tanghulu", "garden_fire_breather", "garden_face_changer", "baiguling_banner", "baiguling_acolyte", "mirror_magician", "cleanser_monk", "pot_mover", "fog_sprayer", "lightning_rod", "wallnut_zombie", "peashooter_zombie", "garden_stilt_walker", "pansidong_rappler", "rainforest_totem"]
const ELITES := ["newspaper", "football", "zomboni", "catapult", "gargantuar", "giga_gargantuar", "baiguling_lord", "frontyard_bucket_breaker", "frontyard_tackle_captain", "frost_rime_guard", "frost_ice_roller", "dancing", "disco_dancing", "jackinthebox", "digger", "balloon", "ladder", "canal_sailor", "pansidong_guard", "pansidong_cocoon", "pansidong_shaman", "gatling_zombie", "jalapeno_zombie"]
const WEIGHTS := [Vector4(48,34,18,0), Vector4(34,33,29,4), Vector4(26,32,33,9), Vector4(22,36,29,13), Vector4(16,33,33,18), Vector4(12,28,37,23), Vector4(10,24,38,28), Vector4(10,22,36,32)]


static func classify(data: ZombieData, boss_entry: bool = false) -> Rank:
	if boss_entry or (data != null and data.zombie_id in SquadPoolExtended.BOSS_ONLY_IDS):
		return Rank.T4
	if data == null:
		return Rank.T0
	var id := data.zombie_id
	if id in ELITES: return Rank.T3
	if id in REINFORCED: return Rank.T2
	if id in MAIN: return Rank.T1
	if id in BASE: return Rank.T0
	var ehp := data.max_health + data.armor_health
	var mechanic := 0.0 if data.trait_id == "" else 12.0
	var score := 0.45 * ehp / 100.0 + 0.25 * data.speed / 10.0 + 0.30 * mechanic
	if data.threat_cost >= 50 or ehp > 1400.0: return Rank.T3
	if data.threat_cost >= 33 or ehp > 700.0 or score >= 6.0: return Rank.T2
	if data.threat_cost >= 19 or ehp > 300.0 or mechanic > 0.0: return Rank.T1
	return Rank.T0


static func label(rank: int) -> String:
	return ["T0 基础", "T1 常规", "T2 强化", "T3 精英", "T4 Boss"][clampi(rank, 0, 4)]


static func stage(node: MapNode) -> int:
	if bool(node.wave_mod.get("travel_mode", false)) or node.act_index > 3: return 7
	if node.act_index <= 1: return 0 if node.col <= 2 else (1 if node.col <= 5 else 2)
	if node.act_index == 2: return 3 if node.col <= 4 else 4
	return 5 if node.col <= 5 else 6


static func uses_weighting(node: MapNode) -> bool:
	return node.is_combat_node()


static func weights(node: MapNode) -> Vector4:
	var idx := stage(node)
	var w: Vector4 = WEIGHTS[idx]
	var difficulty := str(node.wave_mod.get("rank_difficulty", "normal"))
	if idx > 0:
		var bump := 6.0 if difficulty == "nightmare" else (3.0 if difficulty == "hard" else 0.0)
		var elite := w.w + bump
		w = Vector4(w.x, w.y, w.z, 0) * ((100.0 - elite) / (100.0 - w.w)) + Vector4(0, 0, 0, elite)
	if node.node_type == MapNode.NodeType.ELITE:
		w *= Vector4(0.70, 0.85, 1.15, 1.45)
	elif node.node_type == MapNode.NodeType.BOSS:
		w *= Vector4(0.68, 0.84, 1.18, 1.48)
	var sum := w.x + w.y + w.z + w.w
	w *= 100.0 / sum
	if idx == 7 and w.w > 32.0:
		w = Vector4(w.x, w.y, w.z, 0.0) * (68.0 / (100.0 - w.w)) + Vector4(0,0,0,32)
	return w


static func roll_rank(node: MapNode, rng: RandomNumberGenerator) -> Rank:
	var w := weights(node)
	var streak := int(node.get_meta("rank_streak", 0))
	if streak > 0:
		w.w *= 0.45 if streak == 1 else 0.0
	if node.node_type == MapNode.NodeType.ELITE and int(node.get_meta("natural_elite", 0)) == 0 and int(node.get_meta("rank_spent", 0)) * 2 >= int(node.wave_mod.get("rank_budget", 1000)):
		w.w *= 1.60
	var r := rng.randf_range(0, w.x + w.y + w.z + w.w)
	if r < w.x: return Rank.T0
	if r < w.x + w.y: return Rank.T1
	return Rank.T2 if r < w.x + w.y + w.z or w.w <= 0 else Rank.T3


static func pick(pool: Array, fallback: Array, budget: int, counts: Dictionary, cap: Callable, node: MapNode, rng: RandomNumberGenerator) -> ZombieData:
	for wanted in range(roll_rank(node, rng), -1, -1):
		var options := _at_rank(pool, wanted, budget, counts, cap)
		if options.is_empty():
			options = _at_rank(fallback, wanted, budget, counts, cap)
		if options.is_empty(): continue
		var index := rng.randi_range(0, options.size() - 1)
		if wanted == Rank.T3:
			var odds := PackedFloat32Array()
			for z in options: odds.append(pow(0.60, int(counts.get(z.zombie_id, 0))))
			index = rng.rand_weighted(odds)
		node.set_meta("rank_streak", int(node.get_meta("rank_streak", 0)) + 1 if wanted == Rank.T3 else 0)
		if wanted == Rank.T3: node.set_meta("natural_elite", 1)
		var picked := options[index]
		node.set_meta("rank_spent", int(node.get_meta("rank_spent", 0)) + picked.threat_cost)
		return picked
	node.set_meta("rank_streak", 0)
	return null


static func _at_rank(pool: Array, wanted: int, budget: int, counts: Dictionary, cap: Callable) -> Array[ZombieData]:
	var out: Array[ZombieData] = []
	for item in pool:
		var zd := item as ZombieData
		if zd == null or classify(zd) != wanted or zd.zombie_id in ["flag", "yeti_treasure"]:
			continue
		if maxi(8, zd.threat_cost) <= budget and int(counts.get(zd.zombie_id, 0)) < int(cap.call(zd.zombie_id)):
			out.append(zd)
	return out
