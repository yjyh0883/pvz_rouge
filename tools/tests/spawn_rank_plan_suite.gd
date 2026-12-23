extends RefCounted

class Host extends Node2D:
	var grid_manager: GridManager


static func run(r: Node) -> void:
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 97101)
	_test_samples(r)
	_test_policy(r)
	await _test_live_spawner(r)
	RunData.reset_run()


static func _test_samples(r: Node) -> void:
	var th := DataRegistry.get_theme("day_frontyard")
	var stages: Array = [Vector2i(0,0),Vector2i(0,0),Vector2i(0,0),Vector2i(0,0),Vector2i(0,0),Vector2i(0,0),Vector2i(0,0),Vector2i(0,0)]
	var budgets_ok := true
	var waves_ok := true
	var preview_ok := true
	var queues_ok := true
	var first_failure := ""
	var cf := int(RunData.run_seed)
	for i in range(1000):
		var node := MapNode.new()
		if i >= 800:
			var round_no := 1 + ((i * 23) % 120)
			RunData.run_seed = 48161 + i
			TravelRunService.set_state(RunData, {"active": true, "round": round_no, "scene_id": "sun_frontyard"})
			node = TravelRoundDirector.build_round_node(RunData, DataRegistry)
		else:
			var act := 1 + i / 12 % 3
			node.col = 1 + i % 12
			node.node_type = MapNode.NodeType.BOSS if node.col == 12 else (MapNode.NodeType.ELITE if node.col >= 3 and i % 5 == 0 else MapNode.NodeType.BATTLE)
			MapEncounterBuilder.populate_node_blueprint(node, th, RunRngService.derive_rng(4221 + i, "rank_suite"), ["casual","normal","hard","nightmare"][i % 4], act)
		var rules := node.wave_mod["spawn_rank_rules"] as Dictionary
		var stage := int(rules["stage"])
		var available := int(node.wave_mod["rank_budget"])
		var total := 0
		var high := 0
		var elite := 0
		var elite_paid := 0
		var elite_count := 0
		var regular := 0
		var bosses := 0
		var id_counts: Dictionary = {}
		for e in node.spawn_entries:
			var id := str(e["id"])
			id_counts[id] = int(id_counts.get(id, 0)) + 1
			if bool(e.get("boss", false)):
				bosses += 1
				continue
			if not e.has("spawn_rank"): continue
			var zd := DataRegistry.get_zombie(id)
			var tier := int(e["spawn_rank"])
			var affix := str(e["affix"])
			var amount := maxi(8, zd.threat_cost) + (0 if affix == "" else (16 if affix in SpawnBudgetGuard.HIGH_AFFIX else 10))
			total += amount
			regular += 1
			high += amount if tier >= 2 else 0
			if tier == 3:
				elite_count += 1
				elite += amount
				if affix != "": elite_paid += 1
			budgets_ok = budgets_ok and tier < 4 and (tier != 3 or affix == "" or stage >= 4)
		var safe_budget := regular > 0 and total <= available and high <= floori(available * 0.72) and elite <= floori(available * float(rules["share"])) and elite_count <= int(rules["total"]) and elite_paid <= floori(int(rules["total"]) * 0.40)
		budgets_ok = budgets_ok and safe_budget
		if not safe_budget and first_failure == "":
			first_failure = "trial %d S%d: all %d/%d high %d elite %d (%d units / %d affixes)" % [i, stage+1, total, available, high, elite, elite_count, elite_paid]
		stages[stage] += Vector2i(elite_count, regular)
		var batches := WaveBatchSplitter.split_entries(node.spawn_entries, node.sub_waves)
		var majors := WaveBatchSplitter.get_major_wave_indices(node.sub_waves)
		var planned := 0
		for j in range(batches.size()):
			var wave_elites := 0
			for e in batches[j]:
				var tier := int(e.get("spawn_rank", -1))
				if tier == 3: wave_elites += 1
				waves_ok = waves_ok and (j != 0 or tier < 2)
				waves_ok = waves_ok and (not bool(e.get("boss", false)) or j == batches.size() - 1)
			planned += wave_elites
			waves_ok = waves_ok and wave_elites <= SpawnBudgetGuard.wave_cap(j, batches.size(), majors, rules)
		queues_ok = queues_ok and planned == elite_count and bosses == (1 if node.node_type == MapNode.NodeType.BOSS else 0)
		if i % 100 == 0:
			var saved := RunSaveService._deserialize_node(RunSaveService._serialize_node(node))
			preview_ok = preview_ok and saved.spawn_entries == node.spawn_entries and saved.zombie_preview == node.zombie_preview
			for v in saved.zombie_preview:
				preview_ok = preview_ok and int(v["count"]) == int(id_counts[v["id"]]) and v.has("rank_label")
	RunData.run_seed = cf
	TravelRunService.set_state(RunData, {})
	var by_stage: Array[String] = []
	for n in range(stages.size()):
		var data: Vector2i = stages[n]
		by_stage.append("S%d %.1f%% (%d/%d)" % [n+1, 100.0 * data.x / maxi(1, data.y), data.x, data.y])
	print("RANK-V2 SAMPLE [1000 nodes] ", ", ".join(by_stage))
	r.call("_ok", budgets_ok, "RANK-1: 1000 maps respect paid budget, shares, total caps and elite affixes", first_failure)
	r.call("_ok", waves_ok and queues_ok, "RANK-2: 1000 maps respect opener, wave caps, boss timing and preserve all elite entries")
	r.call("_ok", preview_ok, "RANK-3: saved rosters and strength-labelled previews agree")


static func _test_policy(r: Node) -> void:
	var node := MapNode.new()
	node.act_index = 3
	node.col = 8
	node.wave_mod = {"travel_mode": true, "rank_difficulty": "nightmare"}
	node.node_type = MapNode.NodeType.ELITE
	var w := ZombieSpawnRanks.weights(node)
	var rng := RunRngService.derive_rng(7111, "streak")
	node.set_meta("rank_streak", 2)
	var ok := is_equal_approx(w.x + w.y + w.z + w.w, 100) and w.w <= 32.0
	for i in range(150):
		ok = ok and ZombieSpawnRanks.roll_rank(node, rng) < ZombieSpawnRanks.Rank.T3
	r.call("_ok", ok, "RANK-4: endless 32% weighting cap and third-elite protection")
	var rt := SpawnRankRuntime.new()
	rt.configure({"alive": 3, "icd": 3.2}, true)
	rt.elapsed = 10.0
	rt.record(3, 1)
	var pool: Array[Dictionary] = [{"spawn_rank": 0}, {"spawn_rank": 3}]
	var waits := rt.pick_queue_index(pool, 0) == 0 and is_equal_approx(rt.row_weights([], true)[1], 0.15)
	rt.elapsed += 3.5
	var delayed := rt.pick_queue_index(pool, 1) == 0 and rt.pick_queue_index(pool, 0) == 1
	rt.has_boss = true
	rt.alive = 2
	rt.saturated_seconds = 6.1
	var relief := rt.cap() == 2 and rt.relief(0) and rt.pick_queue_index(pool, 0) == 0
	rt.elapsed += 6.0
	relief = relief and is_equal_approx(rt.row_weights([], true)[1], 1.0)
	r.call("_ok", waits and delayed and relief, "RANK-5: spacing, lane decay, Boss cap and mower/saturation relief")
	var a := TravelDifficultyService.get_round_profile(36, "normal")
	var b := TravelDifficultyService.get_round_profile(100, "normal")
	var c := TravelDifficultyService.get_round_profile(164, "normal")
	r.call("_ok", int(c["raw_budget"]) - int(b["raw_budget"]) < int(b["raw_budget"]) - int(a["raw_budget"]), "RANK-6: endless budget increases sublinearly after round 36")


static func _test_live_spawner(r: Node) -> void:
	var host := Host.new()
	r.add_child(host)
	host.grid_manager = GridManager.new()
	host.add_child(host.grid_manager)
	var sp := ZombieSpawner.new()
	host.add_child(sp)
	sp.set_process(false)
	var th := DataRegistry.get_theme("day_frontyard")
	var rules := {"spawn_rank_rules": {"alive": 1, "icd": 4.5}}
	sp.start_node_wave(4, th, rules, [], 0.0, 1.0, 1)
	sp.is_waiting_for_wave = false
	sp.spawn_queue = [{"id":"football", "spawn_rank":3, "affix":"", "delay":0.15}, {"id":"basic", "spawn_rank":0, "affix":"", "delay":0.15}, {"id":"football", "spawn_rank":3, "affix":"", "delay":0.15}]
	sp.total_spawn_count = 3
	sp._process(0.01)
	sp._process(0.70)
	var first := sp.spawned_count == 2 and sp.spawn_queue.size() == 1
	ZombieSpatialCache.invalidate()
	var spawned_elites := 0
	for z in host.get_children():
		if z is ZombieBase:
			z.set_process(false)
			if int(z.get_meta("spawn_rank", -1)) == 3:
				spawned_elites += 1
				z.is_active = false
	ZombieSpatialCache.invalidate()
	sp._process(1.00)
	var delayed := sp.spawn_queue.size() == 1
	sp._process(4.6)
	r.call("_ok", first and spawned_elites == 1 and delayed and sp.spawn_queue.is_empty(), "RANK-7: actual spawner holds second elite, releases fodder and resumes after ICD")
	var pacing := PvzWavePacingHelper.new()
	pacing.start_wave(false, RunRngService.derive_rng(333, "relief"))
	pacing.natural_countdown = 12.0
	pacing.countdown = 1.0
	pacing.hp_accelerated = true
	sp.wave_active = true
	RunData.wave_mowers_used = 1
	var advanced := pacing.tick(1.1, sp)
	RunData.wave_mowers_used = 0
	r.call("_ok", not advanced and not pacing.hp_accelerated and pacing.countdown > 10.0, "RANK-8: losing a mower cancels already-accelerated countdown")
	pacing.start_wave(false)
	pacing.countdown = 0.0
	sp.spawn_queue.assign([{"id":"football", "spawn_rank":3}])
	var held_wave := not pacing.tick(0.1, sp)
	sp.spawn_queue.clear()
	r.call("_ok", held_wave and pacing.tick(0.1, sp), "RANK-9: an expired wave timer never drops a queued elite")
	host.queue_free()
	await r.get_tree().process_frame
