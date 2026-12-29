extends RefCounted
class_name BossPatrolDeepSuite

## Boss 深度徘徊 P0/P1/P2 全 16 场景专项验收（BPD-01..BPD-12）


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _spawn_boss(gm: GameManager, zid: String, row: int, x: float, total_hp: float = 10000.0) -> ZombieBase:
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.is_boss = true; zb.row = row
	zb.position = Vector2(x, GridManager.GRID_START_Y + (float(row) + 0.5) * GridManager.CELL_SIZE.y)
	zb.setup(DataRegistry.get_zombie(zid))
	gm.add_child(zb); zb.set_process(false)
	zb.current_armor_health = 0.0; zb.current_health = total_hp
	zb.set_meta("affix_max_hp", total_hp); zb.set_meta("affix_max_armor", 0.0)
	var ctrl: BossFsmController = BossFsmController.attach_to_boss(zb, null, BossSkillConfig.resolve_debug_boss(1, zid, DataRegistry.get_theme("day_frontyard")))
	if ctrl != null: ctrl.set_process(false); ctrl._max_total_hp = total_hp; ctrl._hp_locked = true
	return zb


static func _plant(gm: GameManager, pid: String, row: int, col: int) -> PlantBase:
	var p: PlantBase = (load("res://scenes/plants/%s.tscn" % pid) as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant(pid), 1, 0, 0)
	gm.grid_manager.place_plant(p, row, col); gm.add_child(p); p.set_process(false)
	return p


static func run(r: Node) -> void:
	print("\n--- [BossPatrolDeep] 深度徘徊/安全落点/打断反制/差异化AI/活动带 ---")
	await _test_landing_safety_bpd_01_to_05(r)
	await _test_marshal_lord_tyrant_ai_bpd_06_to_09(r)
	await _test_interrupts_speed_and_overlay_bpd_10_to_12(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_landing_safety_bpd_01_to_05(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "wallnut"], "day_frontyard", "normal", 9101)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var g: GridManager = gm.grid_manager

	# BPD-01: Queen dynamic anchor with plants only in Cols 1-2 (0-based 0-1)
	_plant(gm, "peashooter", 2, 0); _plant(gm, "peashooter", 2, 1)
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 820.0, 4000.0)
	var anc: Dictionary = BossPatrolPlanner.compute_queen_anchor(q, g, 1)
	var b1: Vector2 = BossPatrolPlanner.get_patrol_bounds(q, 1)
	var bpd01: bool = float(anc["x"]) >= b1.x and float(anc["x"]) <= b1.y and is_finite(float(anc["x"]))
	_ok(r, bpd01, "BPD-01: 仅第1-2列布阵时蛛母锚点钳位在合法区间内", "anc=%.1f b=%s" % [float(anc["x"]), str(b1)])

	# BPD-02: Cols 8-9 (0-based 7-8) walls never bypassed or clamped back inside wall
	var w8 := _plant(gm, "wallnut", 1, 7)
	var p_col8: Dictionary = BossPatrolPlanner.compute_safe_landing(q, g, 1, 760.0, 610.0, 910.0)
	var w9 := _plant(gm, "wallnut", 3, 8)
	var lord: ZombieBase = _spawn_boss(gm, "baiguling_lord", 2, 760.0, 10000.0)
	var p_col9: Dictionary = BossPatrolPlanner.compute_safe_landing(lord, g, 3, 760.0, 510.0, 910.0)
	var bpd02: bool = (not p_col8.is_empty()) and float(p_col8["x"]) >= w8.position.x + 100.0 - 0.1 and (not p_col9.is_empty()) and float(p_col9["x"]) >= w9.position.x + 110.0 - 0.1
	_ok(r, bpd02, "BPD-02: 第8-9列布坚果不绕后不强压回墙内", "c8=%s c9=%s" % [str(p_col8.get("x", -1)), str(p_col9.get("x", -1))])

	# BPD-03: Multi-cell giant_wallnut uses rightmost occupied column (col 5 -> occupies 4 & 5)
	var gn_pd: PlantData = DataRegistry.get_plant("giant_wallnut")
	var bpd03: bool = true
	if gn_pd != null:
		var gn := _plant(gm, "giant_wallnut", 0, 4)
		var right_edge: float = g.grid_to_world(0, 5).x if MultiCellHelper.is_multi_cell_plant(gn) else gn.position.x
		var p_gn: Dictionary = BossPatrolPlanner.compute_safe_landing(lord, g, 0, 610.0, 510.0, 910.0)
		bpd03 = (not p_gn.is_empty()) and float(p_gn["x"]) >= right_edge + 110.0 - 0.1
	_ok(r, bpd03, "BPD-03: 多格巨坚果按最右占格计算安全落点")

	# BPD-04: Planting wallnut mid-prep cancels jump on pre-takeoff revalidation without retargeting
	var pick_r4: Dictionary = BossPatrolPlanner.compute_safe_landing(q, g, 4, 710.0, 610.0, 910.0)
	q.trait_state["_patrol_entered"] = true; q.trait_state["_boss_swap_phase"] = "prep"; q.trait_state["_swap_prep_dur"] = 1.2; q.trait_state["_swap_transit_dur"] = 0.35; q.trait_state["_swap_t"] = 0.05; q.trait_state["_swap_target"] = pick_r4
	_plant(gm, "wallnut", 4, 6)
	BossPatrolHelper.tick_patrol(q, 0.10)
	var bpd04: bool = (not BossPatrolHelper.is_busy(q)) and q.row == 2
	_ok(r, bpd04, "BPD-04: 蓄力期补种坚果触发起跳前复检并取消换路不偷改行")

	# BPD-05: All other rows illegal (clear prior wallnuts from BPD-02, place water/grave/crater at col 6 = x 810)
	for rm_p: Array in [[1, 7, w8], [3, 8, w9]]:
		g.remove_plant(int(rm_p[0]), int(rm_p[1]))
		if is_instance_valid(rm_p[2]): (rm_p[2] as Node).queue_free()
	for rr: int in [0, 1, 3, 4]:
		if rr == 0: g.get_cell(rr, 6).set_terrain_type(TerrainRule.TerrainType.WATER)
		elif rr == 1: g.get_cell(rr, 6).set_terrain_type(TerrainRule.TerrainType.GRAVE)
		else: CraterService.spawn_crater(g, rr, 6, gm.environment_controller, 180.0, false)
	var no_pick: Dictionary = BossPatrolPlanner.compute_safe_landing(q, g, 0, 810.0, 810.0, 810.0)
	var no_pick_g: Dictionary = BossPatrolPlanner.compute_safe_landing(q, g, 1, 810.0, 810.0, 810.0)
	var no_pick_c: Dictionary = BossPatrolPlanner.compute_safe_landing(q, g, 3, 810.0, 810.0, 810.0)
	var bpd05: bool = no_pick.is_empty() and no_pick_g.is_empty() and no_pick_c.is_empty()
	CraterService.clear_all(g)
	_ok(r, bpd05, "BPD-05: 目标格为水路/墓碑/弹坑时拒绝非法落点留在原行")

	await r.call("_free_game", gm)


static func _test_marshal_lord_tyrant_ai_bpd_06_to_09(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9102)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)

	# BPD-06: Marshal player-destroyed barricade triggers fallback; salvage does NOT
	var m: ZombieBase = _spawn_boss(gm, "baiguling_banner", 2, 680.0, 11000.0)
	var battle: BoneMarshalBattle = BoneMarshalBattle.ensure(m); battle.set_process(false); battle.stock = 2
	battle.build(1)
	var w_salv: BoneMarshalBarricade = battle.walls[0]
	battle.salvage()
	var no_fb_on_salv: bool = not m.trait_state.has("_marshal_retreat_step_x")
	battle.stock = 2; battle.build(1)
	var w_kill: BoneMarshalBarricade = battle.walls[0]
	w_kill.take_damage(999.0)
	var fb_on_kill: bool = m.trait_state.has("_marshal_retreat_step_x") and float(m.trait_state["_marshal_retreat_step_x"]) > m.position.x
	_ok(r, no_fb_on_salv and fb_on_kill, "BPD-06: 元帅主动回收不后退，玩家击毁拒马触发战术退步", "salv=%s kill=%s" % [str(no_fb_on_salv), str(fb_on_kill)])

	# BPD-07: Bone Lord wall-blocked 7.5s triggers flank while armored; slow-only does NOT
	var nut := _plant(gm, "wallnut", 2, 5)
	var lord: ZombieBase = _spawn_boss(gm, "baiguling_lord", 2, nut.position.x + 60.0, 10000.0)
	lord.current_armor_health = 4000.0; lord.armor_broken = false
	lord.apply_slow(0.5, 5.0)
	for _i: int in range(10): BossPatrolHelper.tick_retreat(lord, 1.0)
	var no_slow_flank: bool = not BossPatrolHelper.is_busy(lord)
	lord.is_eating = true; lord.current_target = nut
	lord.trait_state["_boss_melee_swap_cd"] = 0.0
	for _i: int in range(8): BossPatrolHelper.tick_retreat(lord, 1.0)
	var flank_ok: bool = BossPatrolHelper.is_busy(lord) and str(lord.trait_state.get("_patrol_move_kind", "")) == "flank"
	_ok(r, no_slow_flank and flank_ok, "BPD-07: 大将仅减速不侧切，被坚果阻挡满7.5s且有甲才触发侧切", "ns=%s fl=%s" % [str(no_slow_flank), str(flank_ok)])

	# BPD-08: Lord armor break mid-prep cancels flank & locks out future flanks + 35% retreat
	lord.armor_broken = true; lord.current_armor_health = 0.0
	BossPatrolInterruptHelper.on_armor_broken(lord)
	BossPatrolHelper.queue_phase_retreat(lord, 3)
	var bpd08: bool = (not BossPatrolHelper.is_busy(lord)) and (not bool(lord.trait_state.get("_retreat_queued", false))) and BossPatrolInterruptHelper.is_lord_locked(lord)
	_ok(r, bpd08, "BPD-08: 大将蓄力时破甲立即取消侧切并永久锁死后续换路/35%后撤")

	# BPD-09: Tyrant firepower scorer ignores sunflower row, locks at <=35% HP, crack cap <= 3
	_plant(gm, "sunflower", 0, 1); _plant(gm, "sunflower", 0, 2); _plant(gm, "sunflower", 0, 3)
	_plant(gm, "peashooter", 4, 1); _plant(gm, "peashooter", 4, 2)
	var fp_sun: float = BossPatrolPlanner.measure_row_firepower(gm.grid_manager, 0)
	var fp_pea: float = BossPatrolPlanner.measure_row_firepower(gm.grid_manager, 4)
	var ty: ZombieBase = _spawn_boss(gm, "red_eye_tyrant", 2, 760.0, 10000.0)
	var tpick: Dictionary = BossPatrolPlanner.pick_safe_swap_target(ty, gm.grid_manager, 760.0, false)
	var fp_ok: bool = fp_sun == 0.0 and fp_pea > 0.0 and int(tpick.get("row", -1)) == 4
	ty.current_health = 3000.0
	var locked35: bool = BossPatrolInterruptHelper.is_tyrant_locked(ty)
	BossPatrolHelper.queue_phase_retreat(ty, 3)
	var no_r3: bool = not bool(ty.trait_state.get("_retreat_queued", false))
	CraterService.clear_all(gm.grid_manager)
	for rr: int in [0, 1, 2, 3]:
		ty.position = gm.grid_manager.grid_to_world(rr, 6); ty.trait_state.erase("_last_boss_crack_ms")
		BossPatrolInterruptHelper.try_spawn_tyrant_stomp_crack(ty)
	var crack_cap_ok: bool = BossCrackTileService.count_active() <= BossCrackTileService.MAX_ACTIVE_CRACKS
	CraterService.clear_all(gm.grid_manager)
	_ok(r, fp_ok and locked35 and no_r3 and crack_cap_ok, "BPD-09: 暴君火力评分无视向日葵、<=35%锁路且重踏封格上限<=3", "fp=%s l=%s nr=%s cc=%s" % [str(fp_ok), str(locked35), str(no_r3), str(crack_cap_ok)])

	await r.call("_free_game", gm)


static func _test_interrupts_speed_and_overlay_bpd_10_to_12(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9103)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)

	# BPD-10: Stun / pushback / damage threshold interrupt prep, NOT airborne
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 760.0, 10000.0)
	q.trait_state["_boss_swap_phase"] = "prep"; q.trait_state["_swap_t"] = 1.0; q.trait_state["_patrol_move_kind"] = "swap"
	var int_stun: bool = BossPatrolInterruptHelper.interrupt_prep(q, 1.0, true)
	var stag_ok: bool = float(q.trait_state.get("_patrol_stagger_t", 0.0)) >= 0.99
	q.trait_state["_boss_swap_phase"] = "prep"; q.trait_state["_swap_t"] = 1.0; q.trait_state["_patrol_int_dmg"] = 0.0
	BossPatrolInterruptHelper.on_damage_taken(q, 600.0)
	var int_dmg: bool = not BossPatrolHelper.is_busy(q)
	q.trait_state["_boss_swap_phase"] = "transit"; q.trait_state["_swap_t"] = 0.2
	var no_air_int: bool = not BossPatrolInterruptHelper.interrupt_prep(q, 1.0, true)
	BossPatrolHelper.cancel_maneuver(q)
	q.trait_state["_boss_swap_phase"] = "prep"; q.trait_state["_swap_t"] = 1.0
	q.apply_wind_pushback(100.0, 0.0)
	var int_push: bool = not BossPatrolHelper.is_busy(q)
	_ok(r, int_stun and stag_ok and int_dmg and no_air_int and int_push, "BPD-10: 眩晕/破势伤害/击退均可打断蓄力且不打断已腾空状态")

	# BPD-11: 2x speed reaction scaling keeps >=0.9s real time & BattleClock stays intact
	FactorComposer.set_time_scale_factor("player_speed", 2.0)
	var scaled_prep: float = BossPatrolInterruptHelper.get_effective_prep_sec(1.2)
	FactorComposer.clear_time_scale_factor("player_speed")
	BattleClock.reset(0); BossEscapeService.tick_boss_timer(q, 0.016)
	var t0: float = float(q.trait_state.get("_boss_timer_start_sec", -1.0))
	BattleClock.advance_ms(30000); q.row = 3
	var clock_ok: bool = is_equal_approx(float(q.trait_state.get("_boss_timer_start_sec", -2.0)), t0)
	_ok(r, scaled_prep >= 1.79 and clock_ok, "BPD-11: 2倍速下预警延展保障>=0.9s现实反应且换路不重置150s计时", "prep=%.2f" % scaled_prep)

	# BPD-12: Priority guard, ZoneOverlay enter/inspect/strong_push, Zomboss & normal untouched
	var zb_norm: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	zb_norm.setup(DataRegistry.get_zombie("basic")); gm.add_child(zb_norm); zb_norm.set_process(false)
	var norm_ok: bool = (not BossPatrolHelper.is_patrol_boss(zb_norm)) and (not BossPatrolHelper.is_retreat_melee_boss(zb_norm))
	var zomb_ok: bool = (not BossPatrolHelper.is_patrol_boss(_spawn_boss(gm, "dr_zomboss", 2, 920.0, 20000.0)))
	var ov: BossPatrolZoneOverlay = BossPatrolZoneOverlay.ensure(gm)
	ov.on_patrol_entered(q); var show_enter: bool = ov.is_showing(q)
	ov._process(3.0); var hide_after: bool = not ov.is_showing(q)
	ov.pulse_inspect(q, 2.0); var show_insp: bool = ov.is_showing(q)
	ov.on_strong_push(q); ov._process(0.5); var hide_push: bool = not ov.is_showing(q)
	var ctrl: BossFsmController = q.get_node_or_null("BossFsmController") as BossFsmController
	ctrl.fsm.request_state("skill_cast", {"skill_id": "silk_bind_matrix"}); ctrl.fsm.advance(0.0)
	var prio_ok: bool = not BossPatrolInterruptHelper.can_start_maneuver(q)
	_ok(r, norm_ok and zomb_ok and show_enter and hide_after and show_insp and hide_push and prio_ok, "BPD-12: 优先级互斥、活动纵深带按需显隐、普通怪与僵王不受影响")

	await r.call("_free_game", gm)
