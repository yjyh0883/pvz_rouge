extends RefCounted

## Boss 压迫感攻击特效专项回归测试套件（BCFX-1..BCFX-6）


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


static func _spawn_boss(gm: Node, zid: String, row: int, x: float) -> ZombieBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.is_boss = true
	zb.custom_speed_mult = 0.0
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
	BossCinematicDirector.reduced_motion = false
	FactorComposer.clear_all_time_scale_factors()
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n---------- BCFX. Boss 压迫感攻击特效、预警、推镜与音效 ----------")
	await _test_bcfc_1_layers_shader_audio(r)
	await _test_bcfc_2_telegraphs(r)
	await _test_bcfc_3_phase_escalation_and_time(r)
	await _test_bcfc_4_caps_zoom_reduced_motion(r)
	await _test_bcfc_5_hit_parry_penalty(r)
	await _test_bcfc_6_cleanup_and_leak(r)
	await _test_bcfc_7_afterimages(r)
	await _test_bcfc_8_arcs_and_boss_highlights(r)
	await _test_bcfc_9_domain_overlay(r)
	await _test_bcfc_10_defeat_sequence(r)
	await _test_bcfc_11_boss_crack_tiles(r)


static func _test_bcfc_1_layers_shader_audio(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9601)
	var gm: GameManager = await _spawn_gm(r)
	var dir := BossCinematicDirector.ensure(gm)
	var gfx := BossGroundFXLayer.ensure(gm)
	var tel := BossTelegraphLayer.ensure(gm)
	var z_ok: bool = dir != null and gfx != null and tel != null \
		and gfx.z_index == -3 and tel.z_index == -1 and dir.z_index == 39 \
		and dir.z_index < gm.tactical_controller.z_index and gm.tactical_controller.z_index < 45
	var sh := load(BossCinematicDirector.OVERLAY_SHADER_PATH) as Shader
	var sfx_ids := ["boss_telegraph_rise", "boss_impact_heavy", "boss_ground_crack", "boss_phase_roar", "boss_penalty_sting", "boss_parry_clang"]
	var sfx_ok := true
	for sid: String in sfx_ids:
		var wav := AudioSynth.get_sfx(sid)
		if wav == null or wav.data.size() < 256:
			sfx_ok = false
	await _cleanup_gm(r, gm)
	_ok(r, z_ok and sh != null and sfx_ok, "BCFX-1: 渲染层级严格隔离(<TacticalController<Sun)、着色器有效且6个Boss音效可合成",
		"z=%s sh=%s sfx=%s" % [str(z_ok), str(sh != null), str(sfx_ok)])


static func _test_bcfc_2_telegraphs(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9602)
	var gm: GameManager = await _spawn_gm(r)
	_spawn_plant(gm, "sunflower", 2, 1)
	_spawn_plant(gm, "peashooter", 2, 2)
	var tel := BossTelegraphLayer.ensure(gm)
	var z_fb := _spawn_boss(gm, "football", 2, 920.0)
	var z_cat := _spawn_boss(gm, "catapult", 1, 960.0)
	var z_jk := _spawn_boss(gm, "jackinthebox", 3, 900.0)
	var z_garg := _spawn_boss(gm, "gargantuar", 2, 860.0)
	var z_lord := _spawn_boss(gm, "baiguling_lord", 2, 840.0)

	BossCinematicDirector.on_skill_prepare(z_fb, "blitz_charge", null, 1)
	var lane_ok := str(tel.get_entry(z_fb.get_instance_id()).get("shape", "")) == "lane"
	BossCinematicDirector.on_skill_prepare_progress(z_fb, 0.72, 1)
	var prog_ok := is_equal_approx(float(tel.get_entry(z_fb.get_instance_id()).get("progress", 0.0)), 0.72)
	BossCinematicDirector.on_skill_execute(z_fb, "blitz_charge", null, 1)
	var clr_ok := not tel.has_owner(z_fb.get_instance_id())

	BossCinematicDirector.on_skill_prepare(z_cat, "siege_volley", null, 2)
	var siege_cells: Array = tel.get_entry(z_cat.get_instance_id()).get("cells", []) as Array
	var siege_ok := siege_cells.size() == 2

	BossCinematicDirector.on_skill_prepare(z_jk, "music_box_pulse", null, 2)
	var jk_e := tel.get_entry(z_jk.get_instance_id())
	var circle_ok := str(jk_e.get("shape", "")) == "circle" and is_equal_approx(float(jk_e.get("radius", 0.0)), 170.0)

	BossCinematicDirector.on_skill_prepare(z_garg, "crimson_double_slam", null, 3)
	var garg_cells: Array = tel.get_entry(z_garg.get_instance_id()).get("cells", []) as Array
	var slam_ok := garg_cells.size() == 6

	z_lord.trait_state["lord_cells"] = [Vector2i(5, 1), Vector2i(5, 2), Vector2i(5, 3)]
	BossCinematicDirector.on_skill_prepare(z_lord, "bone_sweep", null, 2)
	var lord_cells: Array = tel.get_entry(z_lord.get_instance_id()).get("cells", []) as Array
	var lord_ok := lord_cells.size() == 3
	BossCinematicDirector.on_skill_cancel(z_lord, false)
	var lord_clr := not tel.has_owner(z_lord.get_instance_id())

	await _cleanup_gm(r, gm)
	_ok(r, lane_ok and prog_ok and clr_ok and siege_ok and circle_ok and slam_ok and lord_ok and lord_clr,
		"BCFX-2: 覆盖冲锋通道/投石锁定格/魔音圆/巨人3x2/白骨大将刀锋格预警创建、推进与清理",
		"lane=%s prog=%s clr=%s siege=%s cir=%s slam=%s lord=%s/%s" % [str(lane_ok), str(prog_ok), str(clr_ok), str(siege_ok), str(circle_ok), str(slam_ok), str(lord_ok), str(lord_clr)])


static func _test_bcfc_3_phase_escalation_and_time(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9603)
	var gm: GameManager = await _spawn_gm(r)
	var dir := BossCinematicDirector.ensure(gm)
	var z_garg := _spawn_boss(gm, "gargantuar", 2, 860.0)

	BossCinematicDirector.on_skill_execute(z_garg, "crimson_double_slam", null, 1)
	var e1 := dir.last_event.duplicate(true)
	var ts_p1 := FactorComposer.get_effective_time_scale()
	BossCinematicDirector.on_skill_execute(z_garg, "crimson_double_slam", null, 2)
	var e2 := dir.last_event.duplicate(true)
	var ts_p2 := FactorComposer.get_effective_time_scale()
	# 冷却时间内连续触发 P3，应被全局 1.8s 冷却拦截时间缩放
	BossCinematicDirector.on_skill_execute(z_garg, "crimson_double_slam", null, 3)
	var e3_cd := dir.last_event.duplicate(true)
	var cd_ok := int(e3_cd.get("hitstop_ms", 0)) == 0
	# 重置冷却测试 P3 完整档位 + bullet_time 兼容性
	dir._last_cinema_ms = -99999
	FactorComposer.set_time_scale_factor("bullet_time", 0.30)
	BossCinematicDirector.on_skill_execute(z_garg, "crimson_double_slam", null, 3)
	var e3 := dir.last_event.duplicate(true)
	var bt_compat := FactorComposer.get_effective_time_scale() <= 0.13
	FactorComposer.clear_time_scale_factor("boss_impact")
	var bt_keep := is_equal_approx(FactorComposer.get_effective_time_scale(), 0.30)
	FactorComposer.clear_time_scale_factor("bullet_time")

	var esc_ok: bool = (
		float(e1["shake"]) < float(e2["shake"]) and float(e2["shake"]) < float(e3["shake"])
		and float(e1["zoom"]) < float(e2["zoom"]) and float(e2["zoom"]) < float(e3["zoom"])
		and float(e1["flash"]) < float(e2["flash"]) and float(e2["flash"]) < float(e3["flash"]) and float(e3["flash"]) <= 0.42
		and int(e1["rings"]) < int(e2["rings"]) and int(e2["rings"]) < int(e3["rings"])
		and int(e1["particles"]) < int(e2["particles"]) and int(e2["particles"]) < int(e3["particles"])
		and is_equal_approx(ts_p1, 1.0) and ts_p2 < 0.30 and int(e2["hitstop_ms"]) == 45 and int(e3["hitstop_ms"]) == 65
	)
	await _cleanup_gm(r, gm)
	_ok(r, esc_ok and cd_ok and bt_compat and bt_keep,
		"BCFX-3: P1<P2<P3全维递进(震屏/推镜/闪光<=0.42/环/粒子)、1.8s慢动作冷却及与bullet_time正交",
		"esc=%s cd=%s bt=%s/%s ts=%.2f/%.2f" % [str(esc_ok), str(cd_ok), str(bt_compat), str(bt_keep), ts_p1, ts_p2])


static func _test_bcfc_4_caps_zoom_reduced_motion(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9604)
	var gm: GameManager = await _spawn_gm(r)
	var gfx := BossGroundFXLayer.ensure(gm)
	var dir := BossCinematicDirector.ensure(gm)
	for i in range(15):
		gfx.spawn_crack(Vector2(600.0 + float(i) * 10.0, 360.0), 1.2, "radial")
		gfx.spawn_debris(Vector2(640.0, 360.0), Color(1.0, 0.4, 0.2), 20, 200.0)
	var cnts := gfx.get_active_counts()
	var cap_ok := int(cnts["cracks"]) <= BossGroundFXLayer.MAX_CRACKS and int(cnts["particles"]) <= BossGroundFXLayer.MAX_PARTICLES
	var tex_ok := true
	for pair: Array in [["radial", 0, false], ["radial", 1, false], ["lane_skid", 0, false], ["slash", 0, false], ["radial", 0, true]]:
		var ctex := BossGroundFXLayer.get_crack_texture(str(pair[0]), int(pair[1]), bool(pair[2]))
		if ctex == null or ctex.get_width() < 64:
			tex_ok = false
	gm.battle_camera.punch_zoom(Vector2(100.0, 100.0), 1.50, 0.04, 0.08)
	var clamp_ok := is_equal_approx(gm.battle_camera.last_zoom_peak, 1.12)

	BossCinematicDirector.reduced_motion = true
	dir._last_cinema_ms = -99999
	var z_garg := _spawn_boss(gm, "gargantuar", 2, 860.0)
	BossCinematicDirector.on_skill_execute(z_garg, "crimson_double_slam", null, 3)
	var rm_ok := int(dir.last_event.get("hitstop_ms", -1)) == 0 and is_equal_approx(FactorComposer.get_effective_time_scale(), 1.0)
	await _cleanup_gm(r, gm)
	_ok(r, cap_ok and tex_ok and clamp_ok and rm_ok,
		"BCFX-4: 地裂<=8(含贴图)/粒子<=80性能硬顶、推镜<=1.12钳位及reduced_motion护眼降级",
		"cracks=%d tex=%s parts=%d z=%.2f rm=%s" % [int(cnts["cracks"]), str(tex_ok), int(cnts["particles"]), gm.battle_camera.last_zoom_peak if is_instance_valid(gm) else 1.12, str(rm_ok)])


static func _test_bcfc_5_hit_parry_penalty(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9605)
	var gm: GameManager = await _spawn_gm(r)
	var dir := BossCinematicDirector.ensure(gm)
	var gfx := BossGroundFXLayer.ensure(gm)
	var tel := BossTelegraphLayer.ensure(gm)
	var p := _spawn_plant(gm, "peashooter", 2, 3)
	var z_garg := _spawn_boss(gm, "gargantuar", 2, 860.0)

	BossCinematicDirector.on_plant_hit(z_garg, p, true, Color(1.0, 0.25, 0.2))
	var hit_ok := int(gfx.get_active_counts()["particles"]) >= 12

	var c_target := Vector2i(3, 2)
	tel.begin_telegraph(z_garg.get_instance_id(), {"shape": "cells", "cells": [c_target], "color": Color.ORANGE, "phase": 1})
	BossCinematicDirector.on_counter_parry(gm, p.position, c_target, "伞盾反弹!")
	var parry_ok := not tel.has_owner(z_garg.get_instance_id()) and str(dir.last_event.get("kind", "")) == "parry"

	BossCinematicDirector.on_failure_penalty(gm, "mower", 2)
	var mower_ok := int(gfx.get_active_counts()["lanes"]) >= 1 and str(dir.last_event.get("penalty_kind", "")) == "mower"
	BossCinematicDirector.on_failure_penalty(gm, "breach", -1, Vector2(220.0, 360.0))
	var breach_ok := str(dir.last_event.get("penalty_kind", "")) == "breach" and dir._vig_target >= 0.50

	var z_lord := _spawn_boss(gm, "baiguling_lord", 1, 820.0)
	z_lord.trait_state["lord_cells"] = [Vector2i(4, 1)]
	BossCinematicDirector.on_skill_prepare(z_lord, "bone_sweep", null, 2)
	dir._last_cinema_ms = -99999
	BossCinematicDirector.on_skill_cancel(z_lord, true)
	var break_ok := not tel.has_owner(z_lord.get_instance_id()) and str(dir.last_event.get("label", "")) == "破势反制!"
	await _cleanup_gm(r, gm)
	_ok(r, hit_ok and parry_ok and mower_ok and breach_ok and break_ok,
		"BCFX-5: 秒杀碎叶/伞盾清预警反制/白骨破势反制/推车车道告警与进屋强暗角均生效",
		"hit=%s parry=%s mow=%s br=%s brk=%s" % [str(hit_ok), str(parry_ok), str(mower_ok), str(breach_ok), str(break_ok)])


static func _test_bcfc_6_cleanup_and_leak(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9606)
	var gm: GameManager = await _spawn_gm(r)
	var dir := BossCinematicDirector.ensure(gm)
	dir._trigger_time_fx(80, 0.12, 160, 0.55)
	var slowed := FactorComposer.get_effective_time_scale() < 0.20
	await _cleanup_gm(r, gm)
	var restored := is_equal_approx(FactorComposer.get_effective_time_scale(), 1.0)
	_ok(r, slowed and restored, "BCFX-6: 战场释放后自动清理 boss_impact 时间因子且恢复 1.0x",
		"slowed=%s restored=%s" % [str(slowed), str(restored)])


static func _test_bcfc_7_afterimages(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9607)
	var gm: GameManager = await _spawn_gm(r)
	var ghost := BossAfterimageFX.ensure(gm)
	var z_lord := _spawn_boss(gm, "baiguling_lord", 2, 860.0)
	var z_ok := ghost != null and ghost.z_index == 4
	ghost.spawn_step_trail(z_lord, Vector2(900.0, 360.0), Vector2(820.0, 360.0), Color(0.7, 0.96, 0.84), 4, 0.28)
	var step_ok := ghost.get_active_count() == 4
	for i: int in range(30):
		ghost.spawn_ghost(z_lord, Color.CYAN, 0.28, 0.6)
	var cap_ok := ghost.get_active_count() <= BossAfterimageFX.MAX_GHOSTS
	ghost.clear_all()
	ghost.start_trail(z_lord, Color.CYAN, 3, 0.04, 0.14)
	for s: int in range(12):
		ghost._process(0.05)
	var fade_ok := ghost.get_active_count() == 0 and ghost.get_trail_count() == 0 and not ghost.is_processing()
	BossCinematicDirector.reduced_motion = true
	ghost.spawn_step_trail(z_lord, Vector2(900.0, 360.0), Vector2(820.0, 360.0), Color.CYAN, 5, 0.28)
	var rm_ok := ghost.get_active_count() <= 2
	await _cleanup_gm(r, gm)
	_ok(r, z_ok and step_ok and cap_ok and fade_ok and rm_ok,
		"BCFX-7: Boss 残影层(z=4)、步进残影、<=16硬上限、淡出停帧与 reduced_motion 限幅",
		"z=%s step=%s cap=%s fade=%s rm=%s" % [str(z_ok), str(step_ok), str(cap_ok), str(fade_ok), str(rm_ok)])


static func _test_bcfc_8_arcs_and_boss_highlights(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9608)
	var gm: GameManager = await _spawn_gm(r)
	var arcs := BossEnergyArcLayer.ensure(gm)
	var ghost := BossAfterimageFX.ensure(gm)
	var p := _spawn_plant(gm, "peashooter", 2, 3)

	# 盘丝蛛母：丝束 + 读招亮眼
	var z_q := _spawn_boss(gm, "pansidong_queen", 2, 860.0)
	BossCinematicDirector.on_skill_prepare(z_q, "silk_bind_matrix", null, 1)
	BossFxChoreographer.on_queen_silk_bind(z_q, p)
	var q_cnts := arcs.get_active_counts()
	var q_ok := int(q_cnts["glints"]) >= 1 and int(q_cnts["arcs"]) >= 1

	# 白骨元帅：骨垒追踪魂链在骨垒销毁后自动剪除 + salvage 归巢球
	var z_m := _spawn_boss(gm, "baiguling_banner", 2, 860.0)
	var bm := BoneMarshalBattle.ensure(z_m)
	bm.stock = 3
	var built := bm.build(2)
	var linked_n := int(arcs.get_active_counts()["arcs"])
	var w_first: BoneMarshalBarricade = bm.walls[0] if not bm.walls.is_empty() else null
	if w_first != null:
		w_first.deactivate()
	arcs._process(0.016)
	var pruned_n := int(arcs.get_active_counts()["arcs"])
	bm.build(2)
	var salv := bm.salvage()
	var orbs_n := int(arcs.get_active_counts()["orbs"])
	var m_ok := built >= 1 and pruned_n < linked_n and salv > 0.0 and orbs_n >= 2

	# 白骨大将：踏步残影 + 三层刀气弧 + 破势碎光
	ghost.clear_all()
	var z_l := _spawn_boss(gm, "baiguling_lord", 2, 860.0)
	BossFxChoreographer.on_lord_dash_slash(z_l, Vector2(920.0, 360.0), Vector2(840.0, 360.0), p.position)
	var l_ghosts := ghost.get_active_count()
	var l_slashes := int(arcs.get_active_counts()["slashes"])
	BossCinematicDirector.on_skill_cancel(z_l, true)
	var l_ok := l_ghosts >= 3 and l_slashes >= 1 and int(arcs.get_active_counts()["slashes"]) > l_slashes

	# 硬上限压测
	for i: int in range(20):
		arcs.spawn_arc(Vector2(100, 100), Vector2(300, 300), Color.CYAN)
		arcs.spawn_homing_orb(Vector2(100, 100), z_l, Color.CYAN)
		arcs.spawn_blade_arc(Vector2(400, 360), Color.CYAN)
		arcs.spawn_eye_glint(z_l, Vector2(-12, -70), Color.CYAN)
	var caps := arcs.get_active_counts()
	var cap_ok := int(caps["arcs"]) <= BossEnergyArcLayer.MAX_ARCS \
		and int(caps["orbs"]) <= BossEnergyArcLayer.MAX_ORBS \
		and int(caps["slashes"]) <= BossEnergyArcLayer.MAX_SLASHES \
		and int(caps["glints"]) <= BossEnergyArcLayer.MAX_GLINTS
	await _cleanup_gm(r, gm)
	_ok(r, q_ok and m_ok and l_ok and cap_ok,
		"BCFX-8: 蛛母丝束亮眼、元帅骨垒断链与归巢球、大将步进残影刀气与破势碎光及硬上限",
		"q=%s m=%s(b=%d,%d->%d,o=%d) l=%s(g=%d,s=%d) cap=%s" % [str(q_ok), str(m_ok), built, linked_n, pruned_n, orbs_n, str(l_ok), l_ghosts, l_slashes, str(cap_ok)])


static func _test_bcfc_9_domain_overlay(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9609)
	var gm: GameManager = await _spawn_gm(r)
	var dom := BossDomainOverlay.ensure(gm)
	var dir := BossCinematicDirector.ensure(gm)
	var z_ok := dom != null and dom.z_index == 38 and dom.z_index < dir.z_index
	var th_ok := BossDomainOverlay.theme_for_boss("pansidong_queen") == "silk" \
		and BossDomainOverlay.theme_for_boss("baiguling_banner") == "soul" \
		and BossDomainOverlay.theme_for_boss("baiguling_lord") == "blade"
	var z_l := _spawn_boss(gm, "baiguling_lord", 2, 860.0)
	dom.acquire(z_l.get_instance_id(), "baiguling_lord", 1, Color(0.7, 0.96, 0.8))
	var i1 := float(dom.get_state()["target_intensity"])
	BossFxChoreographer.on_lord_stance_changed(z_l, 3)
	var i_boost := float(dom.get_state()["target_intensity"])
	dom.set_phase(z_l.get_instance_id(), 2)
	var i2 := float(dom.get_state()["target_intensity"])
	dom.set_phase(z_l.get_instance_id(), 3)
	var i3 := float(dom.get_state()["target_intensity"])
	dom.release(z_l.get_instance_id())
	for s: int in range(30):
		dom._process(0.05)
	var end_st := dom.get_state()
	var fade_ok := is_equal_approx(float(end_st["intensity"]), 0.0) and int(end_st["motes"]) == 0 and not dom.is_processing()
	await _cleanup_gm(r, gm)
	_ok(r, z_ok and th_ok and i_boost > i1 and i2 > i1 and i3 >= i2 and fade_ok,
		"BCFX-9: 领域氛围层(z=38)、三Boss主题映射、P1<P2<P3与刀势递增及离场渐退停帧",
		"z=%s th=%s i=%.2f/%.2f/%.2f/%.2f fade=%s" % [str(z_ok), str(th_ok), i1, i_boost, i2, i3, str(fade_ok)])


static func _test_bcfc_10_defeat_sequence(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9610)
	var gm: GameManager = await _spawn_gm(r)
	var dom := BossDomainOverlay.ensure(gm)
	var z_l := _spawn_boss(gm, "baiguling_lord", 2, 860.0)
	dom.acquire(z_l.get_instance_id(), "baiguling_lord", 2, Color(0.72, 0.96, 0.80))
	var runner := BossCinematicDirector.on_boss_defeat(z_l, null)
	var dup_runner := BossCinematicDirector.on_boss_defeat(z_l, null)
	var slow_ok := FactorComposer.get_effective_time_scale() <= 0.40
	var idempotent_ok := runner != null and dup_runner == null and int(dom.get_state()["owners"]) == 0
	for s: int in range(6):
		if is_instance_valid(runner):
			runner.call("_process", 0.14)
	var burst_ok := is_instance_valid(runner) and int(runner.get("burst_count")) >= 5 and bool(runner.get("done_climax"))
	await r.get_tree().process_frame
	var restored_ok := is_equal_approx(FactorComposer.get_effective_time_scale(), 1.0)
	# 中途销毁场景时的双保险清理
	var z_q := _spawn_boss(gm, "pansidong_queen", 1, 880.0)
	var runner2 := BossCinematicDirector.on_boss_defeat(z_q, null)
	var mid_slow := runner2 != null and FactorComposer.get_effective_time_scale() <= 0.40
	await _cleanup_gm(r, gm)
	var mid_restored := is_equal_approx(FactorComposer.get_effective_time_scale(), 1.0)
	_ok(r, slow_ok and idempotent_ok and burst_ok and restored_ok and mid_slow and mid_restored,
		"BCFX-10: 多段终结爆裂(慢动作/领域散去/防重入/5爆+终结脉冲)及中途释放零时间因子泄漏",
		"slow=%s idem=%s burst=%s res=%s mid=%s/%s" % [str(slow_ok), str(idempotent_ok), str(burst_ok), str(restored_ok), str(mid_slow), str(mid_restored)])


static func _test_bcfc_11_boss_crack_tiles(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "wallnut", "cherry_bomb"], "day_frontyard", "normal", 9611)
	var gm: GameManager = await _spawn_gm(r)
	var grid := gm.grid_manager
	CraterService.clear_all(grid)
	var pea_pd := DataRegistry.get_plant("peashooter")
	var cherry_pd := DataRegistry.get_plant("cherry_bomb")

	# 1. Offscreen Boss enter defers until crossing onto playable lawn (Col 8)
	var boss := _spawn_boss(gm, "red_eye_tyrant", 2, 1320.0)
	BossCrackTileService.on_boss_enter(boss)
	var deferred_ok := BossCrackTileService.count_active() == 0
	boss.position.x = 1040.0
	var triggered := BossCrackTileService.tick_boss_entry(boss, false)
	var dup_triggered := BossCrackTileService.tick_boss_entry(boss, false)
	var col8_cell := grid.get_cell(2, 8)
	var entry_ok := deferred_ok and triggered and not dup_triggered and BossCrackTileService.is_cracked(col8_cell) and col8_cell.get_node_or_null(BossCrackTileService.OVERLAY_NAME) != null

	# 2. Fair blocking: blocks peashooter & glove move; allows instant cherry_bomb; shows hover hint
	var rej_reason := CellSlotHelper.get_placement_reject_reason(col8_cell, pea_pd)
	var hov_text := CellSlotHelper.get_hover_hint(grid, Vector2i(8, 2), pea_pd)
	var glove_res := GloveSwapHelper.can_host_moved_main_plant(grid, col8_cell, pea_pd, gm.environment_controller)
	var block_ok := (not CellSlotHelper.can_place_in_cell(col8_cell, pea_pd)) and rej_reason == "地裂尚未平复！" and hov_text.contains("地裂") and CellSlotHelper.can_place_in_cell(col8_cell, cherry_pd) and (not bool(glove_res.get("ok", true))) and str(glove_res.get("reason", "")) == "地裂尚未平复！"

	# 3. Occupied cell plant preserved; water & Doom crater cells skipped
	var w := _spawn_plant(gm, "wallnut", 1, 5)
	var occ_cell := grid.get_cell(1, 5)
	var occ_spawn := BossCrackTileService.spawn_crack_tile(grid, 1, 5, 12.0)
	var occ_ok := occ_spawn and is_instance_valid(w) and w.is_active and occ_cell.current_plant == w
	var water_cell := grid.get_cell(0, 5)
	water_cell.set_terrain_type(TerrainRule.TerrainType.WATER)
	var water_skip := not BossCrackTileService.spawn_crack_tile(grid, 0, 5, 12.0)
	water_cell.set_terrain_type(TerrainRule.TerrainType.GRASS)
	CraterService.spawn_crater(grid, 3, 5, gm.environment_controller, 180.0, false)
	var crater_skip := not BossCrackTileService.spawn_crack_tile(grid, 3, 5, 12.0)

	# 4. 12s auto-heal & fade-out + clear_all
	CraterService.tick(grid, 7.0)
	var ov8 := col8_cell.get_node_or_null(BossCrackTileService.OVERLAY_NAME) as Sprite2D
	var mid_rem := BossCrackTileService.get_remaining(Vector2i(8, 2))
	var fade_ok := BossCrackTileService.is_cracked(col8_cell) and mid_rem > 4.0 and mid_rem < 6.0 and ov8 != null and ov8.modulate.a < 0.90
	CraterService.tick(grid, 6.0)
	var heal_ok := (not BossCrackTileService.is_cracked(col8_cell)) and col8_cell.get_node_or_null(BossCrackTileService.OVERLAY_NAME) == null and CellSlotHelper.can_place_in_cell(col8_cell, pea_pd)

	# 5. Heavy slam seals tile (10s); skid/slash stay cosmetic; clear_all cleans up
	BossCinematicDirector.on_skill_execute(boss, "ground_quake", null, 2, grid.grid_to_world(2, 6))
	var slam_ok := BossCrackTileService.is_cracked(grid.get_cell(2, 6)) and BossCrackTileService.get_remaining(Vector2i(6, 2)) <= 10.01
	var cnt_before_cosmetic := BossCrackTileService.count_active()
	BossCinematicDirector.on_skill_execute(boss, "blitz_charge", null, 2, grid.grid_to_world(2, 4))
	BossCinematicDirector.on_skill_execute(boss, "bone_sweep", null, 2, grid.grid_to_world(2, 3))
	var cosmetic_ok := BossCrackTileService.count_active() == cnt_before_cosmetic
	var slam_cell := grid.get_cell(2, 6)
	CraterService.spawn_crater(grid, 2, 6, gm.environment_controller, 180.0, false)
	var supersede_ok := (not BossCrackTileService.is_cracked(slam_cell)) and slam_cell.get_node_or_null(BossCrackTileService.OVERLAY_NAME) == null and CraterService.has_crater(slam_cell)
	CraterService.clear_all(grid)
	var clear_ok := BossCrackTileService.count_active() == 0

	await _cleanup_gm(r, gm)
	_ok(r, entry_ok and block_ok and occ_ok and water_skip and crater_skip and fade_ok and heal_ok and slam_ok and cosmetic_ok and supersede_ok and clear_ok,
		"BCFX-11: Boss登场延迟至第9列封格、空格禁常规准救急、不毁已有植物、12s愈合、重锤封格与冲锋/刀痕纯视觉隔离",
		"ent=%s blk=%s occ=%s skp=%s/%s fade=%s heal=%s slam=%s cos=%s sup=%s clr=%s" % [str(entry_ok), str(block_ok), str(occ_ok), str(water_skip), str(crater_skip), str(fade_ok), str(heal_ok), str(slam_ok), str(cosmetic_ok), str(supersede_ok), str(clear_ok)])
