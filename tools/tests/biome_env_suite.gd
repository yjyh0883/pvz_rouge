extends RefCounted

## 三大主题专属天气与节日（6 套机制）专项无头验收套件


static func run(r: Node) -> void:
	var dr := DataRegistry
	var th := dr.get_theme("day_frontyard") as ThemeData
	_test_benv1_gen_and_shop(r, dr, th)
	await _test_benv2_silk_miasma(r, dr)
	await _test_benv3_silk_loom(r, dr)
	await _test_benv4_bone_gale(r, dr)
	await _test_benv5_soul_lantern(r, dr)
	await _test_benv6_osmanthus_mist(r, dr)
	await _test_benv7_firecracker_fest(r, dr)


static func _test_benv1_gen_and_shop(r: Node, dr: Node, th: ThemeData) -> void:
	var rng := RandomNumberGenerator.new()
	var mutex_ok := true
	var base_ok := true
	var saw_f := {}
	var saw_w := {}
	var bad_base := ["thunderstorm", "hail", "blizzard", "heatwave"]
	for preset in ["pansidong_cavern", "baiguling_ridge", "chinese_garden"]:
		for sd in range(60):
			rng.seed = 31000 + sd * 17
			var n := MapNode.new(); n.col = 5; n.node_type = MapNode.NodeType.BATTLE
			n.set_meta(SeasonMapDirector.META_TERRAIN_PRESET, preset)
			MapEncounterBuilder.populate_node_blueprint(n, th, rng, "normal", 2)
			var fid := str(n.wave_mod.get("festival_id", ""))
			var pri := str(n.env_hazard.get("primary", ""))
			if fid != "" and BiomeEnvCatalog.is_biome_weather(pri):
				mutex_ok = false
			if fid != "":
				saw_f[fid] = true
				if pri in bad_base: base_ok = false
			elif BiomeEnvCatalog.is_biome_weather(pri):
				saw_w[pri] = true
	# 旅行中式园林第 3/6 轮必带 firecracker_fest
	var tr_fc_ok := true
	for rr in [3, 6]:
		RunData.run_seed = 40000 + rr
		TravelRunService.set_state(RunData, {"active": true, "round": rr, "scene_id": "chinese_garden"})
		var tn := TravelRoundDirector.build_round_node(RunData, dr)
		if str(tn.wave_mod.get("festival_id", "")) != "firecracker_fest": tr_fc_ok = false
	TravelRunService.set_state(RunData, {})
	# 前瞻标签与商店对策提权（含 blover 与 umbrella_leaf）
	var tag_ok := ("blover" in BiomeEnvCatalog.get_counter_plants("silk_miasma")) \
		and ("umbrella_leaf" in BiomeEnvCatalog.get_counter_plants("firecracker_fest")) \
		and BiomeEnvCatalog.get_counter_label("soul_lantern") != ""
	var n_root := MapNode.new(); n_root.node_type = MapNode.NodeType.START
	var n_cg := MapNode.new(); n_cg.node_type = MapNode.NodeType.BATTLE; n_cg.terrain_preset = "chinese_garden"
	n_cg.wave_mod = {"festival_id": "firecracker_fest"}
	n_root.connected_nodes.append(n_cg)
	var up := MapGenerator.get_upcoming_counter_tags(n_root, 3)
	tag_ok = tag_ok and ("firecracker_fest" in up)
	r.call("_ok", mutex_ok and base_ok and saw_f.size() == 3 and saw_w.size() == 3 and tr_fc_ok and tag_ok,
		"BENV-1: 明牌生成/天气节日互斥/温和底盘/旅行3和6轮必爆竹/6语义前瞻标签",
		"mx=%s base=%s f=%d/3 w=%d/3 tr=%s tag=%s" % [str(mutex_ok), str(base_ok), saw_f.size(), saw_w.size(), str(tr_fc_ok), str(tag_ok)])


static func _setup_gm(r: Node, preset: String, primary: String, fid: String = "", brain_id: String = "ocd") -> GameManager:
	RunData.start_brain_run(brain_id, ["sunflower", "peashooter", "wallnut", "torchwood", "plantern", "umbrella_leaf", "blover"], "day_frontyard", "normal", 5511)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null: return null
	gm.zombie_spawner.set_process(false)
	gm.grid_manager.apply_terrain_preset(preset, {})
	gm.environment_controller.force_transition_to(primary, "none", true)
	gm.biome_env.setup_for_battle(gm, null, {"festival_id": fid, "festival_flag_idx": 0}, {"primary": primary})
	return gm


static func _place(gm: GameManager, pid: String, row: int, col: int, slot_star: int = 1) -> PlantBase:
	var ps := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p := ps.instantiate() as PlantBase
	p.setup(DataRegistry.get_plant(pid), slot_star, row, col)
	gm.grid_manager.place_plant(p, row, col)
	gm.add_child(p)
	return p


static func _spawn_z(gm: GameManager, zid: String, row: int, col: int) -> ZombieBase:
	var ps := load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var z := ps.instantiate() as ZombieBase
	z.custom_speed_mult = 0.0
	z.setup(DataRegistry.get_zombie(zid))
	z.row = row
	z.position = gm.grid_manager.grid_to_world(row, col)
	gm.add_child(z)
	return z


static func _test_benv2_silk_miasma(r: Node, _dr: Node) -> void:
	var gm := await _setup_gm(r, "pansidong_cavern", "silk_miasma")
	if gm == null: r.call("_ok", false, "BENV-2: startup"); return
	var pea := _place(gm, "peashooter", 1, 2)
	var torch := _place(gm, "torchwood", 3, 2)
	var safe_p := _place(gm, "sunflower", 3, 3)
	var base_cd := pea.get_effective_stat("attack_cooldown")
	gm.biome_env.weather.silk_binds[Vector2i(2, 1)] = {"rem": 4.0, "max_dur": 4.0}
	var bound_cd := pea.get_effective_stat("attack_cooldown")
	var bind_ok := bound_cd > base_cd * 1.25
	gm.biome_env.weather.silk_binds.clear()
	gm.biome_env.weather.spawn_silk_binds(gm.grid_manager, 5)
	var torch_immune := not gm.biome_env.weather.is_cell_bound(safe_p.grid_pos) and not gm.biome_env.weather.is_cell_bound(torch.grid_pos)
	gm.biome_env.weather.silk_binds[Vector2i(2, 1)] = {"rem": 4.0, "max_dur": 4.0}
	var z := _spawn_z(gm, "bucket", 1, 2)
	var hp0 := z.current_health + z.current_armor_health
	var proj := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	proj.row = 1; proj.damage_type_override = "burn"
	var wp := gm.grid_manager.grid_to_world(1, 2)
	proj.position = wp + Vector2(20.0, 0.0)
	gm.add_child(proj)
	BiomeEnvCombatHooks.on_projectile_step(proj, wp + Vector2(-20.0, 0.0))
	var ignited_ok := not gm.biome_env.weather.is_cell_bound(Vector2i(2, 1)) \
		and (z.current_health + z.current_armor_health) < hp0 - 70.0 \
		and not proj.is_queued_for_deletion() \
		and BattleClock.now_ms() < int(gm.biome_env.weather.silk_burnout_until.get(Vector2i(2, 1), 0))
	gm.biome_env.weather.silk_binds[Vector2i(1, 0)] = {"rem": 4.0, "max_dur": 4.0}
	gm.environment_controller.set("_phase_timer", 20.0)
	BiomeEnvRuntime.on_blover_gust(gm.get_tree())
	var blover_ok := gm.biome_env.weather.silk_binds.is_empty() and is_equal_approx(float(gm.environment_controller.get("_phase_timer")), 10.0)
	await r.call("_free_game", gm)
	r.call("_ok", bind_ok and torch_immune and ignited_ok and blover_ok,
		"BENV-2: 悬丝毒瘴丝缚+30%/火炬3×3免绑/火弹穿格爆燃75伤不毁弹+6s燃尽/三叶草减半",
		"bind=%s torch=%s ign=%s blv=%s" % [str(bind_ok), str(torch_immune), str(ignited_ok), str(blover_ok)])


static func _test_benv3_silk_loom(r: Node, _dr: Node) -> void:
	var gm := await _setup_gm(r, "pansidong_cavern", "overcast", "silk_loom")
	if gm == null: r.call("_ok", false, "BENV-3: startup"); return
	gm.biome_env.festival.loom_rows = [1, 2]
	gm.biome_env.festival.activate(gm, false)
	var rows_adj := gm.biome_env.festival.loom_rows.size() == 2 and absi(gm.biome_env.festival.loom_rows[0] - gm.biome_env.festival.loom_rows[1]) == 1
	var nut := _place(gm, "wallnut", 1, 5)
	var pea := _place(gm, "peashooter", 1, 2)
	var pump := _place(gm, "pumpkin", 1, 2)
	var p_hp0 := pea.current_health; var sh_hp0 := pump.current_health
	nut.take_damage(100.0, null)
	var conduct_ok := pump.current_health < sh_hp0 and is_equal_approx(pea.current_health, p_hp0)
	var z := _spawn_z(gm, "cone", 1, 6)
	gm.biome_env.festival.ensure_silk_shield(z)
	var sh_ok := float(z.get_meta("_loom_silk_shield", 0.0)) >= 140.0
	var swapped := BiomeEnvCombatHooks.on_before_bite(z, nut)
	var swap_ok := swapped and z.row == 2 and bool(z.get_meta("_loom_swapped", false))
	var boss := _spawn_z(gm, "pansidong_queen", 1, 6); boss.is_boss = true
	gm.biome_env.festival.ensure_silk_shield(boss)
	var boss_no_swap := not BiomeEnvCombatHooks.on_before_bite(boss, nut) and boss.row == 1
	var z2 := _spawn_z(gm, "basic", 1, 7)
	gm.biome_env.festival.ensure_silk_shield(z2)
	var rem := BiomeEnvCombatHooks.modify_zombie_damage(z2, 200.0, "lob")
	var break_ok := float(z2.get_meta("_loom_silk_shield", 0.0)) == 0.0 and z2.is_stunned and rem > 0.0
	await r.call("_free_game", gm)
	r.call("_ok", rows_adj and conduct_ok and sh_ok and swap_ok and boss_no_swap and break_ok,
		"BENV-3: 百蛛织夜相邻金线/南瓜优先传导无环/丝盾换道/Boss免疫换道/破盾僵直易伤",
		"adj=%s cond=%s sh=%s sw=%s bns=%s brk=%s" % [str(rows_adj), str(conduct_ok), str(sh_ok), str(swap_ok), str(boss_no_swap), str(break_ok)])


static func _test_benv4_bone_gale(r: Node, _dr: Node) -> void:
	var gm := await _setup_gm(r, "baiguling_ridge", "bone_gale", "", "masochist")
	if gm == null: r.call("_ok", false, "BENV-4: startup"); return
	var spike := _place(gm, "spikeweed", 2, 7)
	var rear := _place(gm, "peashooter", 2, 4)
	var pump := _place(gm, "pumpkin", 2, 4)
	var sp_hp0 := spike.current_health; var rr_hp0 := rear.current_health; var pm_hp0 := pump.current_health
	gm.biome_env.weather.apply_bone_gale_tick(gm.grid_manager)
	var shield_order_ok := is_equal_approx(spike.current_health, sp_hp0) and is_equal_approx(rear.current_health, rr_hp0) and pump.current_health < pm_hp0
	pump.current_health = 2.0
	pump.take_biome_wind_damage(999.0)
	var clamp_ok := is_equal_approx(pump.current_health, 1.0) and pump.is_active
	var br := gm.brain_runtime
	var acc0 := float(br.get("maso_dmg_acc"))
	pump.current_health = 200.0
	pump.take_biome_wind_damage(50.0)
	var icd_ok := is_equal_approx(float(br.get("maso_dmg_acc")), acc0)
	await r.call("_free_game", gm)
	r.call("_ok", shield_order_ok and clamp_ok and icd_ok,
		"BENV-4: 蚀骨阴风地刺不挡风/南瓜优先承蚀/最低锁1HP不致死/铁头硬汉风蚀5sICD",
		"ord=%s clmp=%s icd=%s" % [str(shield_order_ok), str(clamp_ok), str(icd_ok)])


static func _test_benv5_soul_lantern(r: Node, _dr: Node) -> void:
	var gm := await _setup_gm(r, "baiguling_ridge", "overcast", "soul_lantern")
	if gm == null: r.call("_ok", false, "BENV-5: startup"); return
	gm.biome_env.festival.activate(gm, false)
	var z := _spawn_z(gm, "basic", 1, 6)
	var sun0 := gm.current_sun
	gm.biome_env.festival.souls.append({"pos": Vector2(600.0, 300.0), "row": 1, "rem": 6.0})
	var not_sun_grp := true
	for sn in gm.get_tree().get_nodes_in_group("sun"):
		if sn is Node and typeof(gm.biome_env.festival.souls[0]) == TYPE_DICTIONARY and str(sn.name).begins_with("Soul"):
			not_sun_grp = false
	gm.biome_env.festival.handle_pointer_hover(Vector2(605.0, 300.0), gm.biome_env, gm)
	var hover_ok := gm.current_sun == sun0 + 15 and gm.biome_env.festival.purified_total == 1
	var lan := _place(gm, "plantern", 2, 3)
	var pea := _place(gm, "peashooter", 2, 4)
	gm.biome_env.festival.souls.append({"pos": lan.position + Vector2(60.0, 0.0), "row": 2, "rem": 6.0})
	gm.biome_env.festival.tick(gm.biome_env, gm, gm.grid_manager, 0.1)
	var illum_ok := gm.current_sun == sun0 + 35 and int(pea.get_meta("_soul_aura_stacks", 0)) == 1
	gm.biome_env.festival.souls.append({"pos": Vector2(900.0, 180.0), "row": 0, "rem": 6.0})
	gm.biome_env.festival.handle_pointer_hover(Vector2(900.0, 180.0), gm.biome_env, gm)
	var bell_ok := gm.biome_env.festival.bell_stage == 1 and z.is_stunned and gm.biome_env.festival.bell_icd > 0.0
	var bi := BiomeEnvRuntime.get_banner_info(gm)
	var ui_ok := bool(bi.get("visible", false)) and "魂火" in str(bi.get("text", ""))
	await r.call("_free_game", gm)
	r.call("_ok", not_sun_grp and hover_ok and illum_ok and bell_ok and ui_ok,
		"BENV-5: 盂兰焚灯魂火隔离/滑过+15☀/路灯吸魂+20☀灵光/累计3团钟响ICD/横幅",
		"iso=%s hov=%s ill=%s bell=%s ui=%s" % [str(not_sun_grp), str(hover_ok), str(illum_ok), str(bell_ok), str(ui_ok)])


static func _test_benv6_osmanthus_mist(r: Node, _dr: Node) -> void:
	var gm := await _setup_gm(r, "chinese_garden", "osmanthus_mist")
	if gm == null: r.call("_ok", false, "BENV-6: startup"); return
	var wind_ok := is_equal_approx(gm.environment_controller.get_projectile_wind_mult(false), 0.85) \
		and is_equal_approx(gm.environment_controller.get_zombie_speed_mult(), 1.0)
	var melon := _place(gm, "melon_pult", 1, 2)
	var cd_m := BiomeEnvCombatHooks.get_plant_stat_mult(melon, "attack_cooldown")
	var stat_ok := cd_m < 0.90
	var tj := _spawn_z(gm, "garden_taiji", 1, 6)
	var share_ok := is_equal_approx(BiomeEnvCombatHooks.get_taiji_share_ratio(tj), 0.42)
	var gl := _spawn_z(gm, "garden_lantern", 2, 6)
	gm.biome_env.call("_sync_zombies", "osmanthus_mist")
	var gl_ok := gl.speed_factors.get_product() < 0.90 and is_equal_approx(BiomeEnvCombatHooks.get_zombie_slow_mult(gl), 1.20)
	await r.call("_free_game", gm)
	r.call("_ok", wind_ok and stat_ok and share_ok and gl_ok,
		"BENV-6: 烟雨桂岚wind0.60精确0.85弹速/抛投+14%/太极0.42/青铜斗笠-15%速+易缓",
		"wind=%s stat=%s tj=%s gl=%s" % [str(wind_ok), str(stat_ok), str(share_ok), str(gl_ok)])


static func _test_benv7_firecracker_fest(r: Node, _dr: Node) -> void:
	var gm := await _setup_gm(r, "chinese_garden", "clear", "firecracker_fest")
	if gm == null: r.call("_ok", false, "BENV-7: startup"); return
	gm.biome_env.festival.activate(gm, false)
	var back_pea := _place(gm, "peashooter", 1, 1)
	var front_pea := _place(gm, "peashooter", 1, 6)
	var nut := _place(gm, "wallnut", 1, 7)
	var z_fb := _spawn_z(gm, "garden_fire_breather", 1, 6)
	var z_boss := _spawn_z(gm, "baiguling_lord", 2, 6); z_boss.is_boss = true
	var fb_pos := z_fb.position
	BiomeFestivalFx.detonate_cracker(gm.biome_env, gm.grid_manager, Vector2i(6, 1), fb_pos)
	var oil_ok := bool((z_fb.get("trait_state") as Dictionary).get("oil_detonated", false)) or float((z_fb.get("trait_state") as Dictionary).get("oil_panic_t", 0.0)) > 0.0
	var startle_ok := BiomeEnvCombatHooks.is_plant_startled(front_pea) and not BiomeEnvCombatHooks.is_plant_startled(nut) and not BiomeEnvCombatHooks.is_plant_startled(back_pea)
	for row_i in range(5): _place(gm, "sunflower", row_i, 0)
	for _vi in range(20): BiomeFestivalFx.grant_red_packets(gm.biome_env.festival, gm.biome_env, gm.grid_manager)
	var rp_gold := gm.biome_env.festival.red_packet_gold
	var cap_ok := rp_gold <= BiomeFestivalFx.MAX_RED_PACKET_GOLD
	var gold_m_ok := is_equal_approx(BiomeEnvCatalog.get_battle_gold_mult({"festival_id": "firecracker_fest"}), 1.15)
	await r.call("_free_game", gm)
	r.call("_ok", oil_ok and startle_ok and cap_ok and gold_m_ok,
		"BENV-7: 爆竹迎春引爆油葫芦/局部3×3惊颤后排安全/红包硬封顶40G/战后金币+15%",
		"oil=%s st=%s cap=%d gm=%s" % [str(oil_ok), str(startle_ok), rp_gold, str(gold_m_ok)])
