extends RefCounted

## 平衡性调整 P2（构筑与大脑）自动化回归测试套件（通过 preload 从 test_runner.gd 调用）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- S. 平衡方案 P2（构筑与大脑）专项回归 ----------")
	await _test_p2_1_plants(r)
	await _test_p2_2_items_and_relics(r)
	await _test_p2_3_brains(r)
	await _test_p2_4_inscriptions(r)
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_p2_1_plants(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 30301)

	var host := Node2D.new()
	tree.root.add_child(host)

	# 1) gloom_shroom: T3 对甲 1.20x，仅末段触发斩杀
	rd.call("add_item", "mycelium_network")
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var zg := z_ps.instantiate() as ZombieBase
	zg.position = Vector2(900, 300); zg.row = 2; zg.custom_hp_mult = 5.0
	zg.setup(dr.call("get_zombie", "basic") as ZombieData)
	host.add_child(zg)
	var gloom := (load("res://scenes/plants/gloom_shroom.tscn") as PackedScene).instantiate() as GloomShroom
	gloom.position = Vector2(880, 300); gloom.grid_pos = Vector2i(5, 2)
	gloom.setup(dr.call("get_plant", "gloom_shroom") as PlantData, 1, 0, 0)
	host.add_child(gloom)
	await tree.process_frame
	zg.row = 2
	zg.current_health = 500.0 * 0.10
	gloom._pulse_hit(false)
	var non_final_alive := zg.is_active and zg.current_health < 50.0 and zg.current_health > 0.0
	gloom._pulse_hit(true)
	var final_exec := not zg.is_active

	# 2) marigold: T1=20, T3=28(不产阳), T4=36(产25☀)
	var mg := (load("res://scenes/plants/marigold.tscn") as PackedScene).instantiate() as Marigold
	mg.position = Vector2(400, 300)
	mg.setup(dr.call("get_plant", "marigold") as PlantData, 1, 0, 0)
	host.add_child(mg)
	var cap1 := mg._get_wave_gold_cap()
	mg.star_level = 3
	var cap3 := mg._get_wave_gold_cap()
	BuildCombatEngine.marigold_wave_gold = 0
	var ch_before := host.get_child_count()
	mg._spawn_coin()
	var spawned_t3_sun := false
	for i in range(ch_before, host.get_child_count()):
		if host.get_child(i) is Sun: spawned_t3_sun = true
	mg.star_level = 4
	var cap4 := mg._get_wave_gold_cap()
	var mari_ok := cap1 == 20 and cap3 == 28 and cap4 == 36 and not spawned_t3_sun

	# 3) imitater: T4 满阶 1.12，复制 legend +50☀ & x1.25 CD
	var im_deck: Array = [
		{"plant_id": "gloom_shroom", "star": 4, "exp": 0},
		{"plant_id": "imitater", "star": 4, "exp": 0, "mimic_id": "gloom_shroom"},
	]
	var im_eff := PlantGrowthService.resolve_slot_effective(im_deck, 1)
	var im_ok := is_equal_approx(float(im_eff["bonus_mult"]), 1.12) and int(im_eff["cost_discount"]) == -25 and is_equal_approx(float(im_eff["cd_mult"]), 0.65 * 1.25)

	# 4) cattail: 单发追踪刺 + T3每第3发强化刺
	var cat_pd := dr.call("get_plant", "cattail") as PlantData
	var cat_ok := cat_pd.sun_cost == 200 and is_equal_approx(cat_pd.attack_damage, 25.0)

	# 5) magnet_shroom: 高甲普通怪吸55%、Boss吸22%
	var z_hvy := z_ps.instantiate() as ZombieBase
	z_hvy.position = Vector2(900, 300); z_hvy.setup(dr.call("get_zombie", "bucket") as ZombieData)
	host.add_child(z_hvy)
	var mag := (load("res://scenes/plants/magnet_shroom.tscn") as PackedScene).instantiate() as MagnetShroom
	mag.position = Vector2(820, 300); mag.setup(dr.call("get_plant", "magnet_shroom") as PlantData, 1, 0, 0)
	host.add_child(mag)
	var z_boss := z_ps.instantiate() as ZombieBase
	z_boss.position = Vector2(900, 300); z_boss.is_boss = true; z_boss.setup(dr.call("get_zombie", "bucket") as ZombieData)
	host.add_child(z_boss)
	var z_jib := (load("res://scenes/zombies/jackinthebox.tscn") as PackedScene).instantiate() as ZombieBase
	z_jib.position = Vector2(900, 300); z_jib.setup(dr.call("get_zombie", "jackinthebox") as ZombieData)
	host.add_child(z_jib)
	await tree.process_frame
	z_hvy.current_armor_health = 2000.0
	z_boss.current_armor_health = 10000.0
	mag._strip_target(z_hvy, 1)
	var arm_after := z_hvy.current_armor_health
	mag._strip_target(z_boss, 2)
	var jib_sun_box := [0]
	var jib_cb := func(amt: int) -> void: jib_sun_box[0] += amt
	EventBus.sun_collected.connect(jib_cb)
	mag._strip_target(z_jib, 3)
	EventBus.sun_collected.disconnect(jib_cb)
	var jib_ok: bool = bool((z_jib.trait_state as Dictionary).get("jack_disarmed", false)) and int(jib_sun_box[0]) == 15
	var mag_ok := is_equal_approx(arm_after, 0.0) and is_equal_approx(z_boss.current_armor_health, 7800.0)

	# 6) cherry_bomb 保底 + T4 返50☀；chomper 咀嚼40%减伤；sea_shroom 耐旱；peashooter 0.80；spikeweed T3扛冰车；pumpkin T4 3s ICD
	var cb := (load("res://scenes/plants/cherry_bomb.tscn") as PackedScene).instantiate() as CherryBomb
	cb.setup(dr.call("get_plant", "cherry_bomb") as PlantData, 4, 0, 0)
	host.add_child(cb)
	var zb_pct := z_ps.instantiate() as ZombieBase
	zb_pct.position = Vector2(900, 300); zb_pct.setup(dr.call("get_zombie", "basic") as ZombieData)
	host.add_child(zb_pct)
	zb_pct.current_health = 10000.0; zb_pct.current_armor_health = 0.0; zb_pct.is_boss = false
	var cb_b1 := cb._calc_pct_bonus(zb_pct)
	zb_pct.is_boss = true; zb_pct.current_health = 100000.0
	var cb_b2 := cb._calc_pct_bonus(zb_pct)
	var chomp := (load("res://scenes/plants/chomper.tscn") as PackedScene).instantiate() as Chomper
	chomp.setup(dr.call("get_plant", "chomper") as PlantData, 1, 0, 0)
	host.add_child(chomp)
	var ch_hp0 := chomp.current_health
	chomp.is_chewing = true; chomp.take_damage(100.0, zb_pct)
	var chomp_ok := is_equal_approx(ch_hp0 - chomp.current_health, 60.0)
	var ss := (load("res://scenes/plants/sea_shroom.tscn") as PackedScene).instantiate() as SeaShroom
	ss.setup(dr.call("get_plant", "sea_shroom") as PlantData, 1, 0, 0)
	host.add_child(ss)
	ss._tick_dehydration(120.0)
	var sea_ok := ss.is_active and ss.is_dry and not ItemRelicBonusHelper.is_sea_shroom_offer_allowed(rd, "day_frontyard", []) and ItemRelicBonusHelper.is_sea_shroom_offer_allowed(rd, "mist_night", [])
	var pea3 := ProjectileBase.new()
	var pea_p := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as Peashooter
	pea_p.setup(dr.call("get_plant", "peashooter") as PlantData, 3, 0, 0)
	host.add_child(pea_p); host.add_child(pea3)
	pea_p._apply_tier_projectile_traits(pea3)
	var pea_ok := is_equal_approx(pea3.pierce_damage_mult, 0.80)
	var spk := (load("res://scenes/plants/spikeweed.tscn") as PackedScene).instantiate() as Spikeweed
	spk.setup(dr.call("get_plant", "spikeweed") as PlantData, 3, 0, 0)
	host.add_child(spk)
	var z_zomb := (load("res://scenes/zombies/zomboni.tscn") as PackedScene).instantiate() as ZombieBase
	z_zomb.position = Vector2(900, 300); z_zomb.setup(dr.call("get_zombie", "zomboni") as ZombieData)
	host.add_child(z_zomb)
	ZombieSpecialTraits._puncture_zomboni(z_zomb, spk)
	var spk_ok := spk.is_active and is_equal_approx(spk.current_health, spk.max_effective_health * 0.50)
	var pmk := (load("res://scenes/plants/pumpkin.tscn") as PackedScene).instantiate() as Pumpkin
	pmk.position = Vector2(880, 300); pmk.setup(dr.call("get_plant", "pumpkin") as PlantData, 4, 0, 0)
	host.add_child(pmk)
	zb_pct.position = Vector2(900, 300); zb_pct.is_stunned = false
	pmk.current_health = 0.0; pmk.die()
	var icd1 := int(zb_pct.get_meta("pumpkin_stun_icd_ms", -1))
	var pmk2 := (load("res://scenes/plants/pumpkin.tscn") as PackedScene).instantiate() as Pumpkin
	pmk2.position = Vector2(880, 300); pmk2.setup(dr.call("get_plant", "pumpkin") as PlantData, 4, 0, 0)
	host.add_child(pmk2); pmk2.current_health = 0.0; pmk2.die()
	var pmk_ok := icd1 >= 0 and int(zb_pct.get_meta("pumpkin_stun_icd_ms", -1)) == icd1

	host.queue_free()
	await tree.process_frame
	_ok(r, non_final_alive and final_exec and mari_ok and im_ok and cat_ok and mag_ok and jib_ok and is_equal_approx(cb_b1, 1800.0) and is_equal_approx(cb_b2, 2500.0) and chomp_ok and sea_ok and pea_ok and spk_ok and pmk_ok,
		"P2-1: 重点植物单卡调优（曾哥末段/金盏上限/模仿者传奇罚/磁力比例与小丑缴械/樱桃保底/大嘴减伤/水兵耐旱/豌豆衰减/地刺/南瓜ICD）",
		"nonfin=%s fin=%s mari=%s im=%s cat=%s mag=%s jib=%s cb1=%.0f cb2=%.0f chomp=%s sea=%s pea=%s spk=%s pmk=%s" % [str(non_final_alive), str(final_exec), str(mari_ok), str(im_ok), str(cat_ok), str(mag_ok), str(jib_ok), cb_b1, cb_b2, str(chomp_ok), str(sea_ok), str(pea_ok), str(spk_ok), str(pmk_ok)])


static func _test_p2_2_items_and_relics(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	rd.call("start_brain_run", "ocd", ["peashooter", "puff_shroom", "wallnut"], "day_frontyard", "normal", 30302)
	rd.call("add_item", "dave_taco")
	rd.call("add_item", "frost_core")
	rd.call("add_item", "heavy_pea")
	rd.call("add_item", "sharp_thorns")
	rd.call("add_item", "brain_magnet")
	rd.call("add_item", "night_dew")

	var taco_disc := is_equal_approx(EconomyService.get_item_discount_mult(rd), 0.88)
	var taco_1 := ItemRelicBonusHelper.can_trigger_dave_taco(rd)
	ItemRelicBonusHelper.mark_dave_taco_used(rd)
	var taco_2 := not ItemRelicBonusHelper.can_trigger_dave_taco(rd)
	rd.set("current_act", 2)
	var taco_act2 := ItemRelicBonusHelper.can_trigger_dave_taco(rd)

	var reroll_0 := LevelUpChipHelper.get_reroll_cost(rd) == 0
	var rr_ok := LevelUpChipHelper.try_reroll(rd)
	var reroll_after := LevelUpChipHelper.get_reroll_cost(rd) == 15

	var fake_env := (load("res://scripts/maps/environment_controller.gd") as Script).new() as Node
	var nd_day := ItemRelicBonusHelper.get_night_dew_start_sun(fake_env, rd) == 0
	fake_env.set("time_of_day", "night")
	var nd_sun := nd_day and ItemRelicBonusHelper.get_night_dew_start_sun(fake_env, rd) == 35
	fake_env.free()

	var heavy_2 := PostBattleLootHelper.can_offer_item(dr.call("get_item", "heavy_pea") as ItemData, ["heavy_pea"])
	var sharp_crit := is_equal_approx(BrainTraitService.get_crit_dmg_mult(true, rd), 2.15)
	var slow_res_ok := is_equal_approx(ItemRelicBonusHelper.get_slow_resist_mult(rd), 0.70)

	rd.call("add_item", "golden_fertilizer")
	var fert_rng := RandomNumberGenerator.new()
	fert_rng.seed = 42
	var exp0 := 0
	for sv0 in (rd.get("deck") as Array):
		exp0 += int((sv0 as Dictionary)["exp"]) + (int((sv0 as Dictionary)["star"]) - 1) * 10
	var fert_hit := false
	for _i in range(20):
		if not ItemRelicBonusHelper.try_golden_fertilizer_exp(rd, fert_rng).is_empty():
			fert_hit = true; break
	var exp_after := 0
	for sv1 in (rd.get("deck") as Array):
		exp_after += int((sv1 as Dictionary)["exp"]) + (int((sv1 as Dictionary)["star"]) - 1) * 10

	# Relics
	var relics_n_ok := TowerActConfig.BOSS_RELICS.size() == 17
	rd.set("card_slots", 12)
	TowerActConfig.apply_boss_relic(rd, "relic_botanical_belt")
	var belt_free := ItemRelicBonusHelper.get_free_inscriptions(rd) == 1
	var belt_ov := float((rd.get("stats") as Dictionary).get("damage_pct", 0.0)) >= 0.149

	rd.set("run_lives", 1)
	(rd.get("damaged_mower_rows") as Array).append(0)
	TowerActConfig.apply_boss_relic(rd, "relic_aegis_seed")
	var aegis_ok := RunModifierHelper.get_max_lives(rd) == 6 and int(rd.get("run_lives")) == 6 and (rd.get("damaged_mower_rows") as Array).is_empty()

	TowerActConfig.apply_boss_relic(rd, "relic_barrage_storm")
	var storm_prof := BuildArchetypeService.get_active_profile(rd)
	var storm_def: Dictionary = BuildArchetypeService.RELIC_MECHANICS["relic_barrage_storm"]
	var storm_ok := (not storm_def.has("swarm_spd_per_plant")) and is_equal_approx(float(storm_prof["crit_ricochet"]), 0.50)
	TowerActConfig.apply_boss_relic(rd, "relic_greed_chalice")
	TowerActConfig.apply_boss_relic(rd, "relic_sun_crown")
	TowerActConfig.apply_boss_relic(rd, "relic_chrono_petal")
	TowerActConfig.apply_boss_relic(rd, "relic_mycelium_heart")
	var stats_b := (rd.get("stats") as Dictionary).duplicate()
	TowerActConfig.apply_boss_relic(rd, "relic_burn_bridges")
	var burn_ok := is_equal_approx(float((rd.get("stats") as Dictionary)["damage_pct"]) - float(stats_b.get("damage_pct", 0.0)), 0.34)
	var hp_b := float((rd.get("stats") as Dictionary).get("plant_hp_pct", 0.0))
	TowerActConfig.apply_boss_relic(rd, "relic_eternal_night")
	var night_hp_ok := is_equal_approx(float((rd.get("stats") as Dictionary)["plant_hp_pct"]) - hp_b, -0.15)
	var cap_ok := ItemRelicBonusHelper.get_interest_cap(rd) == 10 and is_equal_approx(ItemRelicBonusHelper.get_battle_gold_mult(rd), 1.15) and BuildArchetypeService.get_carryover_sun_cap(rd) >= 100
	var prep_ok := AscensionConfig.adjust_prep_delay(5.0, 0, rd) >= 7.49
	var rel_ok := storm_ok and burn_ok and night_hp_ok

	var host := Node2D.new(); tree.root.add_child(host)
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var zm := z_ps.instantiate() as ZombieBase
	zm.position = Vector2(900, 300); zm.setup(dr.call("get_zombie", "basic") as ZombieData)
	host.add_child(zm)
	zm.current_health = 500.0
	var psh := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	psh.position = Vector2(880, 300); psh.setup(dr.call("get_plant", "puff_shroom") as PlantData, 1, 0, 0)
	host.add_child(psh)
	var myc_fired := ItemRelicBonusHelper.trigger_mycelium_heart_death(psh, tree, 0.0)
	var myc_dmg := is_equal_approx(zm.current_health, 400.0)

	# gold_watering_can CD -15% & garden_rake
	rd.call("add_item", "gold_watering_can"); rd.call("add_item", "garden_rake")
	var gm_r := await r.call("_spawn_game") as GameManager
	var can_rake_ok := false
	if gm_r != null:
		var zt := gm_r.get("zen_tool_controller") as ZenToolController
		var pt_r := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
		pt_r.setup(dr.call("get_plant", "wallnut") as PlantData, 1, 0, 0)
		gm_r.grid_manager.place_plant(pt_r, 0, 0); gm_r.add_child(pt_r)
		zt.toggle_tool("water"); zt.apply_tool_at(Vector2i(0, 0))
		var can_ok := is_equal_approx(float(zt.max_cds["water"]), ZenToolController.WATER_CD * 0.85)
		var rake1 := GardenRake.spawn_if_owned(gm_r)
		var zb_norm := z_ps.instantiate() as ZombieBase
		zb_norm.position = Vector2(900, 300); zb_norm.setup(dr.call("get_zombie", "bucket") as ZombieData)
		gm_r.add_child(zb_norm); zb_norm.current_armor_health = 3000.0
		rake1.trigger_on(zb_norm)
		var rake_kill := not zb_norm.is_active
		var rake2 := GardenRake.spawn_if_owned(gm_r)
		var zb_b := z_ps.instantiate() as ZombieBase
		zb_b.position = Vector2(900, 300); zb_b.is_boss = true; zb_b.setup(dr.call("get_zombie", "bucket") as ZombieData)
		gm_r.add_child(zb_b); zb_b.current_health = 5000.0; zb_b.current_armor_health = 5000.0
		var rake_boss_dmg := rake2.trigger_on(zb_b)
		can_rake_ok = can_ok and rake_kill and is_equal_approx(rake_boss_dmg, 1600.0)
		await r.call("_free_game", gm_r)

	host.queue_free()
	await tree.process_frame

	_ok(r, taco_disc and taco_1 and taco_2 and taco_act2 and reroll_0 and rr_ok and reroll_after and nd_sun and heavy_2 and sharp_crit and slow_res_ok and fert_hit and exp_after > exp0 and relics_n_ok and belt_free and belt_ov and aegis_ok and cap_ok and prep_ok and rel_ok and myc_fired and myc_dmg and can_rake_ok,
		"P2-2: 饰品重调（卷饼88折限1次/脑磁免刷/夜露/重豆/锐刺/极寒穿透/金坷垃/黄金壶/钉耙）与 17 首领圣物全部生效",
		"taco=%s/%s/%s disc=%s nd=%s h2=%s sc=%s sr=%s fert=%s exp=%s rr=%s/%s rn=%s belt=%s/%s aegis=%s cap=%s prep=%s rel=%s mf=%s myc=%s cr=%s" % [str(taco_1), str(taco_2), str(taco_act2), str(taco_disc), str(nd_sun), str(heavy_2), str(sharp_crit), str(slow_res_ok), str(fert_hit), str(exp_after > exp0), str(reroll_0), str(reroll_after), str(relics_n_ok), str(belt_free), str(belt_ov), str(aegis_ok), str(cap_ok), str(prep_ok), str(rel_ok), str(myc_fired), str(myc_dmg), str(can_rake_ok)])


static func _test_p2_3_brains(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()

	# monochrome: 同族阵型（排除载具与爆破），<=2个家族免罚，3家族-12%
	rd.call("start_brain_run", "monochrome", ["peashooter", "repeater", "sunflower"], "day_frontyard", "normal", 30303)
	var gm := await r.call("_spawn_game") as GameManager
	var mono_2_ok := false; var mono_3_ok := false
	if gm != null:
		for pair in [["peashooter", 0], ["repeater", 1], ["sunflower", 2], ["lily_pad", 3], ["cherry_bomb", 4]]:
			var p := (load("res://scenes/plants/%s.tscn" % str(pair[0])) as PackedScene).instantiate() as PlantBase
			p.setup(dr.call("get_plant", str(pair[0])) as PlantData, 1, 0, 0)
			gm.grid_manager.place_plant(p, 0, int(pair[1])); gm.add_child(p)
		mono_2_ok = is_equal_approx(BrainTraitService.get_global_damage_mult(rd), 1.0)
		var p3 := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
		p3.setup(dr.call("get_plant", "wallnut") as PlantData, 1, 0, 0)
		gm.grid_manager.place_plant(p3, 1, 0); gm.add_child(p3)
		mono_3_ok = is_equal_approx(BrainTraitService.get_global_damage_mult(rd), 0.88)
		await r.call("_free_game", gm)

	# minimalist: 初阳+50、攻速+15%、无经验惩罚、空位精锐平滑加成
	rd.call("start_brain_run", "minimalist", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 30304)
	var min_stats := is_equal_approx(float((rd.get("stats") as Dictionary)["damage_pct"]), 0.25) and is_equal_approx(float((rd.get("stats") as Dictionary)["attack_speed_pct"]), 0.15) and is_equal_approx(float(rd.get("xp_mult")), 1.0) and int(rd.get("starting_sun_bonus")) == 50

	# masochist(铁头硬汉): 生命+40%、take_eco_damage 承伤>=300充能、阵亡防御+1层
	rd.call("start_brain_run", "masochist", ["wallnut", "peashooter", "sunflower"], "day_frontyard", "normal", 30305)
	var mas_cc := float((rd.get("stats") as Dictionary)["plant_hp_pct"]) >= 0.39
	var gm_m := await r.call("_spawn_game") as GameManager
	var mas_eco_ok := false; var mas_def_ok := false
	if gm_m != null:
		var rt := gm_m.get("brain_runtime") as BrainTraitRuntime
		var nut := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
		nut.setup(dr.call("get_plant", "wallnut") as PlantData, 1, 0, 0)
		gm_m.grid_manager.place_plant(nut, 0, 0); gm_m.add_child(nut)
		nut.take_eco_damage(310.0, "cold")
		mas_eco_ok = int(rt.get("maso_stacks")) >= 1
		var st_before := int(rt.get("maso_stacks"))
		nut.die()
		mas_def_ok = int(rt.get("maso_stacks")) == mini(6, st_before + 1)
		await r.call("_free_game", gm_m)

	# tactician: 6槽、手套5s CD、手套移位超频+25%
	rd.call("start_brain_run", "tactician", ["snow_pea", "repeater", "sun_shroom"], "day_frontyard", "normal", 30306)
	var tac_slots := int(rd.get("card_slots")) == 6 and is_equal_approx(BrainTraitService.get_glove_cd(rd), 5.0)
	var gm_t := await r.call("_spawn_game") as GameManager
	var tac_focus_ok := false
	if gm_t != null:
		var tp := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
		tp.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
		gm_t.grid_manager.place_plant(tp, 0, 0); gm_t.add_child(tp)
		var dmg_base := is_equal_approx(BrainTraitService.get_plant_local_mult(tp, "attack_damage"), 1.0)
		BrainTraitRuntimeFx.handle_tactical_overclock(r.get_tree(), tp)
		var dmg_oc := is_equal_approx(BrainTraitService.get_plant_local_mult(tp, "attack_damage"), 1.25)
		tac_focus_ok = dmg_base and dmg_oc
		await r.call("_free_game", gm_t)

	_ok(r, mono_2_ok and mono_3_ok and min_stats and mas_cc and mas_eco_ok and mas_def_ok and tac_slots and tac_focus_ok,
		"P2-3: 十大脑特质校准（纯色同族2族免罚/3族-12%/极简下调/受虐环境充能+阵亡+2/战术6槽+集火刷新）",
		"mono=%s/%s mas=%s/%s/%s tac=%s/%s" % [str(mono_2_ok), str(mono_3_ok), str(mas_cc), str(mas_eco_ok), str(mas_def_ok), str(tac_slots), str(tac_focus_ok)])


static func _test_p2_4_inscriptions(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 30307)
	var c0 := CardInscriptionService.get_workshop_cost(rd) == 45
	CardInscriptionService.apply_to_slot(rd, 0, "vanguard", 0)
	var c1 := CardInscriptionService.get_workshop_cost(rd) == 70
	CardInscriptionService.apply_to_slot(rd, 1, "sniper", 0)
	var c2 := CardInscriptionService.get_workshop_cost(rd) == 95
	TowerActConfig.apply_boss_relic(rd, "relic_botanical_belt")
	var c_free := CardInscriptionService.get_workshop_cost(rd) == 0
	CardInscriptionService.apply_to_slot(rd, 2, "martyr", 0, false)
	var anvil_no_consume := ItemRelicBonusHelper.get_free_inscriptions(rd) == 1
	CardInscriptionService.apply_to_slot(rd, 2, "martyr", 0, true)
	var shop_consume := ItemRelicBonusHelper.get_free_inscriptions(rd) == 0

	var host := Node2D.new(); tree.root.add_child(host)
	var pv := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	pv.inscription = "vanguard"; pv.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	pv.grid_pos = Vector2i(4, 0); host.add_child(pv)
	var vg_col5 := is_equal_approx(CardInscriptionService.get_plant_local_mult(pv, "attack_damage"), 1.32)

	var zm := (load("res://scenes/zombies/bucket.tscn") as PackedScene).instantiate() as ZombieBase
	zm.position = Vector2(700, 300); zm.setup(dr.call("get_zombie", "bucket") as ZombieData)
	host.add_child(zm)
	var x0 := zm.position.x; var ehp0 := zm.current_health + zm.current_armor_health
	var pm := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	pm.inscription = "martyr"; pm.position = Vector2(680, 300)
	pm.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0); host.add_child(pm)
	pm.die()
	var mt_kb := zm.position.x > x0 + 30.0 and (ehp0 - (zm.current_health + zm.current_armor_health)) >= 220.0 and zm.is_stunned
	host.queue_free()
	await tree.process_frame

	_ok(r, c0 and c1 and c2 and c_free and anvil_no_consume and shop_consume and vg_col5 and mt_kb,
		"P2-4: 铭文工坊递增定价(45/70/95G)、腰带免费权互斥与前哨5列/殉爆击退定身生效")
