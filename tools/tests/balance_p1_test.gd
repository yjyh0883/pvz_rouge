extends RefCounted

## 平衡性调整 P1（核心曲线）自动化回归测试套件（通过 preload 从 test_runner.gd 调用）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- R. 平衡方案 P1（核心曲线）专项回归 ----------")
	await _test_p1_1_rarity_and_pity(r)
	await _test_p1_2_hp_curves_and_boss(r)
	await _test_p1_3_affix_and_boss_roster(r)
	await _test_p1_4_threat_caps_and_heavy_hits(r)
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_p1_1_rarity_and_pity(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var p_cnt := {"common": 0, "rare": 0, "epic": 0, "legend": 0}
	for pid in dr.call("get_all_plant_ids"):
		var pd := dr.call("get_plant", str(pid)) as PlantData
		var rr := StarterShopService.get_plant_rarity(pd)
		p_cnt[rr] = int(p_cnt.get(rr, 0)) + 1
	var i_cnt := {"common": 0, "rare": 0, "epic": 0}
	for it in dr.call("get_all_items"):
		var ir := (it as ItemData).rarity
		i_cnt[ir] = int(i_cnt.get(ir, 0)) + 1
	var counts_ok := (
		int(p_cnt["common"]) == 14 and int(p_cnt["rare"]) == 12 and int(p_cnt["epic"]) == 7 and int(p_cnt["legend"]) == 2
		and int(i_cnt["common"]) == 18 and int(i_cnt["rare"]) == 20 and int(i_cnt["epic"]) == 11
	)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 20201)
	var price_it := ItemData.new()
	price_it.price = 100
	price_it.rarity = "common"
	var pc := EconomyService.get_item_offer_price(price_it, 1)
	price_it.rarity = "rare"
	var pr := EconomyService.get_item_offer_price(price_it, 1)
	price_it.rarity = "epic"
	var pe := EconomyService.get_item_offer_price(price_it, 1)
	var item_mult_ok := pc == 100 and pr == 115 and pe == 135

	var draft_ok := true
	for t in BrainTraitCatalog.get_all_traits():
		var bid := str((t as Dictionary)["id"])
		var pool := StarterDraftService.build_draft_pool(bid, "normal", dr, RunRngService.derive_rng(20202, "dr_" + bid, 0))
		var e_n := 0
		for pid in pool:
			var prr := StarterShopService.get_plant_rarity(dr.call("get_plant", pid) as PlantData)
			if prr == "legend": draft_ok = false
			if prr == "epic": e_n += 1
		if e_n > 1: draft_ok = false

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 20203)
	rd.set("current_wave", 1)
	var early_clean := true
	for ri in range(30):
		var rr := RunRngService.derive_rng(20203, "e_sh", ri)
		for o in ShopService.roll_shop_offers(1, "day_frontyard", 5, 1.0, rr):
			var okind := str(o.get("kind", ""))
			var orar := str(o.get("rarity", ""))
			if okind == "plant" and ((orar in ["epic", "legend"]) or int(o.get("star", 1)) >= 2):
				early_clean = false
			elif okind == "item" and (orar in ["rare", "epic"]):
				early_clean = false
		for lo in PostBattleLootHelper.roll_battle_plant_rewards(rd, false, 3, RunRngService.derive_rng(20203, "e_lt", ri)):
			if (str(lo.get("rarity", "")) in ["epic", "legend"]) or int(lo.get("star", 1)) >= 2:
				early_clean = false

	LootRarityHelper.record_plant_loot_pity(rd, ["common", "common", "common"], 2)
	var pity_w2 := LootRarityHelper.get_plant_pity(rd)
	LootRarityHelper.record_plant_loot_pity(rd, ["common", "common", "common"], 5)
	var pity_w5 := LootRarityHelper.get_plant_pity(rd)
	for _pi in range(20):
		LootRarityHelper.record_plant_loot_pity(rd, ["common"], 5)
	var pity_cap := LootRarityHelper.get_plant_pity(rd)
	LootRarityHelper.record_plant_loot_pity(rd, ["common", "epic"], 5)
	var pity_rst := LootRarityHelper.get_plant_pity(rd)
	var pity_ok := is_zero_approx(pity_w2) and is_equal_approx(pity_w5, 0.03) and is_equal_approx(pity_cap, 0.30) and is_zero_approx(pity_rst)

	rd.set("current_wave", 15)
	var got_hi_p := false; var got_t2 := false
	for ri in range(30):
		for lo in PostBattleLootHelper.roll_battle_plant_rewards(rd, false, 3, RunRngService.derive_rng(20204, "l_lt", ri)):
			if str(lo.get("rarity", "")) in ["epic", "legend"]: got_hi_p = true
			if int(lo.get("star", 1)) >= 2: got_t2 = true
	_ok(r, counts_ok and item_mult_ok and draft_ok and early_clean and pity_ok and got_hi_p and got_t2,
		"P1-1: 植物(14/12/7/2)/饰品(16/16/9)稀有度、早后期权重、草案封顶与保底全生效",
		"cnt=%s/%s mult=%s dr=%s early=%s pity=%s hi=%s/%s" % [str(p_cnt), str(i_cnt), str(item_mult_ok), str(draft_ok), str(early_clean), str(pity_ok), str(got_hi_p), str(got_t2)])
	await r.get_tree().process_frame


static func _test_p1_2_hp_curves_and_boss(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var esc_ok := is_equal_approx(NodeWaveDirector.HP_ESCALATION, 0.05)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 20205)
	rd.call("ensure_map_initialized")
	rd.set("current_act", 3)
	var sp := ZombieSpawner.new()
	r.add_child(sp)
	await r.get_tree().process_frame

	var th_day := dr.call("get_theme", "day_frontyard") as ThemeData
	var th_frost := dr.call("get_theme", "frostbite_cave") as ThemeData
	var b_mod := {"id": "boss", "boss_hp_mult": 12.5}
	sp.start_node_wave(21, th_day, b_mod, [], -1.0, 1.0, 0)
	var m_day := sp.hp_mult
	sp.start_node_wave(21, th_frost, b_mod, [], -1.0, 1.0, 0)
	var m_frost := sp.hp_mult
	var theme_locked_ok := is_equal_approx(m_day, m_frost)

	sp.start_node_wave(21, th_day, b_mod, [{"id": "basic", "boss": false}, {"id": "newspaper", "boss": true}], 0.0, 1.30, 6)
	sp._spawn_from_entry({"id": "basic", "boss": false, "row": 0})
	sp._spawn_from_entry({"id": "newspaper", "boss": true, "row": 1})
	var norm_m := 0.0; var boss_m := 0.0
	for ch in r.get_children():
		if ch is ZombieBase:
			var zb := ch as ZombieBase
			if zb.is_boss: boss_m = zb.custom_hp_mult
			elif zb.zombie_data != null and zb.zombie_data.zombie_id == "basic": norm_m = zb.custom_hp_mult
			zb.queue_free()
	sp.is_spawning = false; sp.spawn_queue.clear()
	sp.queue_free()
	var a3_b_hp := m_day
	var boss_exempt_ok := is_equal_approx(norm_m, a3_b_hp * 1.30) and is_equal_approx(boss_m, a3_b_hp * 12.5)

	var p1 := TravelDifficultyService.get_round_profile(1, "normal")
	var prev_hp := -1.0
	var travel_mono := true
	for r_idx in [1, 6, 7, 18]:
		var pr := TravelDifficultyService.get_round_profile(r_idx, "normal")
		if float(pr["hp_mult"]) <= prev_hp:
			travel_mono = false
		prev_hp = float(pr["hp_mult"])
	for r_idx in [19, 36, 37]:
		var pr := TravelDifficultyService.get_round_profile(r_idx, "normal")
		if float(pr["hp_mult"]) < prev_hp or float(pr["hp_mult"]) > TravelDifficultyService.MAX_BASE_HP_MULT * TravelDifficultyService.MAX_NORMAL_COMP + 0.01:
			travel_mono = false
		prev_hp = float(pr["hp_mult"])
	var travel_ok := float(p1["hp_mult"]) >= a3_b_hp and is_equal_approx(float(p1["dmg_mult"]), 2.50) and travel_mono
	_ok(r, esc_ok and theme_locked_ok and boss_exempt_ok and travel_ok,
		"P1-2: HP_ESCALATION=0.05、Boss免疫小波递增、三幕无双算主题且衔接旅行R1",
		"esc=%s th=%s ex=%s/%.2f vs %.2f tr=%s/%.2f" % [str(esc_ok), str(theme_locked_ok), str(boss_exempt_ok), boss_m, a3_b_hp * 12.5, str(travel_ok), float(p1["hp_mult"])])
	await r.get_tree().process_frame


static func _test_p1_3_affix_and_boss_roster(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var fb_zd := dr.call("get_zombie", "football") as ZombieData
	var fb_ps := load("res://scenes/zombies/football.tscn") as PackedScene
	var z_g := fb_ps.instantiate() as ZombieBase
	z_g.affix_id = "giant"; z_g.position = Vector2(900, 300); z_g.setup(fb_zd); z_g.custom_speed_mult = 0.0
	var z_f := fb_ps.instantiate() as ZombieBase
	z_f.affix_id = "frost_immune"; z_f.position = Vector2(900, 300); z_f.setup(fb_zd); z_f.custom_speed_mult = 0.0
	r.add_child(z_g); r.add_child(z_f)
	await r.get_tree().process_frame
	var giant_ok := is_equal_approx(z_g.current_health, fb_zd.max_health * 1.35) and is_equal_approx(z_g.current_armor_health, fb_zd.armor_health * 1.35)
	var frost_ok := is_equal_approx(float(z_f.trait_state.get("affix_slow_resist", 0.0)), 0.40)
	z_g.queue_free(); z_f.queue_free()

	var b1 := BossRosterCatalog.get_boss_by_id("a1_catapult_siege")
	var b1b := BossRosterCatalog.get_boss_by_id("a1_football_captain")
	var b2 := BossRosterCatalog.get_boss_by_id("a2_spider_queen")
	var b2b := BossRosterCatalog.get_boss_by_id("a2_zomboni_emperor")
	var b3 := BossRosterCatalog.get_boss_by_id("a3_gargantuar_king")
	var b3b := BossRosterCatalog.get_boss_by_id("a3_dancing_duke")
	var no_bucket := BossRosterCatalog.get_boss_by_id("a1_bucket_warlord").is_empty() and BossRosterCatalog.get_boss_by_id("a2_frost_lord").is_empty() and BossRosterCatalog.get_boss_by_id("a3_night_marshal").is_empty()
	for act_i: int in [1, 2, 3]:
		for item in BossRosterCatalog.get_bosses_for_act(act_i):
			var bid := str((item as Dictionary).get("boss_id", ""))
			if bid == "bucket" or bid == "frost_bucket":
				no_bucket = false
	var roster_ok := (
		no_bucket
		and str(b1.get("boss_id", "")) == "catapult" and float(b1.get("boss_hp_mult", 0.0)) >= 2.0
		and is_equal_approx(float(b1b.get("boss_hp_mult", 0.0)), 3.1) and is_equal_approx(float(b1b.get("boss_speed_mult", 1.0)), 0.82)
		and str(b2.get("boss_id", "")) == "pansidong_queen" and float(b2.get("boss_hp_mult", 0.0)) >= 2.0
		and is_equal_approx(float(b2b.get("boss_hp_mult", 0.0)), 2.8)
		and str(b3.get("boss_id", "")) == "gargantuar" and float(b3.get("boss_hp_mult", 0.0)) >= 1.5
		and is_equal_approx(float(b3b.get("boss_hp_mult", 0.0)), 12.5)
	)
	var a1 := TowerActConfig.get_act(1); var a2 := TowerActConfig.get_act(2); var a3 := TowerActConfig.get_act(3)
	var acts_ok := (
		is_equal_approx(float(a1["hp_mult"]), 1.00) and is_equal_approx(float(a1["dmg_mult"]), 1.00)
		and is_equal_approx(float(a2["hp_mult"]), 1.48) and is_equal_approx(float(a2["dmg_mult"]), 1.65)
		and is_equal_approx(float(a3["hp_mult"]), 1.95) and is_equal_approx(float(a3["dmg_mult"]), 2.50)
	)
	_ok(r, giant_ok and frost_ok and roster_ok and acts_ok,
		"P1-3: giant对称强化血甲(+35%)、抗寒40%、三幕Boss与act伤害曲线全对齐",
		"gi=%s fr=%s ros=%s act=%s" % [str(giant_ok), str(frost_ok), str(roster_ok), str(acts_ok)])
	await r.get_tree().process_frame


static func _test_p1_4_threat_caps_and_heavy_hits(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tc_ok := (
		(dr.call("get_zombie", "gargantuar") as ZombieData).threat_cost == 100
		and (dr.call("get_zombie", "zomboni") as ZombieData).threat_cost == 70
		and (dr.call("get_zombie", "jackinthebox") as ZombieData).threat_cost == 30
		and (dr.call("get_zombie", "catapult") as ZombieData).threat_cost == 50
		and (dr.call("get_zombie", "football") as ZombieData).threat_cost == 70
		and (dr.call("get_zombie", "dancing") as ZombieData).threat_cost == 50
	)

	var th := dr.call("get_theme", "day_frontyard") as ThemeData
	var caps_ok := true
	for cfg in [[2, MapNode.NodeType.BATTLE, 1], [2, MapNode.NodeType.ELITE, 2], [3, MapNode.NodeType.BATTLE, 3], [3, MapNode.NodeType.ELITE, 4]]:
		var act_i := int(cfg[0]); var ntype := int(cfg[1]); var garg_max := int(cfg[2])
		var h_max := 4 if ntype == MapNode.NodeType.ELITE else 3
		for si in range(20):
			var nd := MapNode.new()
			nd.node_type = ntype; nd.col = 5
			MapEncounterBuilder.populate_node_blueprint(nd, th, RunRngService.derive_rng(20206 + act_i * 100 + ntype, "cap", si), "normal", act_i)
			var cnt := {"gargantuar": 0, "zomboni": 0, "jackinthebox": 0, "catapult": 0}
			for ev in nd.spawn_entries:
				var zid := str((ev as Dictionary).get("id", ""))
				if cnt.has(zid): cnt[zid] = int(cnt[zid]) + 1
			if int(cnt["gargantuar"]) > garg_max or int(cnt["zomboni"]) > h_max or int(cnt["jackinthebox"]) > h_max or int(cnt["catapult"]) > h_max:
				caps_ok = false
	var travel_garg_ok := EncounterSquadCatalog.get_zombie_level_cap("gargantuar", 3, false, false) == 3

	rd.call("start_brain_run", "ocd", ["peashooter", "tall_nut"], "day_frontyard", "normal", 20207)
	var host := Node2D.new(); r.add_child(host)
	var tn := (load("res://scenes/plants/tall_nut.tscn") as PackedScene).instantiate() as WallNut
	tn.position = Vector2(500, 300); tn.setup(dr.call("get_plant", "tall_nut") as PlantData, 3, 0, 0)
	var pea := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	pea.position = Vector2(500, 300); pea.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	var garg := (load("res://scenes/zombies/gargantuar.tscn") as PackedScene).instantiate() as ZombieBase
	garg.position = Vector2(900, 300); garg.setup(dr.call("get_zombie", "gargantuar") as ZombieData); garg.custom_speed_mult = 0.0
	var zmb := (load("res://scenes/zombies/zomboni.tscn") as PackedScene).instantiate() as ZombieBase
	zmb.position = Vector2(900, 300); zmb.setup(dr.call("get_zombie", "zomboni") as ZombieData); zmb.custom_speed_mult = 0.0
	host.add_child(tn); host.add_child(pea); host.add_child(garg); host.add_child(zmb)
	await r.get_tree().process_frame

	var tn_hp0 := tn.current_health
	var exp_smash := maxf(900.0, tn.max_effective_health * 0.65)
	garg.trait_state["smash_target"] = tn.get_instance_id()
	ZombieSiegeTraits._execute_smash(garg)
	var smash_heavy_ok := tn.is_active and is_equal_approx(tn_hp0 - tn.current_health, exp_smash)
	garg.trait_state["smash_target"] = pea.get_instance_id()
	ZombieSiegeTraits._execute_smash(garg)
	var smash_pea_dead := not pea.is_active

	var tn_t0 := tn.current_health
	var exp_ram := maxf(350.0, tn.max_effective_health * 0.50)
	var tn2 := (load("res://scenes/plants/tall_nut.tscn") as PackedScene).instantiate() as WallNut
	tn2.position = Vector2(860, 300); tn2.setup(dr.call("get_plant", "tall_nut") as PlantData, 3, 0, 0)
	host.add_child(tn2)
	await r.get_tree().process_frame
	var tn2_hp0 := tn2.current_health
	ZombieSpecialTraits.on_before_bite(zmb, tn2)
	var zmb_heavy_ok := tn2.is_active and is_equal_approx(tn2_hp0 - tn2.current_health, exp_ram) and float(zmb.trait_state.get("crush_cd", 0.0)) > 0.5
	var zmb_cd_pause := ZombieSpecialTraits._process_zomboni(zmb, 0.10)
	host.queue_free()
	_ok(r, tc_ok and caps_ok and travel_garg_ok and smash_heavy_ok and smash_pea_dead and zmb_heavy_ok and zmb_cd_pause and tn_t0 > 0.0,
		"P1-4: 僵尸threat_cost、单关人数上限及巨人/冰车重击非秒杀与冷却生效",
		"tc=%s cap=%s trg=%s sm=%s/%s zm=%s/%s" % [str(tc_ok), str(caps_ok), str(travel_garg_ok), str(smash_heavy_ok), str(smash_pea_dead), str(zmb_heavy_ok), str(zmb_cd_pause)])
	await r.get_tree().process_frame
