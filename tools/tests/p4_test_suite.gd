extends RefCounted

## P4.0 ~ P4.3 自动化验收套件（通过 preload 从 test_runner.gd 调用）


static func _line_count(res_path: String) -> int:
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return 9999
	var txt := f.get_as_text()
	f.close()
	return txt.split("\n").size()


static func _ok(runner: Node, cond: bool, name: String, extra: String = "") -> void:
	runner.call("_ok", cond, name, extra)


static func _read_save_cells() -> int:
	var cfg := ConfigFile.new()
	return int(cfg.get_value("progress", "total_brain_cells", 0)) if cfg.load(SaveService.SAVE_PATH) == OK else 0


static func run(runner: Node) -> void:
	print("\n---------- O. P4 融合借鉴：前置加固 / 旅行无尽 / 实战构筑 / 生态迁移泳池 ----------")
	await _test_p40(runner)
	await _test_p41(runner)
	await _test_p42(runner)
	await _test_p43(runner)
	TravelRunService.clear_active_battle_node()
	TravelSaveService.clear_save()
	TravelRecordService.clear_records()
	RunSaveService.clear_save()
	ZombieSpatialCache.invalidate()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(runner.get_tree())
	runner.get_node("/root/RunData").reset_run()
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame


static func _test_p40(runner: Node) -> void:
	var rd := runner.get_node("/root/RunData")
	var dr := runner.get_node("/root/DataRegistry")
	var hub_paths := [
		"res://scripts/roguelike/run_data.gd",
		"res://scripts/core/game_manager.gd",
		"res://scripts/core/zombie_spawner.gd",
		"res://scripts/core/node_wave_director.gd",
	]
	var max_l := 0
	for p in hub_paths:
		max_l = maxi(max_l, _line_count(p))
	_ok(runner, max_l <= 265, "P4.0-1: 四大核心控制脚本行数均压至 <=265 (实际 max=%d)" % max_l)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9601)
	var gm: Node = await runner.call("_spawn_game")
	if gm != null:
		var tree := runner.get_tree()
		var zb_scn := load("res://scenes/zombies/basic.tscn") as PackedScene
		var z1 := zb_scn.instantiate() as Node2D
		z1.call("setup", dr.call("get_zombie", "basic"))
		z1.set("row", 1); z1.position = Vector2(900, 260)
		gm.add_child(z1)
		await tree.process_frame
		var hit_row1 := z1 in ZombieSpatialCache.get_in_row(tree, 1)
		var g_cell := (gm.get("grid_manager") as Node).call("get_cell", 1, 2) as Node
		var g_pd := dr.call("get_plant", "garlic") as PlantData
		var garlic_scn := load("res://scenes/plants/garlic.tscn") as PackedScene
		var gar := garlic_scn.instantiate() as Garlic
		gar.setup(g_pd, 1, int(g_cell.get("terrain_type")), 0)
		gm.add_child(gar)
		await tree.process_frame
		gar.divert_zombie(z1)
		var r_after := int(z1.get("row"))
		var moved_bucket := (r_after != 1) and (z1 in ZombieSpatialCache.get_in_row(tree, r_after)) and not (z1 in ZombieSpatialCache.get_in_row(tree, 1))
		z1.call("die")
		await tree.process_frame
		var gone_after_die := not (z1 in ZombieSpatialCache.get_in_row(tree, r_after))

		var sp := gm.get("zombie_spawner") as ZombieSpawner
		sp.clear_emitted = false
		sp.wave_active = true
		sp.is_spawning = true
		sp.is_waiting_for_wave = false
		sp.max_alive_zombies = 1
		var q_one: Array[Dictionary] = [{"id": "basic", "row": 0, "golden": false}]
		sp.spawn_queue = q_one
		sp.spawn_timer = 0.0
		var z_cap := zb_scn.instantiate() as Node2D
		z_cap.call("setup", dr.call("get_zombie", "basic"))
		z_cap.set("row", 0); z_cap.position = Vector2(920, 140)
		gm.add_child(z_cap)
		await tree.process_frame
		await tree.process_frame
		var cap_held := sp.spawn_queue.size() == 1 and not sp.clear_emitted
		z_cap.queue_free(); gar.queue_free()
		await runner.call("_free_game", gm)
		_ok(runner, hit_row1 and moved_bucket and gone_after_die and cap_held,
			"P4.0-2: ZombieSpatialCache 按行分桶+大蒜/死亡失效刷新，同屏僵尸上限门控不提前清空",
			"h1=%s mv=%s die=%s cap=%s" % [str(hit_row1), str(moved_bucket), str(gone_after_die), str(cap_held)])
	else:
		_ok(runner, false, "P4.0-2: 无法实例化游戏场景")

	var bg_fy := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_day.jpg", "night", "power_tiles")
	var bg_fr := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_frostbite.jpg", "night", "ice_lanes")
	var bg_rf := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_roof_day.jpg", "night", "")
	var bg_pl := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_pool_5row_day.jpg", "night", "pool_canal")
	var bg_s3 := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_day.jpg", "day", "sod_3row")
	var bg_s1 := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_day.jpg", "day", "sod_1row")
	var bg_us := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_day.jpg", "day", "unsodded")
	var bg_rfp := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_day.jpg", "day", "roof")
	var bg_rfn := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_night.jpg", "night", "roof")
	_ok(runner,
		str(bg_fy["path"]).ends_with("lawn_night.jpg")
		and str(bg_fr["path"]).ends_with("lawn_frostbite.jpg")
		and str(bg_rf["path"]).ends_with("lawn_roof_night.jpg")
		and str(bg_pl["path"]).ends_with("lawn_pool_5row_night.jpg")
		and str(bg_s3["path"]).ends_with("lawn_sod_3row.jpg")
		and str(bg_s1["path"]).ends_with("lawn_sod_1row.jpg")
		and str(bg_us["path"]).ends_with("lawn_unsodded.jpg")
		and str(bg_rfp["path"]).ends_with("lawn_roof_day.jpg")
		and str(bg_rfn["path"]).ends_with("lawn_roof_night.jpg"),
		"P4.0-3: SceneBackgroundCatalog 永夜/黑夜按生态正确切换昼夜底图")
	var late_a1 := ["roof", "pool", "pool_canal", "graves", "cursed_crypt"]
	var late_a2 := ["roof", "pool", "graves", "cursed_crypt"]
	var a1_p := TowerActConfig.get_act(1)["presets"] as Array
	var a2_p := TowerActConfig.get_act(2)["presets"] as Array
	var a3_p := TowerActConfig.get_act(3)["presets"] as Array
	var tier_ok := ("roof" in a3_p) and ("pool_canal" in a2_p)
	for lp in late_a1:
		if lp in a1_p:
			tier_ok = false
	for lp in late_a2:
		if lp in a2_p:
			tier_ok = false
	var pick_rng := RandomNumberGenerator.new(); pick_rng.seed = 20261219
	for _i in range(60):
		var p1 := TowerActConfig.pick_node_terrain_preset(1, 1, MapNode.NodeType.BATTLE, "day", pick_rng)
		var p2 := TowerActConfig.pick_node_terrain_preset(2, 1, MapNode.NodeType.BATTLE, "day", pick_rng)
		if (p1 in late_a1) or (p2 in late_a2):
			tier_ok = false
	_ok(runner, tier_ok, "P4.0-4: 原版后期地形(屋顶/墓阵)仅在第III幕出现，pool_canal 仅在第II+幕出现")


static func _test_p41(runner: Node) -> void:
	var rd := runner.get_node("/root/RunData")
	var dr := runner.get_node("/root/DataRegistry")
	var eb := runner.get_node("/root/EventBus")
	TravelSaveService.clear_save(); TravelRecordService.clear_records(); RunSaveService.clear_save()
	if FileAccess.file_exists(SaveService.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9610)
	rd.call("add_plant_card", "lily_pad", 1, true)
	rd.call("add_plant_card", "pumpkin", 1, true)
	rd.call("add_plant_card", "gloom_shroom", 3, true)
	rd.call("add_plant_card", "winter_melon", 2, true)
	rd.call("add_plant_card", "sun_shroom", 2, true)
	rd.call("add_plant_card", "cherry_bomb", 1, true)
	rd.call("ensure_map_initialized")

	var gm: Node = await runner.call("_spawn_game")
	var placed_sig_cnt: Array[int] = [0]
	var sig_cb := func(_p: Node, _gp: Vector2i) -> void: placed_sig_cnt[0] += 1
	eb.plant_placed.connect(sig_cb)

	var grid := gm.get("grid_manager") as GridManager
	grid.get_cell(2, 3).set_terrain_type(TerrainRule.TerrainType.WATER)
	var mk := func(pid: String, row: int, col: int, conv: bool = false) -> PlantBase:
		var pd := dr.call("get_plant", pid) as PlantData
		var p := (load("res://scenes/plants/%s.tscn" % pid) as PackedScene).instantiate() as PlantBase
		var cell := grid.get_cell(row, col)
		p.setup(pd, 1, int(cell.terrain_type), 0)
		if conv: p.set_meta("from_conveyor", true)
		if CarrierHelper.is_carrier_data(pd):
			cell.place_carrier(p)
		elif CellSlotHelper.is_shell_data(pd):
			cell.place_shell(p)
		else:
			cell.place_plant(p)
		gm.add_child(p)
		return p

	var p_lily := mk.call("lily_pad", 2, 3) as PlantBase
	p_lily.set("carrier_shield_hp", 77.0)
	var p_gloom := mk.call("gloom_shroom", 2, 3) as PlantBase
	p_gloom.current_health = p_gloom.max_effective_health * 0.5
	var p_pump := mk.call("pumpkin", 2, 3) as PlantBase
	var p_sunsh := mk.call("sun_shroom", 0, 1) as PlantBase
	p_sunsh.set("is_grown", true); p_sunsh.eco_status = "root_rot"; p_sunsh.set_meta("_zen_fert_t", 5.0)
	var p_conv := mk.call("peashooter", 1, 1, true) as PlantBase
	var p_bomb := mk.call("cherry_bomb", 4, 1) as PlantBase
	var _raw_refs := [p_pump, p_conv, p_bomb]

	var snap := TravelBoardSnapshot.capture(grid)
	var has_conv := false; var has_bomb := false; var layers_3 := 0
	for sv in snap:
		var sd := sv as Dictionary
		if int(sd["row"]) == 2 and int(sd["col"]) == 3: layers_3 += 1
		if str(sd["plant_id"]) == "cherry_bomb": has_bomb = true
		if int(sd["row"]) == 1 and int(sd["col"]) == 1: has_conv = true
	TravelRunService.capture_continue_snapshot(gm, rd)
	await runner.call("_free_game", gm)

	rd.call("add_plant_card", "winter_melon", 3, true)
	rd.set("total_brain_cells", 500)
	var prev_clears := SaveService.get_total_clears()
	SaveService.record_run(true)
	var clears_after_act3 := SaveService.get_total_clears()
	var cells_after_act3 := _read_save_cells()

	var entered := TravelRunService.enter_from_victory(rd)
	var wave_after_enter := int(rd.get("current_wave"))
	var active_json_exists := FileAccess.file_exists(RunSaveService.SAVE_FILE)
	var travel_saved := TravelSaveService.has_saved_travel()
	var saved_sum := TravelSaveService.get_saved_summary()
	var sum_ok := int(saved_sum.get("round", 0)) == 1 and TravelSaveService.load_into_run_data(rd)

	var gm2: Node = await runner.call("_spawn_game")
	var grid2 := gm2.get("grid_manager") as GridManager
	grid2.clear_all()
	await runner.get_tree().process_frame
	placed_sig_cnt[0] = 0
	var pre_total_placed := int(rd.get("total_plants_placed"))
	PlantUsageTracker.begin_battle()
	grid2.get_cell(2, 3).set_terrain_type(TerrainRule.TerrainType.WATER)
	var rest_snap := TravelRunService.get_state(rd).get("board_snapshot", []) as Array
	var rres := TravelBoardRestore.restore(gm2, rd, rest_snap, dr)
	await runner.get_tree().process_frame
	var c23 := grid2.get_cell(2, 3)
	var r_gloom := c23.current_plant as PlantBase
	var r_lily := c23.carrier_plant as PlantBase
	var r_sunsh := grid2.get_cell(0, 1).current_plant as PlantBase
	var side_fx_zero: bool = placed_sig_cnt[0] == 0 and int(rd.get("total_plants_placed")) == pre_total_placed and PlantUsageTracker.get_battle_snapshot().is_empty()
	var purple_ok := r_gloom != null and r_gloom.plant_data.plant_id == "gloom_shroom" and r_gloom.star_level == 3 and r_gloom.current_health < r_gloom.max_effective_health * 0.90
	var state_clean_ok := r_lily != null and is_equal_approx(float(r_lily.get("carrier_shield_hp")), 77.0) and r_sunsh != null and bool(r_sunsh.get("is_grown")) and r_sunsh.eco_status == "" and not r_sunsh.has_meta("_zen_fert_t")
	eb.plant_placed.disconnect(sig_cb)
	await runner.call("_free_game", gm2)

	var node1 := TravelRunService.prepare_next_battle(rd, dr)
	var prep_wave := int(rd.get("current_wave"))
	var tst := TravelRunService.get_state(rd)
	tst["scene_id"] = "eternal_night"
	var grav_snaps: Array = []
	for rr in range(5):
		for cc in range(6, 9):
			grav_snaps.append({"row": rr, "col": cc, "slot": "main", "plant_id": "peashooter", "star": 1, "exp": 0, "hp_ratio": 1.0})
	tst["board_snapshot"] = grav_snaps
	TravelRunService.set_state(rd, tst)
	node1 = TravelRunService.prepare_next_battle(rd, dr)
	var _n_ref := node1
	var gm_reloc: Node = await runner.call("_spawn_game")
	var delay_after_begin := float((gm_reloc.get("zombie_spawner") as ZombieSpawner).wave_delay_timer)
	var has_tray := gm_reloc.get_node_or_null("RelocationTray") != null
	await runner.call("_free_game", gm_reloc)

	var mock_gm := Node.new()
	TravelRunService.on_round_cleared(mock_gm, rd, 5, 100)
	mock_gm.queue_free()
	TravelRunService.on_travel_defeat(rd)
	var rec_best := TravelRecordService.get_best_round()
	var cells_after_defeat := _read_save_cells()
	var clears_after_defeat := SaveService.get_total_clears()

	var prof100 := TravelDifficultyService.get_round_profile(100, "normal", TravelEnemyContracts.get_active(rd))
	var no_conv := true
	for ri in range(1, 7):
		var st_r := TravelRunService.get_state(rd); st_r["round"] = ri; TravelRunService.set_state(rd, st_r)
		var b_node := TravelRoundDirector.build_round_node(rd, dr)
		if str(b_node.wave_mod.get("id", "")) == "conveyor": no_conv = false
	var t_tags: Array[String] = ["common", "mist_night", "frostbite_cave"]
	var tag_zombies: Array = dr.call("query_zombies_by_tags", t_tags, 999) as Array
	var tag_ids: Array[String] = []
	for zv in tag_zombies:
		tag_ids.append((zv as ZombieData).zombie_id)
	var has_theme_tag := ("frost_cone" in tag_ids) and ("night_sprinter" in tag_ids)

	var c_defs := TravelEnemyContracts.CONTRACTS.size()
	var c_picks := TravelEnemyContracts.roll_choices(rd, 3).size()
	for cid in ["iron_will", "frost_adapt", "elite_doctrine", "grave_rise", "last_gasp"]:
		TravelEnemyContracts.apply_contract(rd, cid, dr)
	var dummy := Node.new()
	TravelEnemyContracts.on_armor_broken(dummy)
	var iron_will_ok := is_equal_approx(TravelEnemyContracts.modify_damage_mult(dummy), 0.60)
	var slow_val := 1.0
	for _si in range(10):
		slow_val = TravelEnemyContracts.adjust_slow_mult(dummy)
	dummy.queue_free()
	var contracts_ok := c_defs == 8 and c_picks == 3 and TravelEnemyContracts.has_contract(rd, "iron_will") and iron_will_ok and slow_val >= 0.45

	var hub := (load("res://scenes/ui/travel_hub.tscn") as PackedScene).instantiate() as TravelHubUI
	runner.add_child(hub); await runner.get_tree().process_frame; hub.queue_free()
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 3, "max_cleared_round": 2})
	var gov := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	runner.add_child(gov); await runner.get_tree().process_frame
	var gov_fz := gov.title_label.get_theme_font_size("font_size")
	gov.queue_free()
	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	runner.add_child(mm); await runner.get_tree().process_frame; mm.queue_free()
	await runner.get_tree().process_frame

	_ok(runner,
		layers_3 == 3 and not has_conv and not has_bomb and entered and wave_after_enter == 22 and prep_wave >= 22
		and not active_json_exists and travel_saved and sum_ok and int(rres["restored"]) == 4 and purple_ok and state_clean_ok and side_fx_zero
		and delay_after_begin >= 13.5 and has_tray and rec_best == 1 and clears_after_act3 == prev_clears + 1 and clears_after_defeat == clears_after_act3
		and cells_after_act3 >= 500 and cells_after_defeat == cells_after_act3
		and float(prof100["speed_mult"]) <= 1.60 and int(prof100["max_total_zombies"]) <= TravelDifficultyService.MAX_TOTAL_CAP and int(prof100["sub_waves"]) >= 5 and no_conv and has_theme_tag and contracts_ok and gov_fz <= 28,
		"P4.1: 通关续玩/3层恢复绕紫卡/独立存取/22+有效波次/延迟保底/战败隔离/契约/无尽曲线/UI",
		"l3=%d rest=%d purp=%s st=%s fx=%s dly=%.2f tray=%s rec=%d wf=%d/%d nc=%s tag=%s c=%d->%d fz=%d" % [
			layers_3, int(rres["restored"]), str(purple_ok), str(state_clean_ok), str(side_fx_zero),
			delay_after_begin, str(has_tray), rec_best, wave_after_enter, prep_wave, str(no_conv), str(has_theme_tag),
			cells_after_act3, cells_after_defeat, gov_fz])


static func _test_p42(runner: Node) -> void:
	var rd := runner.get_node("/root/RunData")
	var dr := runner.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut", "snow_pea"], "day_frontyard", "normal", 9620)
	PlantUsageTracker.begin_battle()
	PlantUsageTracker.record_placed("sunflower", 50)
	PlantUsageTracker.finish_battle(null, rd)
	var w_sf := PlantUsageTracker.get_plant_weight_mult(rd, "sunflower")
	var chip_pool: Array[Dictionary] = []
	for ch in ShopCatalog.LEVEL_UP_POOL:
		chip_pool.append(ch as Dictionary)
	PlantUsageTracker.sort_chips_by_usage(rd, chip_pool, RunRngService.derive_rng(9620, "chips", 1))

	var all_duos := DuoSynergyService.get_all_duos()
	var cat_norm := DuoSynergyService.get_lab_catalog(rd)
	var base_p := int((cat_norm[0] as Dictionary)["price"])
	rd.call("start_brain_run", "warlord", ["snow_pea", "spikeweed", "wallnut"], "day_frontyard", "normal", 9621)
	rd.call("apply_boss_relic", "relic_eternal_night")
	var cat_relic := DuoSynergyService.get_lab_catalog(rd)
	var relic_p := int((cat_relic[0] as Dictionary)["price"])

	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	runner.add_child(shop); await runner.get_tree().process_frame
	ShopLabModal.open(shop)
	await runner.get_tree().process_frame
	var lab_ok := shop.get_node_or_null("ShopLabOverlay") != null
	shop.queue_free(); await runner.get_tree().process_frame

	var def_b := Tier4BranchService.get_branch(rd, "peashooter")
	Tier4BranchService.set_branch(rd, "peashooter", "b")
	Tier4BranchService.set_branch(rd, "wallnut", "b")
	var t4_ok := def_b == "a" and Tier4BranchService.get_branch(rd, "peashooter") == "b" and Tier4BranchService.get_branch(rd, "wallnut") == "b" and Tier4BranchService.get_supported_ids().size() == 4
	_ok(runner, w_sf > 1.0 and chip_pool.size() == ShopCatalog.LEVEL_UP_POOL.size() and all_duos.size() == 10 and relic_p > base_p and relic_p % 5 == 0 and lab_ok and t4_ok,
		"P4.2: 实战加权无只读报错/10组双核/实验室受价格倍率影响/4植物4阶AB改造",
		"wsf=%.2f duos=%d p=%d->%d lab=%s t4=%s" % [w_sf, all_duos.size(), base_p, relic_p, str(lab_ok), str(t4_ok)])
	var _unused := dr


static func _test_p43(runner: Node) -> void:
	var rd := runner.get_node("/root/RunData")
	var dr := runner.get_node("/root/DataRegistry")
	var scenes := TravelSceneCatalog.get_all_scenes()
	var choices := TravelSceneCatalog.roll_migration_choices("sun_frontyard", rd, 2, RunRngService.derive_rng(9630, "mig", 1))
	var ch_ok := choices.size() == 2 and str(choices[0]["id"]) != str(choices[1]["id"]) and str(choices[0]["id"]) != "sun_frontyard" and str(choices[1]["id"]) != "sun_frontyard"

	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9631)
	rd.call("mark_mower_damaged", 1)
	var pre_grace := TravelRunService.get_ocd_grace_sec(rd)
	RunModifierHelper.set_mod(rd, "travel", {
		"active": true, "round": 4, "scene_id": "sun_frontyard", "pending_migration": true,
		"board_snapshot": [
			{"row": 2, "col": 0, "slot": "carrier", "plant_id": "flower_pot", "star": 1, "exp": 0, "hp_ratio": 1.0},
			{"row": 2, "col": 1, "slot": "carrier", "plant_id": "flower_pot", "star": 1, "exp": 0, "hp_ratio": 1.0},
			{"row": 2, "col": 2, "slot": "carrier", "plant_id": "flower_pot", "star": 1, "exp": 0, "hp_ratio": 1.0},
			{"row": 2, "col": 3, "slot": "carrier", "plant_id": "flower_pot", "star": 1, "exp": 0, "hp_ratio": 1.0},
			{"row": 0, "col": 0, "slot": "carrier", "plant_id": "flower_pot", "star": 1, "exp": 0, "hp_ratio": 1.0},
		]
	})
	var fr_sum := TravelMigrationService.apply_migration(rd, "frost_tundra", dr)
	var th_sum := TravelMigrationService.apply_migration(rd, "thunder_garden", dr)
	var mig_sum := TravelMigrationService.apply_migration(rd, "pool_canal", dr)
	var st_after := TravelRunService.get_state(rd)
	var post_grace := TravelRunService.get_ocd_grace_sec(rd)
	var has_lily_card := int(rd.call("find_plant_slot", "lily_pad")) >= 0
	var conv_row2_lily := 0; var kept_row0_pot := 0
	for sv in (st_after.get("board_snapshot", []) as Array):
		var sd := sv as Dictionary
		if int(sd["row"]) == 2 and str(sd["plant_id"]) == "lily_pad": conv_row2_lily += 1
		if int(sd["row"]) == 0 and str(sd["plant_id"]) == "flower_pot": kept_row0_pot += 1
	var mig_dup := TravelMigrationService.apply_migration(rd, "pool_canal", dr)

	var m_res := load("res://resources/maps/pool_canal_5row.tres") as BattleMapData
	var map_ok := m_res != null and m_res.terrain_grid.size() == 45 and m_res.terrain_grid[18] == TerrainRule.TerrainType.WATER and m_res.terrain_grid[0] == TerrainRule.TerrainType.GRASS

	rd.call("start_brain_run", "minimalist", ["peashooter", "sunflower", "lily_pad"], "day_frontyard", "normal", 9632)
	var gm: Node = await runner.call("_spawn_game")
	var grid := gm.get("grid_manager") as GridManager
	grid.apply_terrain_preset("pool_canal", {})
	var preset_ok := grid.get_cell(2, 4).terrain_type == TerrainRule.TerrainType.WATER and grid.get_cell(0, 4).terrain_type == TerrainRule.TerrainType.GRASS and grid.get_cell(1, 2).terrain_type == TerrainRule.TerrainType.POWER_TILE
	var rsel := RowSpawnSelector.new()
	rsel.configure_from_grid(grid, GridManager.ROWS)
	var w_rng := RandomNumberGenerator.new(); w_rng.seed = 42
	var dol := dr.call("get_zombie", "dolphin_rider") as ZombieData
	var picked_water := rsel.is_water_row(2) and not rsel.is_water_row(0) and rsel.select_row("water", [], w_rng) == 2
	if dol != null:
		picked_water = picked_water and RowSpawnSelector.resolve_zombie_affinity(dol) == "water"

	var pea_pd := dr.call("get_plant", "peashooter") as PlantData
	var lily_pd := dr.call("get_plant", "lily_pad") as PlantData
	var min_plants: Array[PlantBase] = []
	for i in range(12):
		var rr := i / 9; var cc := i % 9
		if rr == 2: rr = 3
		var pp := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
		pp.setup(pea_pd, 1, 0, 0); grid.place_plant(pp, rr, cc); gm.add_child(pp); min_plants.append(pp)
	var block_13 := not bool(BrainTraitService.can_place_more_plants(gm, pea_pd)["ok"])
	var allow_lily := bool(BrainTraitService.can_place_more_plants(gm, lily_pd)["ok"])
	var lp_node := (load("res://scenes/plants/lily_pad.tscn") as PackedScene).instantiate() as PlantBase
	lp_node.setup(lily_pd, 1, TerrainRule.TerrainType.WATER, 0); grid.place_plant(lp_node, 2, 1); gm.add_child(lp_node)

	var tray := RelocationTrayBar.new()
	gm.add_child(tray)
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 4, "scene_id": "pool_canal"})
	tray.setup(gm, rd, [
		{"row": 1, "col": 0, "slot": "main", "plant_id": "peashooter", "star": 1, "exp": 0, "hp_ratio": 1.0},
		{"row": 1, "col": 1, "slot": "main", "plant_id": "peashooter", "star": 1, "exp": 0, "hp_ratio": 1.0},
		{"row": 1, "col": 2, "slot": "main", "plant_id": "sunflower", "star": 1, "exp": 0, "hp_ratio": 1.0},
	])
	tray.selected_index = 0
	var cap_blocked_no_consume := (not tray.try_place_selected(gm, Vector2i(2, 2))) and tray.free_lily_grants == 3 and tray.entries.size() == 3

	grid.remove_plant(0, 0, min_plants[0]); min_plants[0].queue_free()
	await runner.get_tree().process_frame
	var allow_after_shovel := bool(BrainTraitService.can_place_more_plants(gm, pea_pd)["ok"])
	var auto_lily_ok := tray.try_place_selected(gm, Vector2i(3, 2)) and tray.free_lily_grants == 2 and tray.entries.size() == 2 and grid.get_cell(2, 3).has_carrier() and grid.get_cell(2, 3).is_occupied
	tray.free_lily_grants = 0
	tray.selected_index = 0
	var no_lily_fail_safe := (not tray.try_place_selected(gm, Vector2i(5, 2))) and tray.entries.size() == 2
	tray.selected_index = 0
	var ref_one := tray.recycle_selected(gm)
	var ref_all := tray.recycle_all(gm)
	await runner.call("_free_game", gm)

	_ok(runner,
		scenes.size() >= 10 and ch_ok and bool(fr_sum["repaired_mower"]) and int(th_sum["brain_cells"]) == 120
		and bool(mig_sum["granted_lily"]) and not bool(mig_dup["granted_lily"])
		and int(mig_sum["converted_pots"]) == 3 and conv_row2_lily == 3 and kept_row0_pot == 1
		and has_lily_card and is_equal_approx(pre_grace, 8.0) and is_equal_approx(post_grace, 18.0)
		and map_ok and preset_ok and picked_water and block_13 and allow_lily and allow_after_shovel
		and cap_blocked_no_consume and auto_lily_ok and no_lily_fail_safe and ref_one == 75 and ref_all == 38,
		"P4.3: 10生态迁移/5×9运河泳池/极简载具豁免/OCD宽限/搬迁托盘免费睡莲与75%回收",
		"sc=%d pots=%d gr=%.0f->%.0f map=%s ps=%s min=%s/%s/%s tray=%s/%s/%s r=%d+%d" % [
			scenes.size(), conv_row2_lily, pre_grace, post_grace, str(map_ok), str(preset_ok),
			str(block_13), str(allow_lily), str(allow_after_shovel), str(cap_blocked_no_consume), str(auto_lily_ok), str(no_lily_fail_safe), ref_one, ref_all])
