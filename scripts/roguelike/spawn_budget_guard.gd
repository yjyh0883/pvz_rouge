extends RefCounted
class_name SpawnBudgetGuard

const HIGH_AFFIX := ["giant", "frenzied", "tenacious"]
const PAID_AFFIX := ["armored_plus", "frost_immune", "vanguard", "giant", "frenzied", "tenacious"]
const NO_CONCURRENT_MECH_IDS: Array[String] = [
	"basic", "cone", "bucket", "screendoor", "polevault", "imp", "flag",
	"backup_dancer", "disco_backup_dancer", "duck_tube", "duck_cone", "duck_bucket", "yeti_treasure",
]
const CONCURRENT_MECH_MAP: Dictionary = {
	"balloon": "flying",
	"digger": "digger",
	"zomboni": "ice_vehicle", "bobsled": "ice_vehicle", "frost_ice_roller": "ice_vehicle",
	"catapult": "siege",
	"dancing": "summon", "disco_dancing": "summon", "pansidong_cocoon": "summon", "pansidong_shaman": "summon",
	"gargantuar": "giant_siege", "giga_gargantuar": "giant_siege", "baiguling_lord": "giant_siege",
	"jackinthebox": "rush_burst", "newspaper": "rush_burst", "football": "rush_burst", "frontyard_tackle_captain": "rush_burst",
	"ladder": "breach", "pogo": "breach", "frontyard_bucket_breaker": "breach", "frost_rime_guard": "breach",
}


static func get_concurrent_mech_group(zid: String) -> String:
	if zid == "" or zid in NO_CONCURRENT_MECH_IDS:
		return ""
	if CONCURRENT_MECH_MAP.has(zid):
		return str(CONCURRENT_MECH_MAP[zid])
	var hm: String = SquadPoolExtended.get_hard_mechanic(zid, EncounterSquadCatalog.HARD_MECHANIC_OF)
	if hm == "" or hm == "metal" or hm == "rush":
		return ""
	return hm


static func limits(node: MapNode) -> Dictionary:
	var s := ZombieSpawnRanks.stage(node)
	var travel := s == 7
	var el := node.node_type == MapNode.NodeType.ELITE
	var is_boss := node.node_type == MapNode.NodeType.BOSS
	var diff := str(node.wave_mod.get("rank_difficulty", "normal"))
	var a := clampi(node.act_index, 1, 3)
	var normal := [0, 1, 3, 4, 6, 9, 11, 12]
	var elite := [0, 2, 5, 6, 9, 11, 13, 13]
	var boss := [0, 2, 5, 6, 9, 11, 14, 14]
	var ceiling := int(boss[s] if is_boss else (elite[s] if el else normal[s]))
	if travel and bool(node.wave_mod.get("travel_mode", false)):
		ceiling = mini(12, 7 + floori(log(float(maxi(1, int(node.wave_mod.get("travel_round", 1))))) / log(2.0)))
		if diff == "hard": ceiling = mini(14, ceiling + 1)
		elif diff == "nightmare": ceiling = mini(15, ceiling + 2)
	elif s >= 2:
		ceiling += (2 if diff == "nightmare" else (1 if diff == "hard" else 0))
	var high := el or is_boss
	var p := (0.45 if travel else float([0.18, 0.30, 0.40][a - 1] if not high else [0.28, 0.40, 0.48][a - 1]))
	if diff == "hard": p = minf(0.54, p + 0.03)
	elif diff == "nightmare": p = minf(0.54, p + 0.05)
	var wave_normal := 2 if a >= 3 or travel else 1
	var wave_flag := 4 if a >= 3 or travel else (3 if a == 2 else 2)
	if s == 1 and not high: wave_flag = 1
	var icd := 2.4 if travel else float([4.5, 3.2, 2.4][a - 1])
	if high: icd *= 0.90
	if diff in ["hard", "nightmare"]: icd *= 0.92
	icd = maxf(1.8, icd)
	var mech_live: int = (3 if travel else a) + (1 if high else 0)
	return {"total": ceiling, "share": p, "normal_wave": wave_normal, "flag_wave": wave_flag,
		"alive": 5 if travel else a + 1, "icd": icd, "mech_live": mech_live,
		"final": 2 if is_boss else wave_flag, "stage": s, "boss": is_boss}


static func wave_cap(i: int, n: int, majors: Array[int], rules: Dictionary) -> int:
	if i == 0 or int(rules["stage"]) == 0:
		return 0
	if int(rules["stage"]) == 1 and int(rules["total"]) <= 1 and i != n - 1:
		return 0
	if i == n - 1:
		return int(rules["final"])
	if i < floori(0.4 * n) and i not in majors:
		return 0
	if i in majors:
		return int(rules["flag_wave"])
	return 1 if (i - 1) in majors else int(rules["normal_wave"])


static func apply(node: MapNode, dr: Node, budget: int, rng: RandomNumberGenerator, ascension: int = 0) -> void:
	if dr == null or budget <= 0:
		return
	var rules := limits(node)
	node.wave_mod["spawn_rank_rules"] = rules.duplicate()
	var majors := WaveBatchSplitter.get_major_wave_indices(node.sub_waves)
	var capacity := 0
	for i in range(node.sub_waves): capacity += wave_cap(i, node.sub_waves, majors, rules)
	var max_t3 := mini(int(rules["total"]), capacity)
	var elite_budget := floori(budget * float(rules["share"]))
	var high_budget := floori(budget * 0.72)
	var elite_affixed_max := floori(max_t3 * 0.40)
	var effort := 0
	var high_spent := 0
	var elite_spent := 0
	var elite_count := 0
	var elite_affixed := 0
	var mechanisms: Array[String] = []
	var counts: Dictionary = {}
	_append_curse_reinforcements(node, rng, majors.size())
	ZombieNaturalPool.sanitize_node(node)
	var ordered: Array[Dictionary] = []
	var leaders: Array[Dictionary] = []
	var unique_t3: Array[Dictionary] = []
	var unique_other: Array[Dictionary] = []
	var duplicates: Array[Dictionary] = []
	var seen_ids: Dictionary = {}
	var out: Array[Dictionary] = []
	# Pay for authored leaders first; preserve unique T3 and unique lower ranks before duplicates.
	for e in node.spawn_entries:
		var eid := str(e.get("id", "basic"))
		var is_spec := bool(e.get("boss", false)) or eid in ["yeti_treasure", "flag"] or bool(e.get("yeti", false))
		var is_lead := bool(e.get("elite_captain", false)) or bool(e.get("boss_escort", false)) or bool(e.get("curse_reinforcement", false))
		if is_lead or is_spec:
			leaders.append(e)
			if not is_spec:
				seen_ids[eid] = true
	var rem_uniq_t3_cost := 0
	for e in node.spawn_entries:
		var eid := str(e.get("id", "basic"))
		var is_spec := bool(e.get("boss", false)) or eid in ["yeti_treasure", "flag"] or bool(e.get("yeti", false))
		var is_lead := bool(e.get("elite_captain", false)) or bool(e.get("boss_escort", false)) or bool(e.get("curse_reinforcement", false))
		if is_lead or is_spec:
			continue
		if not seen_ids.has(eid):
			seen_ids[eid] = true
			var ed := dr.call("get_zombie", eid) as ZombieData
			if ed != null and ZombieSpawnRanks.classify(ed) == ZombieSpawnRanks.Rank.T3:
				var marked := e.duplicate()
				marked["_uniq_t3"] = true
				unique_t3.append(marked)
				rem_uniq_t3_cost += maxi(8, ed.threat_cost)
			else:
				unique_other.append(e)
		else:
			duplicates.append(e)
	ordered.append_array(leaders)
	ordered.append_array(unique_t3)
	ordered.append_array(unique_other)
	ordered.append_array(duplicates)
	var mech_cap := ClassicRosterPlanner.get_mech_cap(node, ascension, int(rules["stage"]))
	var can_affix_t3 := int(rules["stage"]) >= 4
	var fallback := dr.call("get_zombie", "basic") as ZombieData
	if fallback == null: return
	for raw in ordered:
		var e := raw.duplicate()
		var is_uniq_t3 := bool(e.get("_uniq_t3", false))
		e.erase("_uniq_t3")
		var id := str(e.get("id", "basic"))
		var data := dr.call("get_zombie", id) as ZombieData
		if bool(e.get("boss", false)) or id in ["yeti_treasure", "flag"] or bool(e.get("yeti", false)):
			out.append(e)
			continue
		var rank := ZombieSpawnRanks.classify(data)
		if data == null or rank == ZombieSpawnRanks.Rank.T4: continue
		var cost := maxi(8, data.threat_cost)
		if is_uniq_t3:
			rem_uniq_t3_cost = maxi(0, rem_uniq_t3_cost - cost)
		var mechanic := SquadPoolExtended.get_hard_mechanic(id, EncounterSquadCatalog.HARD_MECHANIC_OF)
		var unique_cap := _type_cap(id, node, int(rules["stage"]) == 7)
		if (rank == 3 and (elite_count >= max_t3 or elite_spent + cost > elite_budget)) or (rank >= 2 and high_spent + cost > high_budget) or int(counts.get(id, 0)) >= unique_cap or (mechanic != "" and id != "screendoor" and mechanic not in mechanisms and mechanisms.size() >= mech_cap and not bool(e.get("boss_escort", false))):
			id = "basic"
			cost = maxi(8, fallback.threat_cost)
			rank = ZombieSpawnRanks.Rank.T0
			mechanic = ""
			e = {"id": id, "golden": false, "affix": ""}
		if effort + cost > budget:
			if effort + maxi(8, fallback.threat_cost) > budget: continue
			id = "basic"
			cost = maxi(8, fallback.threat_cost)
			rank = ZombieSpawnRanks.Rank.T0
			mechanic = ""
			e = {"id": id, "golden": false, "affix": ""}
		var affix := str(e.get("affix", ""))
		var captain := bool(e.get("elite_captain", false))
		var diff_sub := 3 if str(node.wave_mod.get("rank_difficulty", "normal")) == "nightmare" else (2 if str(node.wave_mod.get("rank_difficulty", "normal")) == "hard" else 0)
		if not e.has("affix") and int(rules["stage"]) > 0:
			affix = ZombieAffix.roll_affix(node.act_index, node.col, node.node_type != MapNode.NodeType.BATTLE, false, diff_sub, rng)
		if rank == 2 and affix in HIGH_AFFIX and (not can_affix_t3 or elite_count >= max_t3 or elite_spent + cost + 16 > elite_budget or elite_affixed >= elite_affixed_max):
			affix = "armored_plus" if captain else ""
		if rank == 3 and (not can_affix_t3 or elite_affixed >= elite_affixed_max): affix = ""
		var projected := 3 if rank == 2 and affix in HIGH_AFFIX else rank
		var price := (16 if affix in HIGH_AFFIX else 10) if affix in PAID_AFFIX else 0
		var reserve_short := (rank == 3 and elite_spent + cost + price + rem_uniq_t3_cost > elite_budget)
		if price <= 0 or reserve_short or effort + cost + price > budget or (projected >= 2 and high_spent + cost + price > high_budget) or (projected == 3 and elite_spent + cost + price > elite_budget):
			affix = ""
			price = 0
			projected = rank
		e["affix"] = affix
		e["spawn_rank"] = projected
		if effort == 0: e["rank_rules"] = rules
		out.append(e)
		effort += cost + price
		counts[id] = int(counts.get(id, 0)) + 1
		if mechanic != "" and id != "screendoor" and mechanic not in mechanisms: mechanisms.append(mechanic)
		if projected >= 2: high_spent += cost + price
		if projected == 3:
			elite_count += 1
			elite_spent += cost + price
			if affix != "": elite_affixed += 1
	node.wave_mod["rank_budget_used"] = effort
	node.wave_mod["rank_elite_spent"] = elite_spent
	node.wave_mod["rank_heavy_spent"] = high_spent
	node.spawn_entries = out


static func _type_cap(id: String, node: MapNode, travel: bool) -> int:
	var a := clampi(node.act_index, 1, 3)
	var el := node.node_type == MapNode.NodeType.ELITE
	if travel and id == "giga_gargantuar":
		return 3 if (el or node.node_type == MapNode.NodeType.BOSS) else 2
	if travel and id in ["gargantuar", "disco_dancing", "football", "jackinthebox", "zomboni", "catapult"]:
		return (5 if id != "football" else 6)
	if id in ["zomboni", "catapult"] and a == 2: return 3
	if not travel and not ZombieNaturalPool.expanded():
		return ClassicRosterPlanner.get_classic_level_cap(id, a, node.col, el, node.node_type == MapNode.NodeType.BOSS)
	return EncounterSquadCatalog.get_zombie_level_cap(id, a, el, node.node_type == MapNode.NodeType.BOSS)



static func _append_curse_reinforcements(node: MapNode, rng: RandomNumberGenerator, flags: int) -> void:
	if node.node_type != MapNode.NodeType.BATTLE or ZombieSpawnRanks.stage(node) == 0:
		return
	var loop := Engine.get_main_loop() as SceneTree
	var rd := loop.root.get_node_or_null("RunData") if loop != null else null
	if rd == null:
		return
	var sub_rng := RandomNumberGenerator.new()
	sub_rng.seed = hash([rng.state, node.wave_num, "rank_horn"])
	for i in range(flags):
		if PowerCurseItemEffects.should_spawn_horn_elite(sub_rng, rd):
			var id := "frost_bucket" if node.act_index == 2 else (BossRosterCatalog.ACT3_ELITE_CAPTAINS[posmod(node.col + i, BossRosterCatalog.ACT3_ELITE_CAPTAINS.size())] if node.act_index >= 3 else "bucket")
			node.spawn_entries.append({"id": id, "golden": true, "affix": "armored_plus", "curse_reinforcement": true})
