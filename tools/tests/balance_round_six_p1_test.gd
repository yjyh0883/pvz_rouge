extends RefCounted
class_name BalanceRoundSixP1Test

## 第六轮平衡调整 P1 回归测试：坚果基础反伤+ICD、F12核心饰品保底、F1平稳开局


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


static func run(r: Node) -> void:
	print("\n---------- Z2. 第六轮 P1 堡垒反伤/核心保底/F1平稳开局 ----------")
	await _test_wallnut_base_thorns_and_icd(r)
	_test_elite_and_f12_core_guarantee(r)
	_test_f1_calm_opening(r)
	await _test_pvz12_p0_fixes(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_wallnut_base_thorns_and_icd(r: Node) -> void:
	RunData.start_brain_run("ocd", ["wallnut", "peashooter", "sunflower"], "day_frontyard", "normal", 66101)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "R6-P1-1: 战斗场景初始化失败")
		return
	gm.zombie_spawner.set_process(false)
	gm.wave_director.set_process(false)
	BattleClock.reset()
	var nut_ps := load("res://scenes/plants/wallnut.tscn") as PackedScene
	var nut := nut_ps.instantiate() as WallNut
	nut.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0)
	gm.grid_manager.place_plant(nut, 2, 4)
	gm.add_child(nut)
	nut.set_process(false)
	var z_ps := load("res://scenes/zombies/newspaper.tscn") as PackedScene
	var z := z_ps.instantiate() as ZombieBase
	z.setup(DataRegistry.get_zombie("newspaper"))
	gm.add_child(z)
	z.set_process(false)
	z.current_armor_health = 0.0
	z.armor_broken = true
	z.current_health = 500.0
	var hp0 := z.current_health
	nut.take_damage(50.0, z)
	var d1 := hp0 - z.current_health
	nut.take_damage(50.0, z)
	var d2 := (hp0 - d1) - z.current_health
	BattleClock.tick(0.50)
	nut.take_damage(50.0, z)
	var d3 := (hp0 - d1 - d2) - z.current_health

	var nut2 := nut_ps.instantiate() as WallNut
	nut2.setup(DataRegistry.get_plant("wallnut"), 2, 0, 0)
	gm.grid_manager.place_plant(nut2, 3, 4)
	gm.add_child(nut2)
	nut2.set_process(false)
	var hp_t2 := z.current_health
	nut2.take_damage(50.0, z)
	var d_t2 := hp_t2 - z.current_health

	# Defender(2) thorns ICD & floor/cap
	RunData.add_plant_card("tall_nut", 1, false)
	var z_hp_def := z.current_health
	BattleClock.tick(0.50)
	BuildCombatEngine.on_plant_bitten(nut, 40.0, z)
	var def1 := z_hp_def - z.current_health
	BattleClock.tick(0.10)
	BuildCombatEngine.on_plant_bitten(nut, 40.0, z)
	var def2 := (z_hp_def - def1) - z.current_health
	await r.call("_free_game", gm)
	var ok_t := d1 >= 9.9 and d1 <= 15.0 and is_equal_approx(d2, 0.0) and d3 >= 9.9 and d_t2 >= 13.9 and def1 >= 12.0 and def1 <= 120.0 and is_equal_approx(def2, 0.0)
	_ok(r, ok_t,
		"R6-P1-1: 坚果1/2阶基础反伤(10/14)与狂暴读报ICD频控、防御羁绊最低12/上限120",
		"d1=%.1f d2=%.1f d3=%.1f t2=%.1f def1=%.1f def2=%.1f" % [d1, d2, d3, d_t2, def1, def2])


static func _test_elite_and_f12_core_guarantee(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "wallnut", "tall_nut"], "day_frontyard", "normal", 66102)
	RunData.ensure_map_initialized()
	RunData.current_wave = 8
	var core_items: Array = BuildArchetypeService.detect_archetype(RunData).get("core_items", [])
	var elite_loot: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(RunData, 2, RunRngService.derive_rng(66102, "p1_el", 8), ["rare"], true)
	var has_core_elite := elite_loot.any(func(o: Dictionary) -> bool: return str(o.get("item_id", "")) in core_items)

	RunModifierHelper.set_mod(RunData, "f12_core_item_guaranteed", true)
	var offers: Array[Dictionary] = ShopService.roll_shop_offers(12, "day_frontyard", 4, 1.0, RunRngService.derive_rng(66102, "p1_sh", 12))
	var slot0: Dictionary = offers[0] if not offers.is_empty() else {}
	var has_shop_core := str(slot0.get("kind", "")) == "item" and str(slot0.get("item_id", "")) in core_items and str(slot0.get("counter_tag", "")) == "流派保底" and not bool(RunModifierHelper.get_mods(RunData).get("f12_core_item_guaranteed", false))
	_ok(r, has_core_elite and has_shop_core,
		"R6-P1-2: 精英奖励与F12流派保底商店必出未拥有核心饰品且自动清标记",
		"elite=%s shop0=%s cores=%s" % [str(has_core_elite), str(slot0), str(core_items)])


static func _test_f1_calm_opening(r: Node) -> void:
	var th: ThemeData = DataRegistry.get_theme("day_frontyard")
	var rng := RunRngService.derive_rng(66103, "p1_f1", 1)
	var n1 := MapNode.new()
	n1.node_type = MapNode.NodeType.BATTLE
	n1.col = 1
	MapEncounterBuilder.populate_node_blueprint(n1, th, rng, "normal", 1)
	var cones := 0
	for e in n1.spawn_entries:
		if str((e as Dictionary).get("id", "")) == "cone":
			cones += 1
	var budget := int(n1.wave_mod.get("rank_budget", 999))
	var mod_id := str(n1.wave_mod.get("id", ""))
	_ok(r, mod_id == "calm" and budget <= 140 and cones <= 1,
		"R6-P1-3: 普通难度F1固定常规词条、预算<=140且路障<=1",
		"mod=%s budget=%d cones=%d" % [mod_id, budget, cones])


static func _test_pvz12_p0_fixes(r: Node) -> void:
	# (a) Sun enters "suns" group & GoldMagnet collects both Sun and GoldCoin with bonus
	RunData.start_brain_run("ocd", ["gold_magnet", "peashooter", "sunflower"], "day_frontyard", "normal", 66104)
	var gm := await r.call("_spawn_game") as GameManager
	var gm_ok := false
	var gm_detail := ""
	if gm != null:
		gm.zombie_spawner.set_process(false)
		gm.wave_director.set_process(false)
		gm.current_sun = 100
		var g0: int = RunData.gold
		var s0: int = gm.current_sun
		var gmag_ps := load("res://scenes/plants/gold_magnet.tscn") as PackedScene
		var gmag := gmag_ps.instantiate() as GoldMagnet
		gmag.setup(DataRegistry.get_plant("gold_magnet"), 1, 0, 0)
		gm.grid_manager.place_plant(gmag, 2, 2)
		gm.add_child(gmag)
		gmag.set_process(false)
		var sun_ps := load("res://scenes/effects/sun.tscn") as PackedScene
		var sun := sun_ps.instantiate() as Sun
		sun.sun_amount = 25
		gm.add_child(sun)
		sun.set_process(false)
		var coin := GoldCoin.new()
		coin.gold_amount = 20
		gm.add_child(coin)
		coin.set_process(false)
		await r.get_tree().process_frame
		var in_suns: bool = sun.is_in_group("suns")
		var in_coins: bool = coin.is_in_group("gold_coins")
		gmag._attack_process(1.0)
		gmag._attack_process(1.0)
		await r.get_tree().process_frame
		var ds: int = gm.current_sun - s0
		var dg: int = RunData.gold - g0
		gm_ok = in_suns and in_coins and ds == 29 and dg == 23
		gm_detail = "grp=%s/%s ds=%d dg=%d" % [str(in_suns), str(in_coins), ds, dg]
		# (d) Cactus bite thorns enforce 450ms per-attacker ICD
		BattleClock.reset()
		var cac_ps := load("res://scenes/plants/cactus.tscn") as PackedScene
		var cac := cac_ps.instantiate() as Cactus
		cac.setup(DataRegistry.get_plant("cactus"), 1, 0, 0)
		gm.grid_manager.place_plant(cac, 3, 2)
		gm.add_child(cac)
		cac.set_process(false)
		var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
		var zb := z_ps.instantiate() as ZombieBase
		zb.setup(DataRegistry.get_zombie("basic"))
		gm.add_child(zb)
		zb.set_process(false)
		zb.current_armor_health = 0.0
		zb.current_health = 200.0
		var h0: float = zb.current_health
		cac.take_damage(20.0, zb)
		var cd1: float = h0 - zb.current_health
		cac.take_damage(20.0, zb)
		var cd2: float = (h0 - cd1) - zb.current_health
		BattleClock.tick(0.50)
		cac.take_damage(20.0, zb)
		var cd3: float = (h0 - cd1 - cd2) - zb.current_health
		var cac_ok: bool = is_equal_approx(cd1, 18.0) and is_equal_approx(cd2, 0.0) and is_equal_approx(cd3, 18.0)
		gm_detail += " cac=%.0f/%.0f/%.0f" % [cd1, cd2, cd3]
		gm_ok = gm_ok and cac_ok
		await r.call("_free_game", gm)

	# (b) All 6 fixed plant tags are valid keys in StatPipeline.TAG_NAMES
	var tags_ok := true
	var bad_tags: Array[String] = []
	for pid: String in ["gatling_pea", "split_pea", "cabbage_pult", "cactus", "scaredy_shroom", "spikerock"]:
		var pd: PlantData = DataRegistry.get_plant(pid)
		if pd == null or pd.tags.is_empty():
			tags_ok = false; bad_tags.append(pid + ":empty"); continue
		for tg in pd.tags:
			if not StatPipeline.TAG_NAMES.has(tg):
				tags_ok = false; bad_tags.append("%s:%s" % [pid, tg])

	# (c) All 10 new plants have non-empty T3/T4 traits
	var traits_ok := true
	var bad_tr: Array[String] = []
	for pid: String in ["cabbage_pult", "cactus", "doom_shroom", "gatling_pea", "hypno_shroom", "scaredy_shroom", "spikerock", "split_pea", "tangle_kelp", "twin_sunflower"]:
		if PlantGrowthService.get_tier_trait(pid, 3).is_empty() or PlantGrowthService.get_tier_trait(pid, 4).is_empty():
			traits_ok = false; bad_tr.append(pid)

	# (e) tangle_kelp excluded from dry-lawn offensive pity
	var kelp_ok: bool = not ItemPoolPolicy.is_offensive_plant(DataRegistry.get_plant("tangle_kelp"))
	_ok(r, gm_ok and tags_ok and traits_ok and kelp_ok,
		"R6-P1-4: 吸金磁双组加成/仙人掌ICD/6株合法羁绊/10株高阶文案/海草防错发保底",
		"%s tags=%s(%s) tr=%s(%s) kelp=%s" % [gm_detail, str(tags_ok), ",".join(bad_tags), str(traits_ok), ",".join(bad_tr), str(kelp_ok)])
