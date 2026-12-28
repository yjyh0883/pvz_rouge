extends RefCounted
class_name BrainBuffRound1Suite

## 十套大脑首轮「只增强、不削弱」平衡调整专项回归（BB-1 ~ BB-6）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func _spawn_gm(r: Node) -> GameManager:
	var gm := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.get_tree().root.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	gm.lives = 99
	gm.current_sun = 2000
	gm.game_state = GameManager.GameState.PLAYING
	if gm.zombie_spawner:
		gm.zombie_spawner.is_spawning = false
		gm.zombie_spawner.wave_active = false
	return gm


static func _free_gm(r: Node, gm: GameManager) -> void:
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func _place(gm: GameManager, dr: Node, pid: String, col: int, row: int, star: int = 1) -> PlantBase:
	var ps := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	if ps == null:
		return null
	var p := ps.instantiate() as PlantBase
	p.setup(dr.call("get_plant", pid) as PlantData, star, gm.grid_manager.get_terrain_at(row, col), 0)
	gm.add_child(p)
	gm.grid_manager.place_plant(p, row, col)
	return p


static func run(r: Node) -> void:
	print("\n---------- BB. 十套大脑首轮增强回归 ----------")
	await _test_bb1_ocd(r)
	await _test_bb2_chaos_seed(r)
	await _test_bb3_miser_and_opening_sun(r)
	await _test_bb4_hyperactive(r)
	await _test_bb5_warlord(r)
	await _test_bb6_p1_fixes(r)
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_bb1_ocd(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9401)
	var pea_g := BrainTraitOcdHelper.compute_grace_sec(7.5)
	var nut_g := BrainTraitOcdHelper.compute_grace_sec(30.0)
	var travel_bak := TravelRunService.get_state(rd)
	TravelRunService.set_state(rd, {"active": true, "ocd_relocate_grace": true})
	var trv_g := BrainTraitOcdHelper.compute_grace_sec(7.5)
	TravelRunService.set_state(rd, travel_bak)
	var gm := await _spawn_gm(r)
	var rt := gm.brain_runtime as BrainTraitRuntime
	rt.ocd_stacks = 5
	var n_top := _place(gm, dr, "wallnut", 2, 0)
	var _n_bot := _place(gm, dr, "wallnut", 2, 4)
	n_top.die()
	await r.get_tree().process_frame
	var nut_ok := rt.ocd_stacks == 3 and not rt.ocd_wave_broken and rt.ocd_tilt_timer <= 0.0 and rt.ocd_grace.has(Vector2i(2, 4))
	var sf := _place(gm, dr, "sunflower", 1, 2)
	sf.die()
	await r.get_tree().process_frame
	var non_nut_ok := rt.ocd_stacks == 0 and rt.ocd_wave_broken
	rd.set("brain_state", {"ocd_perm": 5})
	rt.on_life_lost()
	var life_pen_ok := int((rd.get("brain_state") as Dictionary).get("ocd_perm", 0)) == 4
	rt.on_mower_triggered()
	var mow_pen_ok := int((rd.get("brain_state") as Dictionary).get("ocd_perm", 0)) == 3
	await _free_gm(r, gm)
	_ok(r, pea_g >= 11.5 and nut_g >= 34.0 and trv_g >= 18.0 and nut_ok and non_nut_ok and life_pen_ok and mow_pen_ok,
		"BB-1: 强迫症动态宽限(豌豆>=11.5s/坚果>=34s/旅行>=18s)、坚果阵亡仅-2层不断无伤、掉血推车仅-1永久层",
		"g=%.1f/%.1f/%.1f nut=%s nn=%s lp=%s mp=%s" % [pea_g, nut_g, trv_g, str(nut_ok), str(non_nut_ok), str(life_pen_ok), str(mow_pen_ok)])


static func _test_bb2_chaos_seed(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var bucket_ids: Array[String] = ["split_pea", "cabbage_pult", "cactus", "gatling_pea", "scaredy_shroom", "spikerock", "twin_sunflower", "doom_shroom", "gold_magnet", "hypno_shroom", "tangle_kelp"]
	var buckets_ok := true
	for bid: String in bucket_ids:
		if RandomPlantMorphService.classify_bucket(bid) == "":
			buckets_ok = false
	rd.call("start_brain_run", "chaos_seed", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9402)
	var gm := await _spawn_gm(r)
	var cell := gm.grid_manager.get_cell(2, 2)
	var rng := RandomNumberGenerator.new(); rng.seed = 9402
	var no_instant_ok := true
	var instant_ids := ["cherry_bomb", "jalapeno", "ice_shroom", "doom_shroom"]
	for _i in range(200):
		var mp := RandomPlantMorphService.resolve_morph(gm, "peashooter", cell, {"star": 1}, rng)
		if str(mp.get("plant_id", "")) in instant_ids:
			no_instant_ok = false
	var prod_hits_base := 0
	for _i in range(200):
		var ms := RandomPlantMorphService.resolve_morph(gm, "sunflower", cell, {"star": 1}, rng)
		if str(ms.get("plant_id", "")) in ["sunflower", "sun_shroom", "twin_sunflower"]:
			prod_hits_base += 1
	BrainLevelTraitService.apply_trait(rd, BrainLevelTraitService.get_trait("chaos_seed", "chaos_t1"))
	var prod_hits_tgt := 0
	for _i in range(200):
		var mt := RandomPlantMorphService.resolve_morph(gm, "sunflower", cell, {"star": 1}, rng)
		if str(mt.get("plant_id", "")) in ["sunflower", "sun_shroom", "twin_sunflower"]:
			prod_hits_tgt += 1
	# 沃土向日葵不走保留原株降价，仍出 >=75☀ 产物
	ToolUpgradeService.set_level(rd, "shovel", 3)
	var lucky_ok := true
	for _i in range(40):
		ChaosShovelHelper.mark_lucky_cell(Vector2i(2, 2), gm.grid_manager)
		var ml := RandomPlantMorphService.resolve_morph(gm, "sunflower", cell, {"star": 1}, rng)
		var lpd := dr.call("get_plant", str(ml.get("plant_id", ""))) as PlantData
		var lcost := lpd.sun_cost if lpd != null else 0
		if lpd != null and lpd.upgrade_from != "":
			var bpd := dr.call("get_plant", lpd.upgrade_from) as PlantData
			if bpd != null: lcost += bpd.sun_cost
		if lcost < 75:
			lucky_ok = false
	BrainLevelTraitService.apply_trait(rd, BrainLevelTraitService.get_trait("chaos_seed", "chaos_t3"))
	var bloom_ok := is_equal_approx(RandomPlantMorphService.get_morph_buff_pct(rd), 0.25)
	await _free_gm(r, gm)
	_ok(r, buckets_ok and no_instant_ok and prod_hits_base >= 65 and prod_hits_tgt >= 65 and lucky_ok and bloom_ok,
		"BB-2: 赌狗11株分桶、防空爆、45%产阳保底(含定向育种)、沃土不降价与Lv5强化保留",
		"bkt=%s noB=%s pBase=%d pTgt=%d lky=%s blm=%s" % [str(buckets_ok), str(no_instant_ok), prod_hits_base, prod_hits_tgt, str(lucky_ok), str(bloom_ok)])


static func _test_bb3_miser_and_opening_sun(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var prev_n := int(StarterShopService.evaluate_starter_readiness("miser", ["sunflower", "peashooter"], "normal", dr)["start_sun"])
	var prev_h := int(StarterShopService.evaluate_starter_readiness("miser", ["sunflower", "peashooter"], "hard", dr)["start_sun"])
	var prev_ocd_h := int(StarterShopService.evaluate_starter_readiness("ocd", ["sunflower", "peashooter"], "hard", dr)["start_sun"])
	rd.call("start_brain_run", "miser", ["sunflower", "peashooter"], "day_frontyard", "hard", 9403)
	var gm := await _spawn_gm(r)
	var start_ok := prev_n == 50 and prev_h == 50 and prev_ocd_h == 50 and int(rd.get("starting_sun_bonus")) == 0
	var sg1 := BrainTraitService.get_sun_gold_params(rd)
	var price1 := BrainTraitService.get_shop_price_mult(rd)
	var rt := gm.brain_runtime as BrainTraitRuntime
	rt.on_plant_placed(null, Vector2i(0, 2), 50, 7.5)
	var ache1_ok := is_equal_approx(rt.miser_ache_timer, 0.8) and is_equal_approx(BrainTraitService.get_global_speed_mult(rd), 0.88)
	gm.current_sun = 600
	var dmg600 := is_equal_approx(BrainTraitService.get_global_damage_mult(rd), 1.36)
	var set1 := EconomyService.settle_wave_gold(1, {"id": "calm"}, {"id": "clear"}, 4, 4, 0, 500, 200, "normal", 0)
	var int1_ok := int(set1.get("interest_gold", -1)) == 0 and int(set1.get("miser_interest_gold", -1)) == 6 and int(set1.get("sun_gold", -1)) == 25
	var set_cap := EconomyService.settle_wave_gold(2, {"id": "calm"}, {"id": "clear"}, 4, 4, 0, 500, 500, "normal", 0)
	var cap1_ok := int(set_cap.get("miser_interest_gold", -1)) == 8
	var mult_d := {"total_gold": 100, "interest_gold": 5, "miser_interest_gold": 8}
	EconomyService.apply_settlement_gold_mult(mult_d, 1.5)
	var excl_ok := int(mult_d["total_gold"]) == 144
	# HUD 加算封顶判定：600☀(36%) + 阳能(50%) = 86% < 90%，不应误标 1.9×
	var hud_no_false := not str(BrainTraitRuntimeFx.build_hud_summary(rt).get("status", "")).contains("1.9×")
	BrainLevelTraitService.apply_trait(rd, BrainLevelTraitService.get_trait("miser", "miser_t1"))
	BrainLevelTraitService.apply_trait(rd, BrainLevelTraitService.get_trait("miser", "miser_t2"))
	BrainLevelTraitService.apply_trait(rd, BrainLevelTraitService.get_trait("miser", "miser_t3"))
	var sg5 := BrainTraitService.get_sun_gold_params(rd)
	rt.on_plant_placed(null, Vector2i(0, 2), 50, 7.5)
	gm.current_sun = 900
	var lv5_ok := is_equal_approx(BrainTraitService.get_shop_price_mult(rd), 1.0) and is_equal_approx(rt.miser_ache_timer, 0.4) and is_equal_approx(BrainTraitService.get_global_damage_mult(rd), 1.54) and int(sg5["cap"]) == 35 and BrainTraitService.get_miser_interest_gold(400, rd) == 18
	var g_before := int(rd.get("gold"))
	rt.on_wave_finished()
	var no_dup_gold := int(rd.get("gold")) == g_before
	await _free_gm(r, gm)
	_ok(r, start_ok and int(sg1["rate"]) == 5 and int(sg1["cap"]) == 25 and is_equal_approx(price1, 1.05) and ache1_ok and dmg600 and int1_ok and cap1_ok and excl_ok and hud_no_false and lv5_ok and no_dup_gold,
		"BB-3: 统一开局保底50☀、铁公鸡加价5%/萎靡0.8s-12%/75☀档位/HUD加算判定/独立守财息3%(8G)->5%(18G)不重复入账",
		"st=%s ache=%s d600=%s i1=%s c1=%s ex=%s hud=%s lv5=%s nodup=%s" % [str(start_ok), str(ache1_ok), str(dmg600), str(int1_ok), str(cap1_ok), str(excl_ok), str(hud_no_false), str(lv5_ok), str(no_dup_gold)])


static func _test_bb4_hyperactive(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "hyperactive", ["puff_shroom", "sun_shroom", "imitater"], "day_frontyard", "normal", 9404)
	var eff_ok := is_equal_approx(float((rd.get("stats") as Dictionary).get("sun_efficiency", 0.0)), -0.10)
	var gm := await _spawn_gm(r)
	var rt := gm.brain_runtime as BrainTraitRuntime
	rt.hyper_stacks = 4; rt.hyper_decay_timer = 6.0; rt.hyper_idle_timer = 0.0
	rt._process(6.5)
	var dec1_ok := rt.hyper_stacks == 3 and rt.hyper_idle_timer < 8.0
	rt._process(2.0)
	var dec2_ok := rt.hyper_stacks == 2 and rt.hyper_idle_timer >= 8.0
	var pen_dmg := is_equal_approx(BrainTraitService.get_global_damage_mult(rd), 1.0 + 0.06 - 0.12)
	var pen_spd := is_equal_approx(BrainTraitService.get_global_speed_mult(rd), 1.0 + 0.08 - 0.08)
	var z := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z.setup(r.get_node("/root/DataRegistry").call("get_zombie", "basic")); z.position = Vector2(900, 300); gm.add_child(z)
	rd.set("current_act", 2)
	BrainTraitRuntimeFx.fire_hyper_spore(gm, Vector2(300, 300))
	var spore_dmg := 0.0
	for ch in gm.get_children():
		if ch is ProjectileBase: spore_dmg = (ch as ProjectileBase).damage
	var act2_ok := spore_dmg > 50.0
	z.queue_free()
	await _free_gm(r, gm)
	_ok(r, eff_ok and dec1_ok and dec2_ok and pen_dmg and pen_spd and act2_ok,
		"BB-4: 多动症产阳-10%、6s后每2s渐进掉1层、8s走神-12%/-8%且孢子随幕成长",
		"eff=%s d1=%s d2=%s pd=%s ps=%s sp=%.1f" % [str(eff_ok), str(dec1_ok), str(dec2_ok), str(pen_dmg), str(pen_spd), spore_dmg])


static func _test_bb5_warlord(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var rec: Array = BrainTraitCatalog.get_trait("warlord").get("recommended", []) as Array
	var nm_ok := ("scaredy_shroom" in rec) and bool(StarterShopService.evaluate_starter_readiness("warlord", StarterShopService.sanitize_picks("warlord", "nightmare", rec, dr), "nightmare", dr)["can_start"])
	rd.call("start_brain_run", "warlord", rec, "day_frontyard", "normal", 9405)
	var z := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z.setup(dr.call("get_zombie", "basic")); z.set_meta("_wl_siphoned", 4); z.set("_last_damage_type", "normal")
	var amt1 := WarlordEconomyHelper.calc_kill_drop_sun(z, rd)
	var amt2 := WarlordEconomyHelper.calc_kill_drop_sun(z, rd)
	var z_mow := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_mow.setup(dr.call("get_zombie", "basic")); z_mow.set("_last_damage_type", "mower")
	var amt_mow := WarlordEconomyHelper.calc_kill_drop_sun(z_mow, rd)
	z.free(); z_mow.free()
	_ok(r, nm_ok and amt1 == 14 and amt2 == 10 and amt_mow == 10,
		"BB-5: 战斗狂推荐含胆小菇且噩梦预算合法，速杀返剩额40%仅1次且排除推车/环境",
		"nm=%s a1=%d a2=%d mow=%d" % [str(nm_ok), amt1, amt2, amt_mow])


static func _test_bb6_p1_fixes(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "masochist", ["wallnut", "spikeweed", "sun_shroom"], "day_frontyard", "normal", 9406)
	var mas_ok := is_equal_approx(float((rd.get("stats") as Dictionary).get("attack_speed_pct", 0.0)), -0.08) and ("1.8%" in str(BrainLevelTraitService.get_trait("masochist", "maso_t1").get("desc", "")))
	rd.call("start_brain_run", "monochrome", ["peashooter", "split_pea", "cabbage_pult", "cactus"], "day_frontyard", "normal", 9407)
	var gm := await _spawn_gm(r)
	var p1 := _place(gm, dr, "peashooter", 1, 1)
	var sp := _place(gm, dr, "split_pea", 2, 1)
	var cb := _place(gm, dr, "cabbage_pult", 1, 3)
	var cc := _place(gm, dr, "cactus", 2, 3)
	var mono_ok := PlantFamilyService.get_family_id(sp.plant_data) == "pea" and PlantFamilyService.get_family_id(cb.plant_data) == "pult" and PlantFamilyService.get_family_id(cc.plant_data) == "fort" and not PlantFamilyService.is_penalty_countable(sp.plant_data) and not PlantFamilyService.is_penalty_countable(cb.plant_data) and not PlantFamilyService.is_penalty_countable(cc.plant_data) and is_equal_approx(BrainTraitService.get_global_damage_mult(rd), 1.0) and BrainTraitService.get_plant_local_mult(p1, "attack_damage") > 1.05
	await _free_gm(r, gm)
	rd.call("start_brain_run", "bipolar", ["peashooter", "gloom_shroom", "spikeweed"], "day_frontyard", "normal", 9408)
	var gm_b := await _spawn_gm(r)
	var zb := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	zb.setup(dr.call("get_zombie", "basic")); zb.row = 2; zb.position = Vector2(700, 300); gm_b.add_child(zb)
	BrainTraitModifiers.apply_bipolar_blue_slow(zb)
	var bip_slow := zb.is_slowed and is_equal_approx(zb.slow_amount, 0.25)
	zb.apply_slow(0.50, 0.5)
	BrainTraitModifiers.apply_bipolar_blue_slow(zb)
	var bip_keep := is_equal_approx(zb.slow_amount, 0.50) and zb.slow_timer >= 1.9
	var bip_txt := (not ("真伤" in str(BrainTraitCatalog.get_trait("bipolar").get("pros", ""))))
	zb.queue_free(); await _free_gm(r, gm_b)
	rd.call("start_brain_run", "minimalist", ["sun_shroom", "peashooter"], "day_frontyard", "normal", 9409)
	var gm_m := await _spawn_gm(r)
	var s0 := _place(gm_m, dr, "sun_shroom", 0, 2) as Sunflower
	var s2 := _place(gm_m, dr, "sun_shroom", 1, 2) as Sunflower
	s0.is_grown = true; s2.is_grown = true; s2.set_meta("minimalist_stacks", 2)
	s0._produce_sun(); s2._produce_sun()
	var suns_0: Array[int] = []; var suns_2: Array[int] = []
	for ch in gm_m.get_children():
		if ch is Sun:
			if absf((ch as Node2D).position.x - s0.position.x) < 40.0: suns_0.append(int((ch as Sun).sun_amount))
			elif absf((ch as Node2D).position.x - s2.position.x) < 40.0: suns_2.append(int((ch as Sun).sun_amount))
	var mini_ok := not suns_0.is_empty() and not suns_2.is_empty() and suns_2[0] > int(float(suns_0[0]) * 1.50)
	await _free_gm(r, gm_m)
	var tac_ui := BrainTraitUiCatalog.get_ui_meta("tactician")
	var tac_ok := str(tac_ui.get("pills", "")).contains("-12%生命") and str(tac_ui.get("mechanics", "")).contains("完美指挥")
	_ok(r, mas_ok and mono_ok and bip_slow and bip_keep and bip_txt and mini_ok and tac_ok,
		"BB-6: M-8%速与文案、同族3新株免罚共鸣、冰态不覆盖强减速、极简成熟阳光菇✦2产阳与战术大师UI同步",
		"mas=%s mono=%s bip=%s/%s/%s mini=%s tac=%s" % [str(mas_ok), str(mono_ok), str(bip_slow), str(bip_keep), str(bip_txt), str(mini_ok), str(tac_ok)])
