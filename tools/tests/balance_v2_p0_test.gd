extends RefCounted
class_name BalanceV2P0Test

## V2 P0 规则基线回归测试（统一战斗时钟、Boss/菌潮词缀分母、菌毯冷却、波次经验、抽样口径与底卡/卡槽过滤）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- S. V2 P0 规则基线专项回归 ----------")
	await _test_v2_p0_1_gold_and_exp_curve(r)
	await _test_v2_p0_2_boss_phase_and_execute_denom(r)
	await _test_v2_p0_3_battle_clock_invariance(r)
	await _test_v2_p0_4_fungal_cdr_and_map_preview(r)
	await _test_v2_p0_5_legend_base_and_slot_cap(r)
	BattleClock.reset()
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame


static func _test_v2_p0_1_gold_and_exp_curve(r: Node) -> void:
	var f18_base := BalanceCurveService.get_base_gold(18, "calm", 1.0, 4)
	var f18_total := int(round(float(f18_base + BalanceCurveService.get_performance_gold(f18_base, "B")) * float(TowerActConfig.get_act(3)["gold_mult"])))
	var act_sync_ok := TowerActConfig.LAYERS_PER_ACT == BalanceCurveService.LAYERS_PER_ACT
	var act_b_sums: Array[int] = []
	for act in range(1, 4):
		var act_cfg := TowerActConfig.get_act(act)
		var g_mult := float(act_cfg["gold_mult"])
		var e_mult := float(act_cfg["exp_mult"])
		if not is_equal_approx(g_mult, BalanceCurveService.get_act_gold_mult(act)) or not is_equal_approx(e_mult, BalanceCurveService.get_act_exp_mult(act)):
			act_sync_ok = false
		var total := 0
		for pair in [[1, "calm"], [2, "calm"], [4, "elite"], [7, "boss"]]:
			var col := int(pair[0])
			var bg := BalanceCurveService.get_base_gold((act - 1) * 7 + col, str(pair[1]), 1.0, col)
			total += int(round(float(bg + BalanceCurveService.get_performance_gold(bg, "B")) * g_mult))
		act_b_sums.append(total)

	var exp_ok := true
	for wm in ShopCatalog.WAVE_MODS:
		var mid := str((wm as Dictionary)["id"])
		var s := BrainExpService.settle_wave(10, wm as Dictionary, {"id": "clear"}, 4, 4, 0.0, 0, false, false)
		var expected := BalanceCurveService.get_base_exp(10, mid, false, false)
		if int(s["base_exp"]) != expected:
			exp_ok = false
	var s_el := BrainExpService.settle_wave(10, {"id": "elite", "exp_mult": 1.45}, {"id": "clear"}, 4, 4, 0.0, 0, false, true)
	var s_bs := BrainExpService.settle_wave(14, {"id": "boss", "exp_mult": 1.85}, {"id": "clear"}, 4, 4, 0.0, 0, true, false)
	exp_ok = exp_ok and int(s_el["base_exp"]) == BalanceCurveService.get_base_exp(10, "elite", false, true)
	exp_ok = exp_ok and int(s_bs["base_exp"]) == BalanceCurveService.get_base_exp(14, "boss", true, false)

	_ok(r, f18_total == 65 and act_b_sums == [235, 294, 354] and exp_ok and act_sync_ok,
		"V2-P0-1: F18第4列B级实得65G、三幕四战B合计235/294/354且波次/幕倍率与纯曲线服务完全一致",
		"f18=%d sums=%s exp=%s sync=%s" % [f18_total, str(act_b_sums), str(exp_ok), str(act_sync_ok)])
	await r.get_tree().process_frame


static func _test_v2_p0_2_boss_phase_and_execute_denom(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	var host := Node2D.new()
	r.add_child(host)

	var fb_zd := dr.call("get_zombie", "frost_bucket") as ZombieData
	var fb_ps := load("res://scenes/zombies/frost_bucket.tscn") as PackedScene
	var b_giant := fb_ps.instantiate() as ZombieBase
	b_giant.position = Vector2(900, 300)
	b_giant.is_boss = true; b_giant.custom_hp_mult = 5.2; b_giant.affix_id = "giant"; b_giant.custom_speed_mult = 0.0
	b_giant.setup(fb_zd)
	host.add_child(b_giant)
	var bctrl := BossFsmController.attach_to_boss(b_giant, null, BossSkillConfig.new())
	var tot_g := b_giant.current_health + b_giant.current_armor_health
	b_giant.current_armor_health = tot_g * 0.70 - b_giant.current_health
	await tree.process_frame; await tree.process_frame
	var g_p1 := bctrl.get_phase() == 1
	b_giant.current_armor_health = tot_g * 0.60 - b_giant.current_health
	await tree.process_frame; await tree.process_frame
	var g_p2 := bctrl.get_phase() == 2
	b_giant.current_armor_health = 0.0; b_giant.current_health = tot_g * 0.25
	await tree.process_frame; await tree.process_frame
	var g_p3 := bctrl.get_phase() == 3

	var b_jump := fb_ps.instantiate() as ZombieBase
	b_jump.position = Vector2(900, 300)
	b_jump.is_boss = true; b_jump.custom_hp_mult = 5.2; b_jump.affix_id = "giant"; b_jump.custom_speed_mult = 0.0
	b_jump.setup(fb_zd)
	var bctrl_pre := BossFsmController.attach_to_boss(b_jump, null, BossSkillConfig.new())
	host.add_child(b_jump)
	var tot_j := b_jump.current_health + b_jump.current_armor_health
	b_jump.current_armor_health = tot_j * 0.70 - b_jump.current_health
	await tree.process_frame; await tree.process_frame
	var pre_p1 := bctrl_pre.get_phase() == 1
	b_jump.current_armor_health = 0.0; b_jump.current_health = tot_j * 0.20
	await tree.process_frame; await tree.process_frame
	var jump_p3 := bctrl_pre.get_phase() == 3

	var bk_zd := dr.call("get_zombie", "bucket") as ZombieData
	var bk_ps := load("res://scenes/zombies/bucket.tscn") as PackedScene
	var b_arm := bk_ps.instantiate() as ZombieBase
	b_arm.position = Vector2(900, 300)
	b_arm.is_boss = true; b_arm.custom_hp_mult = 4.2; b_arm.affix_id = "armored_plus"; b_arm.custom_speed_mult = 0.0
	b_arm.setup(bk_zd)
	host.add_child(b_arm)
	var bctrl_a := BossFsmController.attach_to_boss(b_arm, null, BossSkillConfig.new())
	var tot_a := b_arm.current_health + b_arm.current_armor_health
	b_arm.current_armor_health = tot_a * 0.60 - b_arm.current_health
	await tree.process_frame; await tree.process_frame
	var arm_p2 := bctrl_a.get_phase() == 2

	rd.call("start_brotato_run", "night_shroomer", "day_frontyard", "normal", 50501)
	rd.call("add_item", "mycelium_network")
	var z_ex := bk_ps.instantiate() as ZombieBase
	z_ex.position = Vector2(900, 300)
	z_ex.affix_id = "giant"; z_ex.custom_speed_mult = 0.0
	z_ex.setup(bk_zd)
	host.add_child(z_ex)
	z_ex.current_armor_health = 0.0
	z_ex.current_health = ZombieAffix.get_effective_max_hp(z_ex) * 0.30
	BuildCombatOffense.try_spore_execute(z_ex, host)
	var exec_ok := not z_ex.is_active

	host.queue_free()
	await tree.process_frame
	_ok(r, g_p1 and g_p2 and g_p3 and pre_p1 and jump_p3 and arm_p2 and exec_ok,
		"V2-P0-2: Boss 巨化/重甲转阶段分母、预挂载顺序及菌潮巨化斩杀分母全修复",
		"g=%s/%s/%s pre=%s/%s arm=%s ex=%s" % [str(g_p1), str(g_p2), str(g_p3), str(pre_p1), str(jump_p3), str(arm_p2), str(exec_ok)])


static func _sim_icd_counts(tn: Node, zb: Node, step: float, host: Node) -> Array[int]:
	BattleClock.reset()
	tn.remove_meta("bastion_wave_icd_ms")
	tn.set_meta("absorbed_dmg", 0.0)
	zb.remove_meta("exec_icd_ms")
	var bastion_hits := 0
	var exec_hits := 0
	var n_steps := int(round(4.5 / step))
	var next_probe := 0.0
	for i in range(n_steps + 1):
		BattleClock.tick(0.0)
		var now_s := BattleClock.now_sec()
		if now_s + 1e-6 >= next_probe:
			var before_icd := int(tn.get_meta("bastion_wave_icd_ms", -99999))
			tn.set("current_health", float(tn.get("max_effective_health")) * 0.5)
			BuildCombatEngine.on_plant_bitten(tn, float(tn.get("max_effective_health")) * 0.25, null)
			if int(tn.get_meta("bastion_wave_icd_ms", -99999)) != before_icd:
				bastion_hits += 1
			var zb_hp0 := float(zb.get("current_health"))
			zb.set("current_health", 140.0)
			BuildCombatOffense.try_spore_execute(zb, host)
			if float(zb.get("current_health")) < 140.0 and zb_hp0 > 0.0:
				exec_hits += 1
			next_probe += 0.5
		if i < n_steps:
			BattleClock.tick(step)
	return [bastion_hits, exec_hits]


static func _test_v2_p0_3_battle_clock_invariance(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	var host := Node2D.new()
	r.add_child(host)

	rd.call("start_brotato_run", "iron_fort", "day_frontyard", "normal", 50502)
	rd.call("add_item", "aegis_resonator")
	rd.call("add_item", "mycelium_network")
	var tn := (load("res://scenes/plants/tall_nut.tscn") as PackedScene).instantiate() as WallNut
	tn.position = Vector2(400, 300)
	tn.setup(dr.call("get_plant", "tall_nut") as PlantData, 2, 0, 0)
	var zb := (load("res://scenes/zombies/bucket.tscn") as PackedScene).instantiate() as ZombieBase
	zb.position = Vector2(900, 300)
	zb.is_boss = true; zb.custom_hp_mult = 5.0; zb.custom_speed_mult = 0.0
	zb.setup(dr.call("get_zombie", "bucket") as ZombieData)
	host.add_child(tn); host.add_child(zb)
	await tree.process_frame
	zb.current_armor_health = 0.0; zb.current_health = 140.0

	var c_slow := _sim_icd_counts(tn, zb, 0.005, host)
	var c_norm := _sim_icd_counts(tn, zb, 0.010, host)
	var c_fast := _sim_icd_counts(tn, zb, 0.020, host)
	var icd_inv := (c_slow == c_norm) and (c_norm == c_fast) and int(c_norm[0]) == 4 and int(c_norm[1]) == 4

	rd.call("start_brain_run", "tactician", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 50503)
	BattleClock.reset()
	var pea := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	pea.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	host.add_child(pea)
	var m_init := is_equal_approx(BrainTraitService.get_plant_local_mult(pea, "attack_damage"), 1.0)
	BrainTraitRuntimeFx.handle_tactical_overclock(tree, pea)
	var m_oc := is_equal_approx(BrainTraitService.get_plant_local_mult(pea, "attack_damage"), 1.25)
	BattleClock.advance_ms(5500)
	var m_post := is_equal_approx(BrainTraitService.get_plant_local_mult(pea, "attack_damage"), 1.0)

	host.queue_free()
	await tree.process_frame
	_ok(r, icd_inv and m_init and m_oc and m_post,
		"V2-P0-3: BattleClock 在 0.3/1/2 倍速触发次数差为零且战术超频零帧不误触发",
		"slow=%s norm=%s fast=%s oc=%s/%s/%s" % [str(c_slow), str(c_norm), str(c_fast), str(m_init), str(m_oc), str(m_post)])


static func _test_v2_p0_4_fungal_cdr_and_map_preview(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 50504)
	MapEventService.apply_choice(rd, MapEventService.get_event("fungal_residue"), 1)
	var wn_cd := StatPipeline.get_plant_stat(dr.call("get_plant", "wallnut") as PlantData, "cooldown_time", 1)
	var dummy_low := PlantData.new()
	dummy_low.cooldown_time = 1.6
	var floor_norm := StatPipeline.get_plant_stat(dummy_low, "cooldown_time", 1)

	rd.call("add_item", "ash_hourglass"); rd.call("add_item", "blast_detonator"); rd.call("apply_boss_relic", "relic_ash_core")
	var cb_cd := StatPipeline.get_plant_stat(dr.call("get_plant", "cherry_bomb") as PlantData, "cooldown_time", 4)
	var cdr_ok := is_equal_approx(wn_cd, 27.6) and is_equal_approx(floor_norm, 1.5) and cb_cd >= 4.0

	var preview_ok := true
	for act in range(1, 4):
		var rest_n := MapNode.new()
		rest_n.node_type = MapNode.NodeType.REST; rest_n.col = 6
		MapEncounterBuilder.populate_node_blueprint(rest_n, null, RandomNumberGenerator.new(), "normal", act)
		var tre_n := MapNode.new()
		tre_n.node_type = MapNode.NodeType.TREASURE; tre_n.col = 3
		MapEncounterBuilder.populate_node_blueprint(tre_n, null, RandomNumberGenerator.new(), "normal", act)
		var exp_c := str(BalanceCurveService.get_rest_cells(act))
		var tr := BalanceCurveService.get_treasure_rewards(act)
		if not rest_n.reward_preview.contains("+%s脑细胞" % exp_c):
			preview_ok = false
		if not (tre_n.reward_preview.contains("+%dG" % int(tr["gold"])) and tre_n.reward_preview.contains("+%d脑细胞" % int(tr["cells"]))):
			preview_ok = false

	_ok(r, cdr_ok and preview_ok,
		"V2-P0-4: 菌毯 8%% 冷却缩减与上下限生效且三幕休整/宝箱地图预览文案同步",
		"wn=%.2f fl=%.2f cb=%.2f prev=%s" % [wn_cd, floor_norm, cb_cd, str(preview_ok)])
	await r.get_tree().process_frame


static func _test_v2_p0_5_legend_base_and_slot_cap(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var wm_pd := dr.call("get_plant", "winter_melon") as PlantData
	var gl_pd := dr.call("get_plant", "gloom_shroom") as PlantData
	var elig_ok := (
		not LootRarityHelper.is_plant_eligible_for_wave(wm_pd, 8, {"peashooter": 1})
		and not LootRarityHelper.is_plant_eligible_for_wave(gl_pd, 15, {"melon_pult": 1})
		and LootRarityHelper.is_plant_eligible_for_wave(wm_pd, 8, {"melon_pult": 1})
	)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 50505)
	rd.call("ensure_map_initialized")
	var cur_n: MapNode = rd.call("get_current_map_node")
	if cur_n != null:
		var nxt := MapNode.new()
		nxt.time_of_day = "night"; nxt.terrain_preset = "ice_lanes"
		nxt.env_hazard = {"id": "fog", "forecast_short": "浓雾"}
		cur_n.connected_nodes.append(nxt)

	var no_orphan := true
	for w in [8, 15]:
		rd.set("current_wave", w)
		for ri in range(30):
			for lo in PostBattleLootHelper.roll_battle_plant_rewards(rd, false, 3, RunRngService.derive_rng(50505, "lt_%d" % w, ri)):
				if str(lo.get("plant_id", "")) in ["gloom_shroom", "winter_melon"]:
					no_orphan = false
			for so in ShopService.roll_shop_offers(w, "day_frontyard", 5, 1.0, RunRngService.derive_rng(50505, "sh_%d" % w, ri)):
				if str(so.get("kind", "")) == "plant" and str(so.get("plant_id", "")) in ["gloom_shroom", "winter_melon"]:
					no_orphan = false
			var ev_pid := MapEventService.pick_allowed_plant_id(rd, ["gloom_shroom", "winter_melon", "peashooter"], RunRngService.derive_rng(50505, "ev_%d" % w, ri))
			if ev_pid in ["gloom_shroom", "winter_melon"]:
				no_orphan = false

	RunMetaHelper.set_card_slot_cap(rd, 5)
	rd.set("card_slots", 5)
	var no_slot_item := true
	for ri in range(25):
		for so in ShopService.roll_shop_offers(10, "day_frontyard", 5, 1.0, RunRngService.derive_rng(50506, "cap_sh", ri)):
			if str(so.get("kind", "")) == "item":
				var it := dr.call("get_item", str(so.get("item_id", ""))) as ItemData
				if it != null and it.slot_bonus > 0:
					no_slot_item = false
		for eo in PostBattleLootHelper.roll_elite_item_rewards(rd, 2, RunRngService.derive_rng(50506, "cap_el", ri)):
			var eit := dr.call("get_item", str(eo.get("item_id", ""))) as ItemData
			if eit != null and eit.slot_bonus > 0:
				no_slot_item = false

	_ok(r, elig_ok and no_orphan and no_slot_item,
		"V2-P0-5: F8/F15 无底卡传奇全入口过滤及 RunMetaHelper 卡槽上限生效",
		"elig=%s orphan=%s cap=%s" % [str(elig_ok), str(no_orphan), str(no_slot_item)])
	await r.get_tree().process_frame
