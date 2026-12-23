extends RefCounted
class_name SpawnBudgetGuard

const HIGH_AFFIX := ["giant", "frenzied", "tenacious"]
const PAID_AFFIX := ["armored_plus", "frost_immune", "vanguard", "giant", "frenzied", "tenacious"]


static func limits(node: MapNode) -> Dictionary:
	var s := ZombieSpawnRanks.stage(node)
	var travel := s == 7
	var el := node.node_type == MapNode.NodeType.ELITE
	var a := clampi(node.act_index, 1, 3)
	var normal := [0, 1, 3, 3, 6, 5, 9, 12]
	var elite := [0, 2, 4, 5, 8, 7, 11, 12]
	var ceiling := int(elite[s] if el else normal[s])
	if travel and bool(node.wave_mod.get("travel_mode", false)):
		ceiling = mini(12, 7 + floori(log(float(maxi(1, int(node.wave_mod.get("travel_round", 1))))) / log(2.0)))
	var p := (0.45 if travel else float([0.18, 0.30, 0.40][a - 1] if not el else [0.26, 0.38, 0.46][a - 1]))
	var wave_normal := 2 if a >= 3 or travel else 1
	var wave_flag := 4 if a >= 3 or travel else (3 if a == 2 else 2)
	if s == 1 and not el: wave_flag = 1
	return {"total": ceiling, "share": p, "normal_wave": wave_normal, "flag_wave": wave_flag,
		"alive": 5 if travel else a + 1, "icd": 2.4 if travel else float([4.5, 3.2, 2.4][a-1]),
		"final": 2 if node.node_type == MapNode.NodeType.BOSS else wave_flag, "stage": s, "boss": node.node_type == MapNode.NodeType.BOSS}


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
	var out: Array[Dictionary] = []
	# Pay for authored leaders first; preserve their authored identity.
	for e in node.spawn_entries:
		if bool(e.get("elite_captain", false)) or bool(e.get("boss_escort", false)) or bool(e.get("curse_reinforcement", false)): ordered.append(e)
	for e in node.spawn_entries:
		if not (bool(e.get("elite_captain", false)) or bool(e.get("boss_escort", false)) or bool(e.get("curse_reinforcement", false))): ordered.append(e)
	var mech_cap := 2 if node.node_type != MapNode.NodeType.BATTLE or node.act_index >= 3 or ascension >= 5 or int(rules["stage"]) == 7 else 1
	var can_affix_t3 := int(rules["stage"]) >= 4
	var fallback := dr.call("get_zombie", "basic") as ZombieData
	if fallback == null: return
	for raw in ordered:
		var e := raw.duplicate()
		var id := str(e.get("id", "basic"))
		var data := dr.call("get_zombie", id) as ZombieData
		if bool(e.get("boss", false)) or id in ["yeti_treasure", "flag"] or bool(e.get("yeti", false)):
			out.append(e)
			continue
		var rank := ZombieSpawnRanks.classify(data)
		if data == null or rank == ZombieSpawnRanks.Rank.T4: continue
		var cost := maxi(8, data.threat_cost)
		var mechanic := SquadPoolExtended.get_hard_mechanic(id, EncounterSquadCatalog.HARD_MECHANIC_OF)
		var unique_cap := _type_cap(id, node, int(rules["stage"]) == 7)
		if (rank == 3 and (elite_count >= max_t3 or elite_spent + cost > elite_budget)) or (rank >= 2 and high_spent + cost > high_budget) or int(counts.get(id, 0)) >= unique_cap or (mechanic != "" and mechanic not in mechanisms and mechanisms.size() >= mech_cap and not bool(e.get("boss_escort", false))):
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
		if not e.has("affix") and int(rules["stage"]) > 0:
			affix = ZombieAffix.roll_affix(node.act_index, node.col, node.node_type == MapNode.NodeType.ELITE, false, 0, rng)
		if rank == 2 and affix in HIGH_AFFIX and (not can_affix_t3 or elite_count >= max_t3 or elite_spent + cost + 16 > elite_budget or elite_affixed >= elite_affixed_max):
			affix = "armored_plus" if captain else ""
		if rank == 3 and (not can_affix_t3 or elite_affixed >= elite_affixed_max): affix = ""
		var projected := 3 if rank == 2 and affix in HIGH_AFFIX else rank
		var price := (16 if affix in HIGH_AFFIX else 10) if affix in PAID_AFFIX else 0
		if price <= 0 or effort + cost + price > budget or (projected >= 2 and high_spent + cost + price > high_budget) or (projected == 3 and elite_spent + cost + price > elite_budget):
			affix = ""
			price = 0
			projected = rank
		e["affix"] = affix
		e["spawn_rank"] = projected
		if effort == 0: e["rank_rules"] = rules
		out.append(e)
		effort += cost + price
		counts[id] = int(counts.get(id, 0)) + 1
		if mechanic != "" and mechanic not in mechanisms: mechanisms.append(mechanic)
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
	if travel and id in ["gargantuar", "football", "jackinthebox", "zomboni", "catapult"]:
		return (5 if id != "football" else 6)
	if id in ["zomboni", "catapult"] and a == 2: return 3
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
			var id := "frost_bucket" if node.act_index == 2 else ("newspaper" if node.act_index >= 3 else "bucket")
			node.spawn_entries.append({"id": id, "golden": true, "affix": "armored_plus", "curse_reinforcement": true})
