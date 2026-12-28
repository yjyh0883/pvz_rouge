extends RefCounted
class_name TacticianReworkSuite

## 战术大师大脑 A+ 重做（时域操盘手）自动化验收套件（TAC-1 ~ TAC-4）


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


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
		if gm.tactical_controller != null:
			gm.tactical_controller.reset_time_scale()
		gm.queue_free()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func _place_plant(gm: GameManager, dr: Node, pid: String, col: int, row: int) -> PlantBase:
	var ps := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	if ps == null:
		return null
	var p := ps.instantiate() as PlantBase
	p.setup(dr.call("get_plant", pid) as PlantData, 1, gm.grid_manager.get_terrain_at(row, col), 0)
	gm.add_child(p)
	gm.grid_manager.place_plant(p, row, col)
	return p


static func _spawn_zombie(gm: GameManager, dr: Node, zid: String, row: int, x_pos: float) -> ZombieBase:
	var zs := load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var z := zs.instantiate() as ZombieBase
	var zd := dr.call("get_zombie", zid) as ZombieData
	z.row = row
	z.position = Vector2(x_pos, gm.grid_manager.grid_to_world(row, 4).y)
	z.setup(zd)
	gm.add_child(z)
	return z


static func run(r: Node) -> void:
	print("\n---------- TAC. 战术大师 A+ 重做验收 ----------")
	await _test_tac1_stats_and_traits(r)
	await _test_tac2_swap_and_cross_oc(r)
	await _test_tac3_focus_armor_exec_blast(r)
	await _test_tac4_bt_speed_and_perfect_cmd(r)
	await _test_tac5_repeatable_bullet_time(r)
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_tac1_stats_and_traits(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "tactician", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9301)
	var base_stats := StatPipeline.get_total_stats()
	var base_ok := is_equal_approx(float(base_stats.get("damage_pct", 0.0)), 0.0) and is_equal_approx(float(base_stats.get("plant_hp_pct", 0.0)), -0.12)
	var base_cd_ok := is_equal_approx(BrainTraitService.get_glove_cd(rd), 5.0) and is_equal_approx(BrainTraitService.get_focus_cd(rd), 8.0)

	BrainLevelTraitService.apply_trait(rd, BrainLevelTraitService.get_trait("tactician", "tactician_t1"))
	var lv2_ok := is_equal_approx(BrainTraitService.get_glove_cd(rd), 4.0) and is_equal_approx(BrainTraitService.get_focus_cd(rd), 7.0)

	BrainLevelTraitService.apply_trait(rd, BrainLevelTraitService.get_trait("tactician", "tactician_t2"))
	var gm := await _spawn_gm(r)
	var p_c := _place_plant(gm, dr, "peashooter", 2, 2)
	var p_n := _place_plant(gm, dr, "peashooter", 2, 1)
	p_c.current_health = p_c.max_effective_health * 0.5
	var hp_before := p_c.current_health
	var n_hp_before := p_n.max_effective_health * 0.5
	p_n.current_health = n_hp_before
	TacticianCommandHelper.apply_cross_overclock(gm.brain_runtime, gm, p_c)
	var healed_c := p_c.current_health > hp_before + p_c.max_effective_health * 0.20
	var no_heal_n := is_equal_approx(p_n.current_health, n_hp_before)
	var dur_ok := (int(p_c.get_meta("oc_until_ms", 0)) - BattleClock.now_ms()) >= 5800
	await _free_gm(r, gm)

	BrainLevelTraitService.apply_trait(rd, BrainLevelTraitService.get_trait("tactician", "tactician_t3"))
	var lv5_stats := StatPipeline.get_total_stats()
	var lv5_ok := is_equal_approx(float(lv5_stats.get("plant_hp_pct", -1.0)), 0.0) and float(lv5_stats.get("crit_chance", 0.0)) >= 0.079
	_ok(r, base_ok and base_cd_ok and lv2_ok and healed_c and no_heal_n and dur_ok and lv5_ok,
		"TAC-1: 基础伤0/生命-12%、Lv2冷却4s/7s、Lv3中心回血25%且6s超频、Lv5解除生命惩罚",
		"base=%s cd=%s lv2=%s heal=%s no_nh=%s dur=%s lv5=%s" % [str(base_ok), str(base_cd_ok), str(lv2_ok), str(healed_c), str(no_heal_n), str(dur_ok), str(lv5_ok)])


static func _test_tac2_swap_and_cross_oc(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "tactician", ["peashooter", "wallnut", "lily_pad"], "day_frontyard", "normal", 9302)
	var gm := await _spawn_gm(r)
	var grid := gm.grid_manager
	grid.get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.WATER)
	var pad := _place_plant(gm, dr, "lily_pad", 1, 2)
	var pump := _place_plant(gm, dr, "pumpkin", 3, 2)
	var p_a := _place_plant(gm, dr, "peashooter", 1, 2)
	var p_b := _place_plant(gm, dr, "wallnut", 3, 2)
	var n_up := _place_plant(gm, dr, "peashooter", 3, 1)
	var n_orig := _place_plant(gm, dr, "peashooter", 1, 1)
	var tac := gm.tactical_controller
	tac.toggle_glove_mode()
	tac.handle_glove_click(Vector2i(1, 2))
	tac.handle_glove_click(Vector2i(3, 2))
	var swapped_ok := grid.get_cell(2, 3).current_plant == p_a and grid.get_cell(2, 1).current_plant == p_b
	var layers_ok := grid.get_cell(2, 1).carrier_plant == pad and grid.get_cell(2, 3).shell_plant == pump
	var center_oc := is_equal_approx(BrainTraitService.get_plant_local_mult(p_a, "attack_damage"), 1.25)
	var neigh_oc := is_equal_approx(BrainTraitService.get_plant_local_mult(n_up, "attack_damage"), 1.12)
	var no_second_cross := is_equal_approx(BrainTraitService.get_plant_local_mult(n_orig, "attack_damage"), 1.0)
	# 邻格超频不降级已有的中心超频
	TacticianCommandHelper.apply_cross_overclock(gm.brain_runtime, gm, n_up)
	var no_downgrade := is_equal_approx(BrainTraitService.get_plant_local_mult(p_a, "attack_damage"), 1.25)
	# 移除睡莲后，水陆不兼容拒绝交换
	grid.get_cell(2, 1).remove_carrier(); pad.queue_free()
	var bad_swap_rejected := not bool(GloveSwapHelper.can_swap_cells(grid, Vector2i(1, 2), Vector2i(3, 2), gm.environment_controller)["ok"])
	# 湿渔网束缚不可被拾取或交换
	var tether := ZombieCanalNetter._NetTetherNode.new()
	gm.add_child(tether)
	p_a.set_meta("canal_net_bound", true)
	p_a.set_meta("canal_net_tether_id", tether.get_instance_id())
	var net_blocked := not bool(GloveSwapHelper.can_pick_plant(p_a)["ok"])
	tether.queue_free()
	await _free_gm(r, gm)
	_ok(r, swapped_ok and layers_ok and center_oc and neigh_oc and no_second_cross and no_downgrade and bad_swap_rejected and net_blocked,
		"TAC-2: 双株主体互换保载具/南瓜壳、单点十字超频不降级、地形与渔网拦截",
		"sw=%s lay=%s c=%s n=%s no2=%s ndg=%s bad=%s net=%s" % [str(swapped_ok), str(layers_ok), str(center_oc), str(neigh_oc), str(no_second_cross), str(no_downgrade), str(bad_swap_rejected), str(net_blocked)])


static func _test_tac3_focus_armor_exec_blast(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "tactician", ["peashooter", "wallnut"], "day_frontyard", "normal", 9303)
	var gm := await _spawn_gm(r)
	var tac := gm.tactical_controller
	var bx := gm.grid_manager.grid_to_world(2, 5).x
	var bucket := _spawn_zombie(gm, dr, "bucket", 2, bx)
	tac.toggle_focus_mode()
	tac.place_focus_marker(bucket.position)
	var arm_before := bucket.current_armor_health
	bucket.take_damage(100.0, "normal")
	var armor_bonus_ok := is_equal_approx(arm_before - bucket.current_armor_health, 135.0)
	# 护甲未破时不斩杀，破甲后残血 <=10% 直接斩杀
	bucket.current_armor_health = 0.0; bucket.armor_broken = true
	bucket.current_health = bucket.zombie_data.max_health * 0.12
	var adj := _spawn_zombie(gm, dr, "basic", 2, bx + 45.0)
	var adj_hp0 := adj.current_health
	bucket.take_damage(bucket.zombie_data.max_health * 0.03, "normal")
	var exec_ok := not bucket.is_active
	# 死亡爆破伤害 = 80 + 5% total_max_hp (上限600) 且非递归
	var expected_blast := minf(600.0, 80.0 + ZombieAffix.get_effective_max_total_hp(bucket) * 0.05)
	var blast_ok := absf((adj_hp0 - adj.current_health) - expected_blast) < 2.0
	var refund_ok := tac.focus_cd >= 4.0 and tac.focus_cd < tac.focus_max_cd
	# 金色僵尸免疫斩杀
	var gold := _spawn_zombie(gm, dr, "basic", 1, bx)
	gold.is_golden = true; gold.current_armor_health = 0.0
	tac.focus_active = true; tac.focus_target_node = gold; tac.focus_timer = 6.0
	gold.current_health = gold.zombie_data.max_health * 0.05
	var gold_exec := TacticianCommandHelper.try_focus_execute(gold, "normal")
	# 词缀精英斩杀阈值 5%：8%不斩杀、4%斩杀
	var elite := _spawn_zombie(gm, dr, "basic", 1, bx + 40.0)
	elite.affix_id = "swift"; elite.current_armor_health = 0.0
	tac.focus_active = true; tac.focus_target_node = elite; tac.focus_timer = 6.0
	elite.current_health = elite.zombie_data.max_health * 0.08
	var elite_no_exec := not TacticianCommandHelper.try_focus_execute(elite, "normal")
	elite.current_health = elite.zombie_data.max_health * 0.04
	var elite_yes_exec := TacticianCommandHelper.try_focus_execute(elite, "normal")
	var saved_cd := tac.focus_cd
	await _free_gm(r, gm)
	_ok(r, armor_bonus_ok and exec_ok and blast_ok and refund_ok and not gold_exec and elite_no_exec and elite_yes_exec,
		"TAC-3: 集火破甲+35%、破甲后斩杀(普通10%/精英5%/豁免金色)、非递归死亡爆破与冷却返还保底4s",
		"arm=%s ex=%s bl=%s ref=%s g_ex=%s e8=%s e4=%s cd=%.2f" % [str(armor_bonus_ok), str(exec_ok), str(blast_ok), str(refund_ok), str(gold_exec), str(elite_no_exec), str(elite_yes_exec), saved_cd])


static func _test_tac4_bt_speed_and_perfect_cmd(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "tactician", ["peashooter", "sunflower", "spikeweed"], "day_frontyard", "normal", 9304)
	var gm := await _spawn_gm(r)
	var tac := gm.tactical_controller
	var spk := _place_plant(gm, dr, "spikeweed", 2, 2)
	var pm := _place_plant(gm, dr, "potato_mine", 3, 2) as PotatoMine
	var sf := _place_plant(gm, dr, "sunflower", 0, 2)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	tac.activate_or_toggle_bullet_time()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var tac_spd_ok := is_equal_approx(tac.get_plant_speed_mult(), 3.0)
	var anim_scaled := spk.anim_sprite != null and spk.anim_sprite.speed_scale > 2.5
	var sf_unscaled := sf.anim_sprite != null and sf.anim_sprite.speed_scale < 1.5
	var arm_before := pm.arm_timer
	pm._attack_process(0.1)
	var pm_fast := absf((arm_before - pm.arm_timer) - 0.3) < 0.02
	# 开启缓时不加指挥连携
	var no_bt_combo := TacticianCommandHelper.get_combo(gm.brain_runtime) == 0
	tac.activate_or_toggle_bullet_time()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var anim_restored := spk.anim_sprite != null and is_equal_approx(spk.anim_sprite.speed_scale, 1.0)
	# 攒满 5 格连携 -> 开启完美指挥：全速 3.3333x + 手套刷新
	tac.bt_cd = 0.0; tac.glove_cd = 4.5
	TacticianCommandHelper.add_combo(gm.brain_runtime, 5)
	var ready_ok := TacticianCommandHelper.is_perfect_ready(gm.brain_runtime)
	tac.activate_or_toggle_bullet_time()
	var perf_ok := TacticianCommandHelper.is_perfect_bt(gm.brain_runtime) and is_equal_approx(tac.get_plant_speed_mult(), 3.3333) and is_equal_approx(tac.glove_cd, 0.0) and TacticianCommandHelper.get_combo(gm.brain_runtime) == 0
	tac.activate_or_toggle_bullet_time()
	var clear_ok := not TacticianCommandHelper.is_perfect_bt(gm.brain_runtime)
	var arm_delta := arm_before - pm.arm_timer
	var pm_armed := pm.is_armed
	var spk_spd := spk.anim_sprite.speed_scale if spk and spk.anim_sprite else -1.0
	var pf_bt := TacticianCommandHelper.is_perfect_bt(gm.brain_runtime)
	var pf_combo := TacticianCommandHelper.get_combo(gm.brain_runtime)
	var pf_glove := tac.glove_cd
	var pf_mult := tac.get_plant_speed_mult()
	await _free_gm(r, gm)
	# 非战术大师保持 1.0x
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9305)
	var gm2 := await _spawn_gm(r)
	gm2.tactical_controller.activate_or_toggle_bullet_time()
	var ocd_spd_ok := is_equal_approx(gm2.tactical_controller.get_plant_speed_mult(), 1.0)
	await _free_gm(r, gm2)
	_ok(r, tac_spd_ok and anim_scaled and sf_unscaled and pm_fast and no_bt_combo and anim_restored and ready_ok and perf_ok and clear_ok and ocd_spd_ok,
		"TAC-4: 缓时3x加速战斗植物/不加速产阳、5格完美指挥刷新手套与全速压制、非战术大师保持1x",
		"spd=%s an=%s(%.2f) sf=%s pm=%s(d=%.3f,arm=%s) nc=%s rst=%s rdy=%s pf=%s(bt=%s,g=%.1f,c=%d,m=%.4f) cl=%s ocd=%s" % [str(tac_spd_ok), str(anim_scaled), spk_spd, str(sf_unscaled), str(pm_fast), arm_delta, str(pm_armed), str(no_bt_combo), str(anim_restored), str(ready_ok), str(perf_ok), str(pf_bt), pf_glove, pf_combo, pf_mult, str(clear_ok), str(ocd_spd_ok)])

static func _test_tac5_repeatable_bullet_time(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "tactician", ["peashooter", "sunflower"], "day_frontyard", "normal", 9306)
	var gm := await _spawn_gm(r)
	var tac := gm.tactical_controller
	var bar: TacticalHudBar = gm.hud.tactical_bar
	TacticianCommandHelper.add_combo(gm.brain_runtime, 2)
	var repeat_ok := true
	var cooled_ok := true
	var title_ok := true
	for i: int in range(8):
		bar._process(0.0)
		var title_l: Label = bar._slots["bt"]["title"] as Label
		title_ok = title_ok and title_l.text == "缓时"
		tac.activate_or_toggle_bullet_time()
		repeat_ok = repeat_ok and tac.bt_active and tac.bt_timer > 0.0
		tac._process((tac.bt_timer + 0.1) * maxf(0.05, Engine.time_scale))
		cooled_ok = cooled_ok and not tac.bt_active and tac.bt_cd > 0.0
		tac.activate_or_toggle_bullet_time()
		cooled_ok = cooled_ok and not tac.bt_active
		tac._process((tac.bt_cd + 0.1) * maxf(0.05, Engine.time_scale))
		cooled_ok = cooled_ok and is_zero_approx(tac.bt_cd)
	var combo_kept := TacticianCommandHelper.get_combo(gm.brain_runtime) == 2
	TacticianCommandHelper.add_combo(gm.brain_runtime, 3)
	bar._process(0.0)
	var perfect_title := (bar._slots["bt"]["title"] as Label).text == "完美!"
	tac.activate_or_toggle_bullet_time()
	var perfect_ok := TacticianCommandHelper.is_perfect_bt(gm.brain_runtime)
	await _free_gm(r, gm)
	_ok(r, repeat_ok and cooled_ok and title_ok and combo_kept and perfect_title and perfect_ok,
		"TAC-5: 缓时可重复8次且仅冷却限制，按钮无伪次数，5格完美指挥仍生效",
		"repeat=%s cd=%s title=%s combo=%s perfect_label=%s perfect=%s" % [repeat_ok, cooled_ok, title_ok, combo_kept, perfect_title, perfect_ok])
