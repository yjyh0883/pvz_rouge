extends RefCounted

## 舞王 vs 迪斯科舞王差异化 + Boss 池精简（10 → 8）专项测试套件（DISCO-1..DISCO-6）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func _spawn_gm(r: Node) -> GameManager:
	var ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var gm: GameManager = ps.instantiate() as GameManager
	r.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	if gm.zombie_spawner != null:
		gm.zombie_spawner.wave_active = false
		gm.zombie_spawner.is_spawning = false
	return gm


static func _spawn_zombie(gm: Node, zid: String, row: int, x: float, custom_speed: float = 0.0) -> ZombieBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.custom_speed_mult = custom_speed
	zb.row = row
	zb.position = Vector2(x, GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
	zb.setup(zd)
	gm.add_child(zb)
	return zb


static func _spawn_plant(gm: Node, pid: String, row: int, col: int) -> PlantBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var ps: PackedScene = load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p: PlantBase = ps.instantiate() as PlantBase
	var cell: Cell = gm.grid_manager.get_cell(row, col)
	p.setup(pd, 1, cell.terrain_type if cell != null else 0, 0)
	gm.grid_manager.place_plant(p, row, col)
	gm.add_child(p)
	return p


static func _cleanup_gm(r: Node, gm: Node) -> void:
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n---------- DISCO. 舞王 vs 迪斯科舞王差异化与 Boss 池精简 ----------")
	_test_disco_1_stats(r)
	_test_disco_2_spawn_window_and_caps(r)
	_test_disco_3_boss_pool_and_elite_troupe(r)
	await _test_disco_4_groove_and_flash(r)
	await _test_disco_5_interrupt_and_blackout(r)
	await _test_disco_6_classic_dancing_and_hints(r)


static func _test_disco_1_stats(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var dd: ZombieData = dr.call("get_zombie", "disco_dancing") as ZombieData
	var db: ZombieData = dr.call("get_zombie", "disco_backup_dancer") as ZombieData
	var dj: ZombieData = dr.call("get_zombie", "dancing") as ZombieData
	var jb: ZombieData = dr.call("get_zombie", "backup_dancer") as ZombieData
	var ok_dd: bool = dd != null and is_equal_approx(dd.max_health, 1500.0) and is_equal_approx(dd.speed, 16.0) \
		and is_equal_approx(dd.attack_damage, 55.0) and dd.threat_cost == 100 and dd.brain_drop == 75 and dd.trait_id == "disco_groove"
	var ok_db: bool = db != null and is_equal_approx(db.max_health, 350.0) and is_equal_approx(db.speed, 20.0) \
		and db.threat_cost == 15 and db.brain_drop == 18 and db.trait_id == "disco_backup"
	var ok_dj: bool = dj != null and is_equal_approx(dj.max_health, 340.0) and dj.threat_cost == 50 and dj.trait_id == "dance_summon"
	var ok_jb: bool = jb != null and is_equal_approx(jb.max_health, 200.0) and jb.threat_cost == 10
	_ok(r, ok_dd and ok_db and ok_dj and ok_jb, "DISCO-1: 迪斯科舞王(1500HP/100威胁/disco_groove)与伴舞(350HP/disco_backup)数值差异达标",
		"dd=%s db=%s dj=%s jb=%s" % [str(ok_dd), str(ok_db), str(ok_dj), str(ok_jb)])


static func _test_disco_2_spawn_window_and_caps(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var dd: ZombieData = dr.call("get_zombie", "disco_dancing") as ZombieData
	var legal_ok: bool = (
		not EncounterSquadCatalog._is_zombie_legal(dd, 1, 5, "day", false)
		and not EncounterSquadCatalog._is_zombie_legal(dd, 2, 3, "day", false)
		and EncounterSquadCatalog._is_zombie_legal(dd, 2, 4, "day", false)
		and EncounterSquadCatalog._is_zombie_legal(dd, 3, 1, "day", false)
	)
	var cap_ok: bool = (
		EncounterSquadCatalog.get_zombie_level_cap("disco_dancing", 1, false) == 0
		and EncounterSquadCatalog.get_zombie_level_cap("disco_dancing", 2, false) == 1
		and EncounterSquadCatalog.get_zombie_level_cap("disco_dancing", 2, true) == 2
		and EncounterSquadCatalog.get_zombie_level_cap("disco_dancing", 3, false) == 3
		and EncounterSquadCatalog.get_zombie_level_cap("disco_dancing", 3, true) == 4
		and EncounterSquadCatalog.get_zombie_level_cap("disco_dancing", 2, false) == EncounterSquadCatalog.get_zombie_level_cap("gargantuar", 2, false)
	)
	var classic_ok: bool = (
		ClassicRosterPlanner.get_base_threat_cost("disco_dancing") == 100
		and ClassicRosterPlanner.get_base_threat_cost("disco_backup_dancer") == 15
		and ClassicRosterPlanner.get_classic_level_cap("disco_dancing", 1, 5, true, false) == 0
		and ClassicRosterPlanner.get_classic_level_cap("disco_dancing", 2, 3, true, false) == 0
		and ClassicRosterPlanner.get_classic_level_cap("disco_dancing", 2, 4, false, false) == 1
		and ClassicRosterPlanner.get_classic_level_cap("disco_dancing", 2, 4, true, false) == 2
		and ClassicRosterPlanner.get_classic_level_cap("disco_dancing", 3, 6, true, false) == 3
	)
	var sq_ok: bool = true
	for sq_v in SquadPoolExtended.EXTENDED_SQUADS:
		var sq: Dictionary = sq_v as Dictionary
		if str(sq.get("id", "")) == "carnival_chaos":
			sq_ok = int(sq.get("min_act", 0)) == 2 and int(sq.get("min_col", 0)) == 4
	_ok(r, legal_ok and cap_ok and classic_ok and sq_ok, "DISCO-2: 迪斯科舞王出怪窗口/单关上限/经典预算与狂欢魔匣均 1:1 对齐巨人僵尸",
		"legal=%s cap=%s cls=%s sq=%s" % [str(legal_ok), str(cap_ok), str(classic_ok), str(sq_ok)])


static func _test_disco_3_boss_pool_and_elite_troupe(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var boss_ok: bool = (
		BossRosterCatalog.get_bosses_for_act(1).size() == 1
		and BossRosterCatalog.get_bosses_for_act(2).size() == 1
		and BossRosterCatalog.get_bosses_for_act(3).size() == 2
		and BossRosterCatalog.get_boss_by_id("a1_disco_duke").is_empty()
		and BossRosterCatalog.get_boss_by_id("a3_dancing_duke").is_empty()
	)
	var roll_early_safe: bool = true
	var saw_disco_late: bool = false
	var rng := RunRngService.derive_rng(2026, "disco_elite_roll")
	for _i in range(40):
		var e1 := BossRosterCatalog.roll_elite_variant(rng, 1, 5)
		var e2 := BossRosterCatalog.roll_elite_variant(rng, 2, 3)
		if str(e1.get("id", "")) == "el_disco_troupe" or str(e2.get("id", "")) == "el_disco_troupe":
			roll_early_safe = false
		var e3 := BossRosterCatalog.roll_elite_variant(rng, 2, 4)
		if str(e3.get("id", "")) == "el_disco_troupe":
			saw_disco_late = true
	var ev := {"id": "el_disco_troupe", "extra": "disco_troupe", "affix": ""}
	var n_early := MapNode.new()
	n_early.act_index = 2; n_early.col = 3; n_early.node_type = MapNode.NodeType.ELITE; n_early.sub_waves = 6
	BossRosterCatalog.append_elite_entries(n_early, 2, ev)
	var early_fb_ok: bool = true
	for e in n_early.spawn_entries:
		if str((e as Dictionary).get("id", "")) == "disco_dancing":
			early_fb_ok = false
	var n_late := MapNode.new()
	n_late.act_index = 2; n_late.col = 5; n_late.node_type = MapNode.NodeType.ELITE; n_late.sub_waves = 6
	n_late.wave_mod = {"rank_difficulty": "normal"}
	BossRosterCatalog.append_elite_entries(n_late, 2, ev)
	SpawnBudgetGuard.apply(n_late, dr, 900, RunRngService.derive_rng(77, "disco_guard"), 0)
	var has_cap: bool = false
	var has_db: bool = false
	for e in n_late.spawn_entries:
		var d: Dictionary = e as Dictionary
		if str(d.get("id", "")) == "disco_dancing" and bool(d.get("elite_captain", false)):
			has_cap = true
		elif str(d.get("id", "")) == "disco_backup_dancer":
			has_db = true
	_ok(r, boss_ok and roll_early_safe and saw_disco_late and early_fb_ok and has_cap and has_db,
		"DISCO-3: Boss池精简为2/3/3且el_disco_troupe仅在Act2 col>=4+出现并通过预算守卫",
		"boss=%s early=%s saw=%s fb=%s cap=%s db=%s" % [str(boss_ok), str(roll_early_safe), str(saw_disco_late), str(early_fb_ok), str(has_cap), str(has_db)])


static func _test_disco_4_groove_and_flash(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9401)
	var gm: GameManager = await _spawn_gm(r)
	var z_dd: ZombieBase = _spawn_zombie(gm, "disco_dancing", 2, 760.0, 0.0)
	var p_near: PlantBase = _spawn_plant(gm, "peashooter", 2, 5)
	p_near.position = z_dd.position + Vector2(-80.0, 0.0)
	p_near.attack_timer = 0.2
	await r.get_tree().process_frame

	var spawned: Array[ZombieBase] = ZombieDiscoTraits.spawn_disco_dancers(z_dd)
	var no_behind: bool = true
	for d in spawned:
		if d.position.x > z_dd.position.x + 1.0:
			no_behind = false
	var wing_ok: bool = spawned.size() == 3 and no_behind
	var extra_try: Array[ZombieBase] = ZombieDiscoTraits.spawn_disco_dancers(z_dd)
	var cap3_ok: bool = extra_try.is_empty()

	var t0: float = p_near.attack_timer
	var hit1: int = ZombieDiscoTraits.trigger_disco_flash(z_dd, ZombieDiscoTraits.FLASH_RADIUS, ZombieDiscoTraits.FLASH_DELAY, gm.grid_manager)
	var d1: float = p_near.attack_timer - t0
	var hit_icd: int = ZombieDiscoTraits.trigger_disco_flash(z_dd, ZombieDiscoTraits.FLASH_RADIUS, ZombieDiscoTraits.FLASH_DELAY, gm.grid_manager)
	p_near.remove_meta("_disco_delay_icd_ms")
	var items_arr: Array = rd.get("owned_items") as Array
	items_arr.append("anchor_amulet")
	var t1: float = p_near.attack_timer
	ZombieDiscoTraits.trigger_disco_flash(z_dd, ZombieDiscoTraits.FLASH_RADIUS, ZombieDiscoTraits.FLASH_DELAY, gm.grid_manager)
	var d_anchor: float = p_near.attack_timer - t1
	items_arr.erase("anchor_amulet")
	var flash_ok: bool = hit1 == 1 and hit_icd == 0 and is_equal_approx(d1, 0.85) and is_equal_approx(d_anchor, 0.425)

	var d0: ZombieBase = spawned[0]
	var ally: ZombieBase = _spawn_zombie(gm, "basic", 2, 740.0, 0.0)
	d0.current_health = 100.0
	ally.current_health = 100.0
	ZombieDiscoTraits.trigger_groove_pulse(z_dd)
	var sf1: float = d0.speed_factors.get_product()
	var hp_d0: float = d0.current_health
	var hp_ally: float = ally.current_health
	ZombieDiscoTraits.trigger_groove_pulse(z_dd)
	var sf2: float = d0.speed_factors.get_product()
	var groove_ok: bool = is_equal_approx(sf1, 1.20) and is_equal_approx(sf2, 1.20) \
		and is_equal_approx(hp_d0, 142.0) and is_equal_approx(hp_ally, 100.0 + ally.zombie_data.max_health * 0.06)
	await _cleanup_gm(r, gm)
	_ok(r, wing_ok and cap3_ok and flash_ok and groove_ok,
		"DISCO-4: 三翼召3无后刷、闪光滞攻+锚饰减半+3s ICD、舞池节拍非叠加提速与差异回血",
		"wing=%s cap3=%s flash=%s groove=%s (d1=%.3f da=%.3f)" % [str(wing_ok), str(cap3_ok), str(flash_ok), str(groove_ok), d1, d_anchor])


static func _test_disco_5_interrupt_and_blackout(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9402)
	var gm: GameManager = await _spawn_gm(r)
	var z_dd: ZombieBase = _spawn_zombie(gm, "disco_dancing", 2, 760.0, 0.0)
	z_dd.trait_state["summoning"] = true
	z_dd.trait_state["summon_anim_timer"] = 0.5
	z_dd.trait_state["summon_cd"] = 1.0
	var cancelled: bool = ZombieControlHelper.interrupt_zombie_action(z_dd)
	var int_ok: bool = cancelled and not bool(z_dd.trait_state.get("summoning", true)) and float(z_dd.trait_state.get("summon_cd", 0.0)) >= 5.0

	var spawned: Array[ZombieBase] = ZombieDiscoTraits.spawn_disco_dancers(z_dd)
	var d0: ZombieBase = spawned[0]
	var p_near: PlantBase = _spawn_plant(gm, "peashooter", 2, 5)
	p_near.position = d0.position + Vector2(-40.0, 0.0)
	p_near.attack_timer = 0.2
	ZombieDiscoTraits.on_death(z_dd, gm.grid_manager)
	var blackout_ok: bool = d0.is_stunned and d0.is_slowed and is_equal_approx(d0.slow_amount, 0.25)

	var t0: float = p_near.attack_timer
	ZombieDiscoTraits.on_death(d0, gm.grid_manager)
	var d_bak1: float = p_near.attack_timer - t0
	var t1: float = p_near.attack_timer
	ZombieDiscoTraits.on_death(d0, gm.grid_manager)
	var d_bak2: float = p_near.attack_timer - t1
	var bak_ok: bool = is_equal_approx(d_bak1, 0.35) and is_zero_approx(d_bak2)
	await _cleanup_gm(r, gm)
	_ok(r, int_ok and blackout_ok and bak_ok,
		"DISCO-5: 迪斯科开台可被打断、领队阵亡触发断电冷场控伴舞、伴舞亡语小闪光遵守3s ICD",
		"int=%s blk=%s bak=%s (%.2f/%.2f)" % [str(int_ok), str(blackout_ok), str(bak_ok), d_bak1, d_bak2])


static func _test_disco_6_classic_dancing_and_hints(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9403)
	var gm: GameManager = await _spawn_gm(r)
	gm.environment_controller.time_of_day = "day"
	var z_day: ZombieBase = _spawn_zombie(gm, "dancing", 2, 760.0, 0.0)
	var cd_day: float = float(z_day.trait_state.get("summon_cd", 0.0))
	gm.environment_controller.time_of_day = "night"
	var z_night: ZombieBase = _spawn_zombie(gm, "dancing", 2, 820.0, 0.0)
	var cd_night: float = float(z_night.trait_state.get("summon_cd", 0.0))
	ZombieSpecialTraits._spawn_backup_dancers(z_night)
	var sync_ok: bool = is_equal_approx(z_night.speed_factors.get_product(), 1.25)
	var hints_ok: bool = (
		DeckAdvisor.get_weakness_hint("dancing") != DeckAdvisor.get_weakness_hint("disco_dancing")
		and DeckAdvisor.get_weakness_hint("backup_dancer") != DeckAdvisor.get_weakness_hint("disco_backup_dancer")
		and MapEncounterTextHelper.get_zombie_trait_label("dancing", false) != MapEncounterTextHelper.get_zombie_trait_label("disco_dancing", false)
		and str(LeftHintToast.ZOMBIE_TIPS["dancing"]["body"]) != str(LeftHintToast.ZOMBIE_TIPS["disco_dancing"]["body"])
	)
	await _cleanup_gm(r, gm)
	_ok(r, is_equal_approx(cd_day, 2.4) and is_equal_approx(cd_night, 1.8) and sync_ok and hints_ok,
		"DISCO-6: 经典舞王暗夜提前起舞(1.8s vs 2.4s)、合舞+25%提速与全端文案区分",
		"day=%.1f night=%.1f sync=%s hints=%s" % [cd_day, cd_night, str(sync_ok), str(hints_ok)])
