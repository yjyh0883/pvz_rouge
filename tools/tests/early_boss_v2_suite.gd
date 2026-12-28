extends RefCounted

static func _check(r: Node, value: bool, label: String, extra: String = "") -> void:
	r.call("_ok", value, "STS-SINGLE-BOSS " + label, extra)

static func _node(col: int) -> MapNode:
	return RunData.ensure_map_initialized()[col][0] as MapNode

static func _start(act: int, diff: String) -> void:
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut", "snow_pea"], "day_frontyard", diff, 60542)
	RunData.current_act = act
	RunData.current_map.clear()
	RunData.ensure_map_initialized()

static func run(r: Node) -> void:
	ZombieNaturalPool.set_test_override(0)
	_test_single_boss_and_sts_map_rules(r)
	_test_easy_vs_hard_pool(r)
	_test_demoted_elite_classification_and_roster(r)
	await _test_demoted_elites_runtime(r)
	await _test_boss_cap_preserved_when_boss_flagged(r)
	RunData.reset_run()
	ZombieNaturalPool.set_test_override(1)

static func _test_single_boss_and_sts_map_rules(r: Node) -> void:
	var topology_ok := true
	var rules_ok := true
	var err := ""
	for act in [1, 2, 3]:
		var elite_min := CombatPoolHelper.get_elite_min_layer(act)
		var rest_min := CombatPoolHelper.get_rest_min_layer()
		for sd in range(601, 616):
			var layers := MapGenerator.generate_run_map("day_frontyard", sd, "normal", act)
			if layers.size() != 13:
				topology_ok = false; err = "A%d s%d size=%d" % [act, sd, layers.size()]; break
			for col in range(1, 12):
				for n_v in layers[col]:
					var n := n_v as MapNode
					if n.node_type == MapNode.NodeType.BOSS or n.is_early_boss():
						topology_ok = false; err = "mid boss at A%d s%d col%d" % [act, sd, col]
					if col == 1 and n.node_type != MapNode.NodeType.BATTLE:
						rules_ok = false; err = "L1 not BATTLE at A%d s%d" % [act, sd]
					if col == 2 and not (n.node_type in [MapNode.NodeType.BATTLE, MapNode.NodeType.EVENT]):
						rules_ok = false; err = "L2 bad type at A%d s%d" % [act, sd]
					if col < elite_min and n.node_type == MapNode.NodeType.ELITE:
						rules_ok = false; err = "early ELITE at A%d s%d col%d" % [act, sd, col]
					if (col < rest_min or col == 10) and n.node_type == MapNode.NodeType.REST:
						rules_ok = false; err = "bad REST at A%d s%d col%d" % [act, sd, col]
					if col == MapGenerator.MID_TREASURE_LAYER and n.node_type != MapNode.NodeType.TREASURE:
						rules_ok = false; err = "L6 not TREASURE at A%d s%d" % [act, sd]
					if col == 11 and n.node_type != MapNode.NodeType.REST:
						rules_ok = false; err = "L11 not REST at A%d s%d" % [act, sd]
					if col < 10:
						for c_v in n.connected_nodes:
							var ch := c_v as MapNode
							if ch != null and n.node_type == ch.node_type and n.node_type in [MapNode.NodeType.ELITE, MapNode.NodeType.REST, MapNode.NodeType.SHOP]:
								rules_ok = false; err = "adj dup type %d at A%d s%d col%d" % [int(n.node_type), act, sd, col]
			var fin := layers[12][0] as MapNode
			if not fin.is_act_boss() or not bool(fin.wave_mod.get("absolute_base_stats", false)):
				topology_ok = false; err = "L12 not act boss A%d s%d" % [act, sd]
	_check(r, topology_ok, "3 acts x 15 seeds have strictly 1 Boss per act (L12 only)", err)
	_check(r, rules_ok, "StS rules: L1 battle, early elite/rest protection, L6 treasure, L10 no rest, L11 rest, no adj ELITE/REST/SHOP", err)

static func _test_easy_vs_hard_pool(r: Node) -> void:
	var dr := DataRegistry
	var th := dr.get_theme("day_frontyard") as ThemeData
	var pool_ok := true
	var detail := ""
	for pair in [[1, 3, 4], [2, 2, 3], [3, 2, 3]]:
		var act := int(pair[0]); var easy_col := int(pair[1]); var hard_col := int(pair[2])
		var n_easy := MapNode.new(); n_easy.col = easy_col; n_easy.node_type = MapNode.NodeType.BATTLE
		var n_hard := MapNode.new(); n_hard.col = hard_col; n_hard.node_type = MapNode.NodeType.BATTLE
		MapEncounterBuilder.populate_node_blueprint(n_easy, th, RunRngService.derive_rng(8200 + act, "pool_cmp"), "normal", act)
		MapEncounterBuilder.populate_node_blueprint(n_hard, th, RunRngService.derive_rng(8200 + act, "pool_cmp"), "normal", act)
		var easy_norm_b := float(n_easy.wave_mod.get("rank_budget", 0)) / maxf(0.1, float(n_easy.wave_mod.get("count_mult", 1.0)))
		var hard_norm_b := float(n_hard.wave_mod.get("rank_budget", 0)) / maxf(0.1, float(n_hard.wave_mod.get("count_mult", 1.0)))
		var ok := (
			not n_easy.is_hard_battle() and n_hard.is_hard_battle()
			and str(n_easy.wave_mod.get("combat_tier", "")) == "easy"
			and str(n_hard.wave_mod.get("combat_tier", "")) == "hard"
			and n_easy.get_type_name() == "普通战" and n_hard.get_type_name() == "困难战"
			and hard_norm_b > easy_norm_b
			and CombatPoolHelper.get_hard_pool_budget_mult(act, hard_col, MapNode.NodeType.BATTLE) > 1.0
			and ("困难战" in n_hard.node_name) and ("遭遇战" in n_easy.node_name)
			and is_equal_approx(CombatPoolHelper.get_hard_pool_reward_mult(n_easy.wave_mod), 1.0)
			and is_equal_approx(CombatPoolHelper.get_hard_pool_reward_mult(n_hard.wave_mod), 1.12)
		)
		if not ok:
			pool_ok = false
			detail = "A%d easy=%s/%s hard=%s/%s" % [act, n_easy.get_type_name(), str(n_easy.wave_mod.get("rank_budget", 0)), n_hard.get_type_name(), str(n_hard.wave_mod.get("rank_budget", 0))]
	_check(r, pool_ok, "Easy Pool vs Hard Pool split, budget, +12% reward mult, and labels", detail)

static func _test_demoted_elite_classification_and_roster(r: Node) -> void:
	var expected_ehp := {
		"frontyard_bucket_breaker": 1100.0,
		"frontyard_tackle_captain": 1400.0,
		"frost_rime_guard": 1750.0,
		"frost_ice_roller": 1950.0,
	}
	var cls_ok := true
	var detail := ""
	for zid: String in CombatPoolHelper.DEMOTED_ELITE_IDS:
		var zd := DataRegistry.get_zombie(zid)
		var ok := (
			zd != null
			and ZombieSpawnRanks.classify(zd) == ZombieSpawnRanks.Rank.T3
			and not (zid in SquadPoolExtended.BOSS_ONLY_IDS)
			and ZombieNaturalPool.allows(zid)
			and absf(zd.max_health + zd.armor_health - float(expected_ehp[zid])) < 0.5
		)
		if not ok:
			cls_ok = false; detail = zid
	var variants_ok := true
	var extra_ids: Array[String] = []
	for ev_v in BossRosterCatalog.ELITE_VARIANTS:
		extra_ids.append(str((ev_v as Dictionary).get("id", "")))
	for req: String in ["el_bucket_breaker", "el_tackle_captain", "el_rime_guard", "el_ice_roller"]:
		if not (req in extra_ids): variants_ok = false
	var a1_el := MapNode.new(); a1_el.act_index = 1; a1_el.col = 5; a1_el.node_type = MapNode.NodeType.ELITE
	BossRosterCatalog.append_elite_entries(a1_el, 1, {"id": "el_tackle_captain", "extra": "tackle_captain", "affix": ""})
	var a1_cap_ok := a1_el.spawn_entries.any(func(e: Dictionary) -> bool: return str(e.get("id", "")) == "frontyard_tackle_captain" and bool(e.get("elite_captain", false)) and not bool(e.get("boss", false)))
	var a2_el := MapNode.new(); a2_el.act_index = 2; a2_el.col = 5; a2_el.node_type = MapNode.NodeType.ELITE
	BossRosterCatalog.append_elite_entries(a2_el, 2, {"id": "el_ice_roller", "extra": "ice_roller", "affix": "tenacious"})
	var a2_cap_ok := a2_el.spawn_entries.any(func(e: Dictionary) -> bool: return str(e.get("id", "")) == "frost_ice_roller" and bool(e.get("elite_captain", false)) and not bool(e.get("boss", false)))
	_check(r, cls_ok and variants_ok and a1_cap_ok and a2_cap_ok, "4 demoted bosses are T3 elites in natural pool and ELITE_VARIANTS (non-boss)", detail)

static func _test_demoted_elites_runtime(r: Node) -> void:
	for zid: String in CombatPoolHelper.DEMOTED_ELITE_IDS:
		_start(1 if zid.begins_with("frontyard_") else 2, "normal")
		var gm := await r.call("_spawn_game") as GameManager
		if gm == null:
			_check(r, false, "game setup " + zid); return
		gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
		var spawned := DebugActions.spawn_zombie_at(gm, Vector2(900, gm.grid_manager.grid_to_world(2, 7).y), 2, zid, 1, "", false)
		var z: ZombieBase = spawned[0] if not spawned.is_empty() else null
		if z == null:
			_check(r, false, "spawn " + zid); await r.call("_free_game", gm); continue
		z.set_process(false)
		var non_boss_ok := (not z.is_boss) and EarlyBossCombat.is_sample(z) and (not EarlyBossCombat.has_boss_cap(z)) and z.get_node_or_null("BossCrest") == null
		var plant := DebugActions.place_plant_at(gm, Vector2i(5, z.row), "wallnut", 1, false)
		var skill_ok := true
		if is_instance_valid(plant):
			plant.current_health = 5000.0
			z.position.x = plant.position.x + 55.0
			z.trait_state["early_cd"] = 0.0
			if zid == "frontyard_bucket_breaker":
				EarlyBossCombat.tick(z, 0.01)
				skill_ok = str(z.trait_state.get("early_pose", "")) == "slam"
				EarlyBossCombat.tick(z, 1.1)
				skill_ok = skill_ok and plant.current_health < 5000.0 and absf(5000.0 - plant.current_health - 140.0) < 0.5
			elif zid == "frontyard_tackle_captain":
				EarlyBossCombat.tick(z, 0.01)
				skill_ok = str(z.trait_state.get("early_pose", "")) == "charge" and ZombieTackleCaptain.is_captain(z)
				EarlyBossCombat.on_stun(z)
				skill_ok = skill_ok and str(z.trait_state.get("early_pose", "")) == "recover" and EarlyBossCombat.adjust_incoming(z, 100.0) > 100.0
			elif zid == "frost_rime_guard":
				EarlyBossCombat.frost_pulse(z)
				skill_ok = EarlyBossCombat.interval_mult(plant) > 1.15 and EarlyBossCombat.interval_mult(plant) < 1.25
			else:
				EarlyBossCombat.lay_trail(z)
				var ice_cell := gm.grid_manager.get_cell(z.row, plant.grid_pos.x)
				# Non-resistant wallnut/hypno_shroom MUST be crushed flat by armored roller impact & contact.
				var hyp := DebugActions.place_plant_at(gm, Vector2i(4, z.row), "hypno_shroom", 1, false)
				z.position.x = plant.position.x + 20.0
				ZombieFrostRoller.on_roll_impact(z)
				var wall_crushed := (not is_instance_valid(plant)) or (not plant.is_active)
				var hyp_crushed := (not is_instance_valid(hyp)) or (not hyp.is_active)
				# Contact crush (while early_cd > 0) also flattens non-resistant plants without biting.
				var pea := DebugActions.place_plant_at(gm, Vector2i(2, z.row), "peashooter", 1, false)
				z.position.x = pea.position.x + 40.0
				var contact_handled := ZombieTraits.on_before_bite(z, pea)
				var pea_crushed := (not is_instance_valid(pea)) or (not pea.is_active)
				# Innate anti-crush plant (giant_wallnut, 2x1 footprint) survives and stalls roller.
				var gnut := DebugActions.place_plant_at(gm, Vector2i(0, z.row), "giant_wallnut", 1, false)
				z.position.x = gnut.position.x + 55.0
				var rec := ZombieFrostRoller.on_roll_impact(z)
				var gnut_ok := is_instance_valid(gnut) and gnut.is_active and gnut.current_health < gnut.max_effective_health and rec >= 1.3
				# Armored steel roller cannot be punctured by spikes; consumes both spikeweed and spikerock in one hit for 1x normal damage.
				var sw := DebugActions.place_plant_at(gm, Vector2i(3, z.row), "spikeweed", 1, false)
				z.position.x = sw.position.x + 20.0
				var arm_before_sw := z.current_armor_health
				ZombieFrostRoller.consume_overlapping_spikes(z)
				var sw_consumed := (not is_instance_valid(sw)) or (not sw.is_active)
				var sw_dmg := arm_before_sw - z.current_armor_health
				var sw_1x_ok := sw_dmg > 0.0 and sw_dmg <= 30.0 and z.current_armor_health > 0.0
				var sw_base := DebugActions.place_plant_at(gm, Vector2i(3, z.row), "spikeweed", 1, false)
				var sr := DebugActions.place_plant_at(gm, Vector2i(3, z.row), "spikerock", 1, false)
				var sr_consumed := false
				var sr_1x_ok := false
				if is_instance_valid(sr):
					z.position.x = sr.position.x + 20.0
					var arm_before_sr := z.current_armor_health
					ZombieFrostRoller.consume_overlapping_spikes(z)
					sr_consumed = (not is_instance_valid(sr)) or (not sr.is_active)
					var sr_dmg := arm_before_sr - z.current_armor_health
					sr_1x_ok = sr_dmg > 0.0 and sr_dmg <= 30.0 and z.current_armor_health > 0.0
				if is_instance_valid(sw_base) and sw_base.is_active: sw_base.die()
				# Broken roller no longer crushes on contact (falls back to normal bite) and no longer consumes spikes.
				var saved_arm := z.current_armor_health
				z.current_armor_health = 0.0
				var broken_null := ZombieFrostRoller.on_before_bite(z, gnut) == null
				var sw_after := DebugActions.place_plant_at(gm, Vector2i(3, z.row), "spikeweed", 1, false)
				var broken_keeps_sw := false
				if is_instance_valid(sw_after):
					z.position.x = sw_after.position.x + 15.0
					ZombieFrostRoller.consume_overlapping_spikes(z)
					broken_keeps_sw = is_instance_valid(sw_after) and sw_after.is_active
				z.current_armor_health = saved_arm
				skill_ok = is_equal_approx(ElementStatusHelper.armor_mult(z, "spike"), 1.0) and EarlyBossCombat.iced(ice_cell) and wall_crushed and hyp_crushed and contact_handled and pea_crushed and gnut_ok and broken_null and sw_consumed and sw_1x_ok and sr_consumed and sr_1x_ok and broken_keeps_sw
		# Non-boss demoted elite MUST be killable by uncapped ash/mower damage.
		EarlyBossCombat.capped_hit(z, 99999.0, "burn", EarlyBossCombat.ASH_CAP)
		var killable_ok := not z.is_active
		_check(r, non_boss_ok and skill_ok and killable_ok, "non-boss elite runtime " + zid,
			"nonboss=%s skill=%s kill=%s" % [str(non_boss_ok), str(skill_ok), str(killable_ok)])
		await r.call("_free_game", gm)

static func _test_boss_cap_preserved_when_boss_flagged(r: Node) -> void:
	_start(1, "normal")
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		_check(r, false, "boss cap setup"); return
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var spawned := DebugActions.spawn_zombie_at(gm, Vector2(900, gm.grid_manager.grid_to_world(2, 7).y), 2, "frontyard_bucket_breaker", 1, "", true)
	var zb: ZombieBase = spawned[0] if not spawned.is_empty() else null
	var ok := false
	if zb != null:
		zb.set_process(false)
		var max_total := ZombieAffix.get_effective_max_total_hp(zb)
		EarlyBossCombat.capped_hit(zb, 99999.0, "burn", EarlyBossCombat.ASH_CAP)
		var rem := zb.current_health + zb.current_armor_health
		ok = zb.is_boss and zb.is_active and absf(rem - max_total * (1.0 - EarlyBossCombat.ASH_CAP)) < 1.0
	_check(r, ok, "explicit is_boss=true still enforces ASH_CAP")
	await r.call("_free_game", gm)
