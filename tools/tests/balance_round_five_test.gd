extends RefCounted
class_name BalanceRoundFiveTest

## 第五轮平衡调整专项回归测试


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


static func run(r: Node) -> void:
	print("\n---------- Z. 第五轮平衡调整专项回归 ----------")
	_test_f1_opening_relief(r)
	await _test_swarm_and_puff_shroom_tuning(r)
	await _test_boss_ehp_targets(r)
	_test_core_item_weights_and_elite_loot(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_f1_opening_relief(r: Node) -> void:
	var th: ThemeData = DataRegistry.get_theme("day_frontyard")
	var rng := RunRngService.derive_rng(65101, "r5_f1", 1)
	var n1 := MapNode.new()
	n1.node_type = MapNode.NodeType.BATTLE
	n1.col = 1
	MapEncounterBuilder.populate_node_blueprint(n1, th, rng, "normal", 1)
	var cones := 0
	var types := {}
	for e in n1.spawn_entries:
		var zid: String = str((e as Dictionary).get("id", ""))
		if zid == "flag":
			continue
		types[zid] = true
		if zid == "cone":
			cones += 1
	var budget: int = int(n1.wave_mod.get("rank_budget", 999))
	var d_cfg: Dictionary = DifficultyConfig.get_tier("normal")
	var qres: Dictionary = ZombieQueueBuilder.build_spawn_queue(n1.spawn_entries, 1, 0, n1.wave_mod, d_cfg, 1, 2.55, -1.0, RunData)
	var q: Array = qres["queue"] as Array
	var op0_delay: float = float((q[q.size() - 1] as Dictionary).get("delay", 0.0)) if not q.is_empty() else 0.0
	var op1_delay: float = float((q[q.size() - 2] as Dictionary).get("delay", 0.0)) if q.size() >= 2 else 0.0
	var ok_f1: bool = budget <= 170 and cones <= 2 and types.size() >= 3 and op0_delay >= 3.19 and op1_delay >= 3.19
	_ok(r, ok_f1,
		"R5-1: F1预算<=170、路障<=2、种类>=3且前2只开局怪间隔>=3.2s",
		"budget=%d cones=%d types=%d d0=%.2f d1=%.2f" % [budget, cones, types.size(), op0_delay, op1_delay])


static func _test_swarm_and_puff_shroom_tuning(r: Node) -> void:
	var pd: PlantData = DataRegistry.get_plant("puff_shroom")
	var pd_ok: bool = pd != null and pd.sun_cost == 0 and is_equal_approx(pd.attack_cooldown, 1.65) and is_equal_approx(pd.cooldown_time, 10.0)

	RunData.start_brain_run("ocd", ["puff_shroom", "fume_shroom", "sun_shroom"], "day_frontyard", "normal", 65102)
	RunData.add_item("spore_censer")
	RunData.add_item("night_dew")
	RunData.add_item("mycelium_network")
	var gm := await r.call("_spawn_game") as GameManager
	var cap_ok := false
	var adj_ok := false
	if gm != null:
		gm.zombie_spawner.set_process(false)
		gm.wave_director.set_process(false)
		var p_ps := load("res://scenes/plants/puff_shroom.tscn") as PackedScene
		var placed := 0
		var center_p: PlantBase = null
		for row_i in range(4):
			for col_i in range(5):
				if placed >= 18:
					break
				var p := p_ps.instantiate() as PlantBase
				p.setup(pd, 1, 0, 0)
				if gm.grid_manager.place_plant(p, row_i, col_i):
					gm.add_child(p)
					if row_i == 1 and col_i == 1:
						center_p = p
					placed += 1
				else:
					p.queue_free()
		var live_spd: float = BuildCombatOffense.get_live_attack_speed_mult(RunData)
		cap_ok = is_equal_approx(live_spd, 1.55)
		if center_p != null:
			var adj_m: float = ExtendedSynergyHelper.get_plant_local_mult(center_p, "attack_cooldown")
			adj_ok = is_equal_approx(adj_m, 1.0 / 1.18)
		await r.call("_free_game", gm)
	_ok(r, pd_ok and cap_ok and adj_ok,
		"R5-2: 小喷菇0☀/1.65s/10s冷、菌群实时攻速上限1.55x、mushroom(3)邻菇共振1/1.18",
		"pd=%s cap=%s adj=%s" % [str(pd_ok), str(cap_ok), str(adj_ok)])


static func _test_boss_ehp_targets(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 65103)
	RunData.ensure_map_initialized()
	var th: ThemeData = DataRegistry.get_theme("day_frontyard")
	var sp := ZombieSpawner.new()
	r.add_child(sp)
	await r.get_tree().process_frame
	var targets := {1: 4000.0, 2: 11000.0}
	var all_ok := true
	var info: Array[String] = []
	for act_i: int in [1, 2, 3]:
		var m := MapGenerator.generate_run_map("day_frontyard", 65103, "normal", act_i)
		var nd: MapNode = m[12][0] as MapNode
		RunData.current_act = act_i
		RunData.next_wave_mod = nd.wave_mod.duplicate(true)
		var entry := {}
		for e in nd.spawn_entries:
			if bool(e.get("boss", false)):
				entry = e.duplicate(true)
				break
		sp.start_node_wave(nd.wave_num, th, nd.wave_mod, [entry])
		sp._spawn_from_entry(entry)
		var ehp := -1.0
		for ch in r.get_children():
			if ch is ZombieBase and (ch as ZombieBase).is_boss:
				var zb := ch as ZombieBase
				ehp = zb.current_health + zb.current_armor_health
				zb.queue_free()
		var bid: String = str(nd.wave_mod.get("boss_id", ""))
		var exp_hp: float = float(targets.get(act_i, 30000.0 if bid == "red_eye_tyrant" else (26000.0 if bid == "baiguling_lord" else 28000.0)))
		if absf(ehp - exp_hp) > 2.0:
			all_ok = false
		info.append("A%d=%.0f/%.0f" % [act_i, ehp, exp_hp])
	sp.is_spawning = false; sp.spawn_queue.clear()
	sp.queue_free()
	await r.get_tree().process_frame
	_ok(r, all_ok, "R5-3: F12=4k / F24=11k / F36=26k|30k 首领血量精确落地", " ".join(info))


static func _test_core_item_weights_and_elite_loot(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower", "threepeater"], "day_frontyard", "normal", 65104)
	RunData.ensure_map_initialized()
	RunData.current_wave = 10
	var elite_loot: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(RunData, 2, RunRngService.derive_rng(65104, "elite", 10))
	var w_ok: bool = is_equal_approx(ShopWeightHelper.CORE_ITEM_WEIGHT, 2.00) and is_equal_approx(ShopWeightHelper.MAX_SYNERGY_CORE_MULT, 2.40)
	_ok(r, w_ok and elite_loot.size() == 2,
		"R5-4: 商店核心饰品权重2.00/上限2.40且精英2选1饰品正常接入动态加权",
		"w=%.2f/%.2f n=%d" % [ShopWeightHelper.CORE_ITEM_WEIGHT, ShopWeightHelper.MAX_SYNERGY_CORE_MULT, elite_loot.size()])
