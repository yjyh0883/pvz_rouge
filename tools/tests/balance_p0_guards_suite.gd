extends RefCounted

class Host extends Node2D:
	var grid_manager: GridManager


static func run(r: Node) -> void:
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 97201)
	_test_mech_limits_and_planner(r)
	_test_runtime_mech_gate(r)
	await _test_live_spawner_mech_stagger(r)
	_test_shop_guarantees_do_not_clobber_counter(r)
	_test_counter_clears_when_covered(r)
	RunData.reset_run()


static func _test_mech_limits_and_planner(r: Node) -> void:
	var limits_ok := true
	for act_i: int in [1, 2, 3]:
		var n_b := MapNode.new(); n_b.act_index = act_i; n_b.col = 5; n_b.node_type = MapNode.NodeType.BATTLE
		var n_e := MapNode.new(); n_e.act_index = act_i; n_e.col = 5; n_e.node_type = MapNode.NodeType.ELITE
		var n_boss := MapNode.new(); n_boss.act_index = act_i; n_boss.col = 12; n_boss.node_type = MapNode.NodeType.BOSS
		limits_ok = limits_ok and int(SpawnBudgetGuard.limits(n_b)["mech_live"]) == act_i
		limits_ok = limits_ok and int(SpawnBudgetGuard.limits(n_e)["mech_live"]) == act_i + 1
		limits_ok = limits_ok and int(SpawnBudgetGuard.limits(n_boss)["mech_live"]) == act_i + 1
	var n_tr := MapNode.new(); n_tr.act_index = 1; n_tr.col = 1; n_tr.node_type = MapNode.NodeType.BATTLE; n_tr.wave_mod = {"travel_mode": true}
	var n_tre := MapNode.new(); n_tre.act_index = 1; n_tre.col = 3; n_tre.node_type = MapNode.NodeType.ELITE; n_tre.wave_mod = {"travel_mode": true}
	limits_ok = limits_ok and int(SpawnBudgetGuard.limits(n_tr)["mech_live"]) == 3 and int(SpawnBudgetGuard.limits(n_tre)["mech_live"]) == 4

	var th := DataRegistry.get_theme("day_frontyard")
	var preserved := true
	var stagger_ok := true
	var detail := ""
	for i: int in range(200):
		var act := 1 + (i % 3)
		var col := 4 + (i % 8)
		var node := MapNode.new()
		node.col = col
		node.node_type = MapNode.NodeType.BOSS if col == 12 else (MapNode.NodeType.ELITE if i % 4 == 0 else MapNode.NodeType.BATTLE)
		MapEncounterBuilder.populate_node_blueprint(node, th, RunRngService.derive_rng(8100 + i, "p0g_plan"), "normal", act)
		var elite_n := 0
		for e: Variant in node.spawn_entries:
			if int((e as Dictionary).get("spawn_rank", -1)) == 3:
				elite_n += 1
		var batches := WaveBatchSplitter.split_entries(node.spawn_entries, node.sub_waves)
		var planned := 0
		for b: Variant in batches:
			for e: Variant in (b as Array):
				if int((e as Dictionary).get("spawn_rank", -1)) == 3:
					planned += 1
		if planned != elite_n:
			preserved = false
			detail = "trial %d planned=%d elite=%d" % [i, planned, elite_n]
	r.call("_ok", limits_ok and preserved and stagger_ok, "P0G-1: mech_live limits (1/2/3/3 & 2/3/4/4) and 200-map wave planner preserves all elites", detail)


static func _test_runtime_mech_gate(r: Node) -> void:
	var rt := SpawnRankRuntime.new()
	rt.configure({"alive": 4, "icd": 0.0, "mech_live": 2}, true)
	rt.elapsed = 10.0
	rt.record(3, 0, "balloon")
	rt.record(3, 1, "digger")
	var blocked_new: bool = not rt.can_spawn_mech("zomboni")
	var allow_same: bool = rt.can_spawn_mech("balloon")
	var allow_basic: bool = rt.can_spawn_mech("basic")
	var queue: Array[Dictionary] = [
		{"id": "basic", "spawn_rank": 0, "flag_sub_batch": 1},
		{"id": "zomboni", "spawn_rank": 3, "flag_sub_batch": 1},
	]
	var pick_fodder: bool = rt.pick_queue_index(queue, 0) == 0
	var queue_same: Array[Dictionary] = [
		{"id": "basic", "spawn_rank": 0, "flag_sub_batch": 1},
		{"id": "balloon", "spawn_rank": 3, "flag_sub_batch": 1},
	]
	var pick_same: bool = rt.pick_queue_index(queue_same, 0) == 1
	var queue_boss: Array[Dictionary] = [
		{"id": "basic", "spawn_rank": 0, "flag_sub_batch": 1},
		{"id": "pansidong_queen", "boss": true, "spawn_rank": 4, "flag_sub_batch": 1},
	]
	var queue_banner: Array[Dictionary] = [
		{"id": "basic", "spawn_rank": 0, "flag_sub_batch": 1},
		{"id": "flag", "banner": "final", "flag_sub_batch": 1},
	]
	var boss_banner_ok: bool = rt.pick_queue_index(queue_boss, 0) == 1 and rt.pick_queue_index(queue_banner, 0) == 1
	rt.alive_mechs.erase("digger")
	var release_ok: bool = rt.can_spawn_mech("zomboni") and rt.pick_queue_index(queue, 0) == 1
	r.call("_ok", blocked_new and allow_same and allow_basic and pick_fodder and pick_same and boss_banner_ok and release_ok,
		"P0G-2: SpawnRankRuntime gates 3rd distinct mechanic, allows same-mech/fodder/boss/banner, releases on clear")


static func _test_live_spawner_mech_stagger(r: Node) -> void:
	var host := Host.new()
	r.add_child(host)
	host.grid_manager = GridManager.new()
	host.add_child(host.grid_manager)
	var sp := ZombieSpawner.new()
	host.add_child(sp)
	sp.set_process(false)
	var th := DataRegistry.get_theme("day_frontyard")
	var rules := {"spawn_rank_rules": {"alive": 4, "icd": 0.0, "mech_live": 2}}
	sp.start_node_wave(12, th, rules, [], 0.0, 1.0, 1)
	sp.is_waiting_for_wave = false
	sp.spawn_queue = [
		{"id": "zomboni", "spawn_rank": 3, "affix": "", "delay": 0.1, "flag_sub_batch": 1},
		{"id": "digger", "spawn_rank": 3, "affix": "", "delay": 0.1, "flag_sub_batch": 1},
		{"id": "balloon", "spawn_rank": 3, "affix": "", "delay": 0.1, "flag_sub_batch": 1},
	]
	sp.total_spawn_count = 3
	sp._process(0.05)
	sp._process(0.20)
	var held_third := sp.spawned_count == 2 and sp.spawn_queue.size() == 1
	for z in host.get_children():
		if z is ZombieBase:
			z.set_process(false)
			if (z as ZombieBase).zombie_data != null and (z as ZombieBase).zombie_data.zombie_id == "digger":
				(z as ZombieBase).is_active = false
	ZombieSpatialCache.invalidate()
	sp._process(0.20)
	var released_all := sp.spawned_count == 3 and sp.spawn_queue.is_empty()
	r.call("_ok", held_third and released_all,
		"P0G-3: Live ZombieSpawner holds 3rd distinct mechanic and releases all without dropping entries",
		"held=%s released=%s left=%d" % [str(held_third), str(released_all), sp.spawn_queue.size()])
	host.queue_free()
	await r.get_tree().process_frame


static func _make_mechanic_map(mech: String, zid: String, zname: String) -> MapNode:
	var target := MapNode.new()
	target.node_type = MapNode.NodeType.BATTLE
	target.col = 5
	target.act_index = 2
	target.time_of_day = "day"
	target.terrain_preset = "standard"
	target.env_hazard = EnvironmentService.get_hazard_template("clear")
	target.wave_mod = {"id": "calm", "mechanic_tags": [mech]}
	target.zombie_preview = [{"id": zid, "name": zname, "count": 4}]
	var root := MapNode.new()
	root.col = 4
	root.connected_nodes.append(target)
	return root


static func _test_shop_guarantees_do_not_clobber_counter(r: Node) -> void:
	# (a) f12_core_item_guaranteed + flying node ahead (zero anti-air)
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 97210)
	RunData.current_wave = 12
	RunData.current_act = 2
	RunData.gold = 200
	var root_fly := _make_mechanic_map("flying", "balloon", "气球僵尸")
	RunData.current_map = {"layers": [[root_fly]], "current_node": root_fly, "current_layer": 4}
	RunModifierHelper.set_mod(RunData, "f12_core_item_guaranteed", true)
	var offers_f12 := ShopService.roll_shop_offers(12, "day_frontyard", 5, 1.0, RunRngService.derive_rng(97210, "p0g_f12", 12))
	var ok_f12 := offers_f12.size() >= 2 \
		and str(offers_f12[0].get("counter_tag", "")) == "流派保底" \
		and str(offers_f12[1].get("plant_id", "")) in (EncounterSquadCatalog.MECHANIC_COUNTERS["flying"] as Array)

	# (b) coronation_rare_guaranteed + digger node ahead (zero anti-digger)
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 97211)
	RunData.current_wave = 12
	RunData.current_act = 2
	RunData.gold = 200
	var root_dig := _make_mechanic_map("digger", "digger", "矿工僵尸")
	RunData.current_map = {"layers": [[root_dig]], "current_node": root_dig, "current_layer": 4}
	RunModifierHelper.set_mod(RunData, "coronation_rare_guaranteed", true)
	var offers_cor := ShopService.roll_shop_offers(12, "day_frontyard", 5, 1.0, RunRngService.derive_rng(97211, "p0g_cor", 12))
	var ok_cor := offers_cor.size() >= 2 \
		and str(offers_cor[0].get("counter_tag", "")) == "加冕稀世" \
		and str(offers_cor[1].get("plant_id", "")) in (EncounterSquadCatalog.MECHANIC_COUNTERS["digger"] as Array)
	r.call("_ok", ok_f12 and ok_cor,
		"P0G-4: Shop guarantees (slot 0) preserve urgent counter offer in slot 1",
		"f12=%s cor=%s" % [str(ok_f12), str(ok_cor)])


static func _test_counter_clears_when_covered(r: Node) -> void:
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 97212)
	RunData.current_wave = 11
	RunData.current_act = 2
	RunData.gold = 200
	var root_fly := _make_mechanic_map("flying", "balloon", "气球僵尸")
	RunData.current_map = {"layers": [[root_fly]], "current_node": root_fly, "current_layer": 4}
	var loot_miss := PostBattleLootHelper.roll_battle_plant_rewards(RunData, false, 3, RunRngService.derive_rng(97212, "p0g_loot", 11))
	var miss_slot0_ok := not loot_miss.is_empty() and str(loot_miss[0].get("plant_id", "")) in (EncounterSquadCatalog.MECHANIC_COUNTERS["flying"] as Array)

	RunData.add_plant_card("blover", 1, false)
	var shop_plants := DataRegistry.query_plants_by_tags(["common"])
	var owned_tiers := {"sunflower": 1, "peashooter": 1, "wallnut": 1, "blover": 1}
	var pick_after := ShopCounterHelper.pick_counter_offer(
		RunData, 11, shop_plants, owned_tiers, 1.0, [], [],
		RunRngService.derive_rng(97212, "p0g_cov", 11),
		Callable(ShopService, "_build_plant_offer"), Callable(ShopService, "_build_item_offer")
	)
	var filtered_after := ShopCounterHelper.filter_post_battle_counter_pool(RunData, shop_plants, 2)
	r.call("_ok", miss_slot0_ok and pick_after.is_empty() and filtered_after.is_empty(),
		"P0G-5: Missing anti-air injects post-battle slot 0 counter; owning blover clears forced counter",
		"miss=%s pick_empty=%s filt_empty=%s" % [str(miss_slot0_ok), str(pick_after.is_empty()), str(filtered_after.is_empty())])
