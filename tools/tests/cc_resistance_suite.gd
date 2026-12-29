extends RefCounted
class_name CCResistanceSuite

## Boss 与精英控制抗性机制全量专项验收套件（覆盖 P0/P1/P2 全部设计项）


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _spawn_z(gm: GameManager, zid: String, row: int, x: float, is_boss: bool = false) -> ZombieBase:
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.is_boss = is_boss
	zb.row = row
	zb.custom_speed_mult = 0.0
	zb.position = Vector2(x, GridManager.GRID_START_Y + (float(row) + 0.5) * GridManager.CELL_SIZE.y)
	zb.setup(DataRegistry.get_zombie(zid))
	gm.add_child(zb)
	zb.set_process(false)
	return zb


static func _spawn_boss(gm: GameManager, zid: String, row: int, x: float, total_hp: float, act_i: int) -> ZombieBase:
	var zb: ZombieBase = _spawn_z(gm, zid, row, x, true)
	zb.current_armor_health = 0.0
	zb.current_health = total_hp
	zb.set_meta("affix_max_hp", total_hp)
	zb.set_meta("affix_max_armor", 0.0)
	var cfg: BossSkillConfig = BossSkillConfig.resolve_debug_boss(act_i, zid, DataRegistry.get_theme("day_frontyard"))
	var ctrl: BossFsmController = BossFsmController.attach_to_boss(zb, null, cfg)
	if ctrl != null:
		ctrl.set_process(false)
		ctrl._max_total_hp = total_hp
		ctrl._hp_locked = true
	return zb


static func _clear_build() -> void:
	RunData.owned_items.clear()
	RunData.boss_relics.clear()
	RunData.run_upgrades.clear()
	RunData.deck.clear()
	RunData.battle_loadout.clear()


static func _equip_tier4() -> void:
	_clear_build()
	RunData.add_plant_card("ice_shroom", 3, true)
	RunData.add_plant_card("kernel_pult", 3, true)
	RunData.add_plant_card("snow_pea", 2, true)
	RunData.add_plant_card("winter_melon", 2, true)
	RunData.owned_items.assign(["butter_jar", "shatter_prism", "frost_core"])
	RunData.boss_relics.assign(["relic_butter_crown"])


static func run(r: Node) -> void:
	print("\n--- [CCResistance] Boss 与精英控制抗性机制专项验收 ---")
	await _test_no_hard_immunity_and_brittle(r)
	await _test_slow_slots_and_armor_break(r)
	await _test_penetration_math_and_difficulty(r)
	await _test_elite_dr_and_winter_melon_split(r)
	await _test_ice_shroom_option_b_and_zomboss_guard(r)
	await _test_boss_real_frame_and_coverage(r)
	await _test_chomper_and_ash_antifarm(r)
	await _test_garlic_and_displacement_exempt(r)
	await _test_ui_and_popup_throttle(r)
	RunData.reset_run()
	BattleClock.reset()
	await r.get_tree().process_frame


static func _test_no_hard_immunity_and_brittle(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9301)
	_clear_build()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false)
	gm.wave_director.set_process(false)
	BattleClock.reset(0)

	var zom: ZombieBase = _spawn_z(gm, "zomboni", 0, 800.0)
	var cat: ZombieBase = _spawn_z(gm, "catapult", 1, 800.0)
	var rol: ZombieBase = _spawn_z(gm, "frost_ice_roller", 2, 800.0)
	var lan: ZombieBase = _spawn_z(gm, "basic", 3, 800.0)
	lan.trait_state["lantern_buff_t"] = 3.0
	var ok_zom: bool = zom.apply_slow(0.5, 15.0, "frost_direct") and absf(zom.slow_amount - 0.20) < 0.01
	var ok_cat: bool = cat.apply_slow(0.5, 15.0, "frost_direct") and absf(cat.slow_amount - 0.325) < 0.01
	var ok_rol: bool = rol.apply_slow(0.5, 15.0, "frost_direct") and absf(rol.slow_amount - 0.125) < 0.01 and absf(rol.slow_timer - 4.5) < 0.05
	var ok_lan: bool = lan.apply_slow(0.5, 15.0, "frost_direct") and absf(lan.slow_amount - 0.325) < 0.01

	# Screendoor with non-frost spike slow + blocked direct ice pea must NOT trigger cold brittle
	var sd: ZombieBase = _spawn_z(gm, "screendoor", 4, 800.0)
	var spike_ok: bool = sd.apply_slow(0.25, 4.0, "spike") and absf(sd.slow_amount - 0.25) < 0.01
	var ice_proj := (load("res://scenes/projectile/ice_pea.tscn") as PackedScene).instantiate() as ProjectileBase
	ice_proj.slow_effect = 0.5; ice_proj.slow_duration = 15.0; gm.add_child(ice_proj)
	ElementStatusHelper.apply_projectile_slow(ice_proj, sd, 0.5, 15.0, false)
	ElementStatusHelper.apply_projectile_slow(ice_proj, sd, 0.5, 15.0, false)
	ElementStatusHelper.apply_projectile_slow(ice_proj, sd, 0.5, 15.0, false)
	var no_false_brittle: bool = is_equal_approx(ElementStatusHelper.vulnerability_mult(sd), 1.0) and not ZombieSlowSlotsHelper.has_active_frost_slow(sd)
	ice_proj.queue_free()
	# Ice Shroom global frost & Winter Melon lob penetrate screendoor
	var glob_ok: bool = sd.apply_slow(0.5, 15.0, "frost_global") and ZombieSlowSlotsHelper.has_active_frost_slow(sd)
	var sd2: ZombieBase = _spawn_z(gm, "screendoor", 4, 850.0)
	var lob_ok: bool = sd2.apply_slow(0.5, 15.0, "frost_lob") and ZombieSlowSlotsHelper.has_active_frost_slow(sd2)

	_ok(r, ok_zom and ok_cat and ok_rol and ok_lan and spike_ok and no_false_brittle and glob_ok and lob_ok,
		"CCR-01: 取消硬免疫(冰车/投石/压路王/灯巫可寒冰减速)，铁门挡直射不误触脆化且穿透寒冰菇/冰瓜",
		"zom=%.3f cat=%.3f rol=%.3f/%.2f lan=%.3f nb=%s glob=%s lob=%s" % [zom.slow_amount, cat.slow_amount, rol.slow_amount, rol.slow_timer, lan.slow_amount, str(no_false_brittle), str(glob_ok), str(lob_ok)])
	await r.call("_free_game", gm)


static func _test_slow_slots_and_armor_break(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9302)
	_clear_build()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BattleClock.reset(0)

	var z: ZombieBase = _spawn_z(gm, "basic", 1, 800.0)
	z.apply_slow(0.50, 1.0, "frost_direct")
	z.apply_slow(0.25, 4.0, "spike")
	var keep_strong: bool = absf(z.slow_amount - 0.50) < 0.01 and absf(z.slow_timer - 1.0) < 0.05
	ZombieSlowSlotsHelper.tick(z, 1.1)
	var restore_weak: bool = z.is_slowed and absf(z.slow_amount - 0.25) < 0.01 and z.slow_timer > 2.5

	# Dynamic armor/wheel/anchor break drops
	var rol: ZombieBase = _spawn_z(gm, "frost_ice_roller", 0, 800.0)
	var r_pre: float = ZombieTraits.adjust_slow_amount(rol, 0.5)
	rol.current_armor_health = 0.0; rol.armor_broken = true; rol._on_armor_broken(true)
	var r_post: float = ZombieTraits.adjust_slow_amount(rol, 0.5)
	var r_pop: String = str(rol.trait_state.get("_cc_res_break_pop", ""))

	var rg: ZombieBase = _spawn_z(gm, "frost_rime_guard", 1, 800.0)
	var rg_pre: float = ZombieTraits.adjust_slow_amount(rg, 0.5)
	rg.current_armor_health = 0.0; rg.armor_broken = true; rg._on_armor_broken(true)
	var rg_post: float = ZombieTraits.adjust_slow_amount(rg, 0.5)

	var bb: ZombieBase = _spawn_z(gm, "frontyard_bucket_breaker", 2, 800.0)
	var bb_pre: float = ZombieCCResistanceService.resolve_non_boss_stun_duration(bb, 2.0, "kernel_butter", false)
	bb.current_armor_health = 0.0; bb.armor_broken = true; bb._on_armor_broken(true)
	var bb_post: float = ZombieCCResistanceService.resolve_non_boss_stun_duration(bb, 2.0, "kernel_butter", false)

	var sail: ZombieBase = _spawn_z(gm, "canal_sailor", 3, 800.0)
	var s_blk_pre: bool = ZombieCCResistanceService.is_garlic_divert_blocked(sail)
	sail.current_armor_health = 0.0; sail.armor_broken = true; sail._on_armor_broken(true)
	var s_blk_post: bool = ZombieCCResistanceService.is_garlic_divert_blocked(sail)

	var lord: ZombieBase = _spawn_boss(gm, "baiguling_lord", 4, 800.0, 10000.0, 3)
	lord.current_armor_health = 500.0; lord.armor_broken = false
	var l_kb_pre: float = ZombieCCResistanceService.apply_knockback(lord, 100.0, "regular")
	lord.current_armor_health = 0.0; lord.armor_broken = true; lord._on_armor_broken(true)
	var l_kb_post: float = ZombieCCResistanceService.apply_knockback(lord, 100.0, "regular")

	_ok(r, keep_strong and restore_weak and absf(r_pre - 0.125) < 0.01 and absf(r_post - 0.325) < 0.01 and r_pop == "寒抗降低"
		and absf(rg_pre - 0.20) < 0.01 and absf(rg_post - 0.40) < 0.01
		and absf(bb_pre - 1.10) < 0.05 and absf(bb_post - 1.50) < 0.05
		and s_blk_pre and (not s_blk_post)
		and absf(l_kb_pre - 25.0) < 0.5 and absf(l_kb_post - 50.0) < 0.5,
		"CCR-02: 多源减速槽位共存恢复 + 压路王/冰甲/破阵/船锚/大将破甲动态降抗与提示",
		"slot=%s/%s rol=%.3f->%.3f(%s) rg=%.2f->%.2f bb=%.2f->%.2f sail=%s->%s lordKb=%.0f->%.0f" % [
			str(keep_strong), str(restore_weak), r_pre, r_post, r_pop, rg_pre, rg_post, bb_pre, bb_post,
			str(s_blk_pre), str(s_blk_post), l_kb_pre, l_kb_post])
	await r.call("_free_game", gm)


static func _test_penetration_math_and_difficulty(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9303)
	_equip_tier4()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BattleClock.reset(0)

	var f_pen: float = ZombieCCResistanceService.get_penetration("frost")
	var s_pen: float = ZombieCCResistanceService.get_penetration("stun")
	var d_pen: float = ZombieCCResistanceService.get_penetration("disp")
	var rol: ZombieBase = _spawn_z(gm, "frost_ice_roller", 0, 800.0)
	var rol_slow: float = ZombieTraits.adjust_slow_amount(rol, 0.5)
	var rol_ice: float = ZombieCCResistanceService.resolve_non_boss_stun_duration(rol, 4.0, "ice_shroom", false)

	var ty: ZombieBase = _spawn_boss(gm, "red_eye_tyrant", 2, 850.0, 30000.0, 3)
	var ty_ice_norm: float = ZombieCCResistanceService.resolve_boss_stun_duration(ty, 6.2, "ice_shroom", 0.65)
	var ty_ice_max: float = ZombieCCResistanceService.resolve_boss_stun_duration(ty, 6.2 * 1.35 * 1.15, "ice_shroom", 0.65)
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 1, 850.0, 4000.0, 1)
	var mar: ZombieBase = _spawn_boss(gm, "baiguling_banner", 3, 850.0, 11000.0, 2)
	var k_q: float = ZombieCCResistanceService.resolve_boss_stun_duration(q, 4.8, "kernel_butter", 0.65)
	var k_m: float = ZombieCCResistanceService.resolve_boss_stun_duration(mar, 4.8, "kernel_butter", 0.65)
	var k_t: float = ZombieCCResistanceService.resolve_boss_stun_duration(ty, 4.8, "kernel_butter", 0.65)

	# frost_core must NOT double-reduce affix_slow_resist
	var b_aff: ZombieBase = _spawn_z(gm, "basic", 4, 800.0)
	b_aff.trait_state["affix_slow_resist"] = 0.40
	var b_aff_slow: float = ZombieTraits.adjust_slow_amount(b_aff, 0.5)
	# expected: 0.5 * (1 - 0.40 * (1 - 0.475)) = 0.5 * 0.79 = 0.395

	# Casual 60% scaling & DR off
	RunData.difficulty_id = "casual"
	var cas_scale: float = ZombieCCResistanceService.get_resist_scale(rol)
	var cas_dr: bool = ZombieCCResistanceService.is_elite_dr_enabled(rol)
	_clear_build()
	var rol_cas_slow: float = ZombieTraits.adjust_slow_amount(rol, 0.5)
	# R4 75% resist * 0.60 = 45% -> keep 55% -> 0.5 * 0.55 = 0.275

	_ok(r, absf(f_pen - 0.475) < 0.002 and absf(s_pen - 0.25) < 0.002 and d_pen == 0.0
		and absf(rol_slow - 0.303) < 0.005 and absf(rol_ice - 2.425) < 0.05
		and absf(ty_ice_norm - 3.71) < 0.05 and ty_ice_max < 6.0 and absf(ty_ice_max - 5.76) < 0.08
		and absf(k_q - 3.00) < 0.05 and absf(k_m - 2.77) < 0.05 and absf(k_t - 2.54) < 0.05
		and absf(b_aff_slow - 0.395) < 0.005
		and absf(cas_scale - 0.60) < 0.01 and (not cas_dr) and absf(rol_cas_slow - 0.275) < 0.005,
		"CCR-03: 穿透乘算(47.5%/25%)、§6.3全部理论值对齐、极寒核心不双算词缀、休闲60%且关DR",
		"fp=%.3f rs=%.3f ri=%.2f ti=%.2f/%.2f k=%.2f/%.2f/%.2f af=%.3f cas=%.3f" % [f_pen, rol_slow, rol_ice, ty_ice_norm, ty_ice_max, k_q, k_m, k_t, b_aff_slow, rol_cas_slow])
	await r.call("_free_game", gm)


static func _test_elite_dr_and_winter_melon_split(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9304)
	_clear_build()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BattleClock.reset(0)

	# Heavy elite DR: 100% -> 80% -> 55%, resets after 6s free
	var g: ZombieBase = _spawn_z(gm, "gargantuar", 0, 800.0)
	g.apply_stun(4.0, "kernel_butter"); var d1: float = g.stun_timer
	g.is_stunned = false; g.stun_timer = 0.0; g.stun_immune_timer = 0.0
	g.apply_stun(4.0, "kernel_butter"); var d2: float = g.stun_timer
	g.is_stunned = false; g.stun_timer = 0.0; g.stun_immune_timer = 0.0
	g.apply_stun(4.0, "kernel_butter"); var d3: float = g.stun_timer
	g.is_stunned = false; g.stun_timer = 0.0; g.stun_immune_timer = 0.0
	BattleClock.advance_ms(6100); ZombieCCResistanceService.tick_elite_dr(g, 6.1)
	g.apply_stun(4.0, "kernel_butter"); var d4: float = g.stun_timer
	# Football & Disco exempt from DR
	var fb: ZombieBase = _spawn_z(gm, "football", 1, 800.0)
	fb.apply_stun(4.0, "kernel_butter"); var fb1: float = fb.stun_timer
	fb.is_stunned = false; fb.stun_timer = 0.0; fb.stun_immune_timer = 0.0
	fb.apply_stun(4.0, "kernel_butter"); var fb2: float = fb.stun_timer
	# Tackle captain charge interrupt preserves >= 1.5s stun
	var cap: ZombieBase = _spawn_z(gm, "frontyard_tackle_captain", 2, 800.0)
	cap.trait_state["early_pose"] = "charge"
	cap.apply_stun(1.0, "kernel_butter"); EarlyBossCombat.on_stun(cap)
	var cap_ok: bool = cap.stun_timer >= 1.5

	# 4-star winter melon freeze split: T1, frost track, IceOverlay (NOT ButterOverlay)
	_equip_tier4()
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 3, 850.0, 4000.0, 1)
	var ctrl: BossFsmController = q.get_node_or_null("BossFsmController") as BossFsmController
	q.stun_immune_timer = 0.5
	var wm_blocked_imm: bool = not q.apply_stun(1.4, "winter_melon_freeze")
	q.stun_immune_timer = 0.0
	ctrl.fsm.request_state("skill_cast", {"skill_id": "silk_bind_matrix"}); ctrl.fsm.advance(0.0)
	var wm_ok: bool = q.apply_stun(1.4, "winter_melon_freeze")
	var wm_no_cancel: bool = ctrl.get_state_id() == "skill_cast"
	var ice_ov: CanvasItem = q.get_node_or_null("IceOverlay") as CanvasItem
	var but_ov: CanvasItem = q.get_node_or_null("ButterOverlay") as CanvasItem
	var wm_vis_ok: bool = ice_ov != null and ice_ov.visible and (but_ov == null or not but_ov.visible)

	_ok(r, absf(d1 - 2.20) < 0.05 and absf(d2 - 1.76) < 0.05 and absf(d3 - 1.21) < 0.05 and absf(d4 - 2.20) < 0.05
		and is_equal_approx(fb1, fb2) and cap_ok and wm_blocked_imm and wm_ok and wm_no_cancel and wm_vis_ok,
		"CCR-04: 重型精英10s DR(100/80/55%)与6s清零、橄榄球豁免、冲阵1.5s保底、4★冰瓜短冻独立(T1+冰块)",
		"g=%.2f/%.2f/%.2f/%.2f fb=%.2f/%.2f cap=%s wm=%s/%s/%s/%s" % [d1, d2, d3, d4, fb1, fb2, str(cap_ok), str(wm_blocked_imm), str(wm_ok), str(wm_no_cancel), str(wm_vis_ok)])
	await r.call("_free_game", gm)


static func _test_ice_shroom_option_b_and_zomboss_guard(r: Node) -> void:
	RunData.start_brain_run("ocd", ["ice_shroom", "imitater"], "day_frontyard", "normal", 9305)
	_clear_build()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BattleClock.reset(0)

	var durs: Array[float] = []
	for st_i: int in [1, 2, 3, 4]:
		var z: ZombieBase = _spawn_z(gm, "basic", 0, 700.0)
		var ice := (load("res://scenes/plants/ice_shroom.tscn") as PackedScene).instantiate() as CherryBomb
		ice.setup(DataRegistry.get_plant("ice_shroom"), st_i, 0, 0)
		gm.add_child(ice); ice.set_process(false); ice._explode()
		durs.append(z.stun_timer)
		z.queue_free()
	var opt_b_ok: bool = absf(durs[0] - 4.0) < 0.05 and absf(durs[1] - 4.0) < 0.05 and absf(durs[2] - 5.2) < 0.05 and absf(durs[3] - 6.2) < 0.05

	# 3-star Ice Shroom + 4-star Imitater resolves to 4-star
	RunData.deck.clear()
	RunData.add_plant_card("ice_shroom", 3, true)
	RunData.add_plant_card("imitater", 4, true)
	var im_res: Dictionary = PlantGrowthService.resolve_slot_effective(RunData.deck, 1)
	var im_ok: bool = str(im_res.get("plant_id", "")) == "ice_shroom" and int(im_res.get("star", 0)) == 4

	# Zomboss continuous head freeze chain guard
	var zmb: ZombieBase = _spawn_z(gm, "dr_zomboss", 2, 975.0, true)
	var zbc: ZombossBattleController = ZombossBattleController.ensure(zmb)
	zbc._enter_state("head_idle")
	ZombossQueryHelper.on_global_freeze(gm.get_tree())
	var f1: float = zbc.stun_rem
	zbc.stun_rem = 0.5
	ZombossQueryHelper.on_global_freeze(gm.get_tree())
	var f2: float = zbc.stun_rem
	zbc.stun_rem = 0.5
	ZombossQueryHelper.on_global_freeze(gm.get_tree())
	var f3: float = zbc.stun_rem
	var zmb_guard_ok: bool = absf(f1 - 4.0) < 0.05 and absf(f2 - 1.5) < 0.05 and absf(f3 - 0.5) < 0.05

	_ok(r, opt_b_ok and im_ok and zmb_guard_ok,
		"CCR-05: 寒冰菇口径B(4.0/4.0/5.2/6.2s)、3★冰菇+4★模仿者仿制4★、僵王连续冻结防无限续控",
		"durs=%s im=%s zmb=%.2f/%.2f/%.2f" % [str(durs), str(im_ok), f1, f2, f3])
	await r.call("_free_game", gm)


static func _test_boss_real_frame_and_coverage(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9306)
	_equip_tier4()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BattleClock.reset(0)

	# Real-frame resilience break & concurrent phase/resilience cleanup
	var lord: ZombieBase = _spawn_boss(gm, "baiguling_lord", 2, 850.0, 26000.0, 3)
	lord.set_meta("force_phase_shield", true)
	lord.set_meta("trinket_icd_emp_shock", 999999)
	lord.set_meta("asc_cc_shield", 1)
	BossControlService._grant_unstoppable(lord, 1.5, "resilience")
	BossControlService._grant_unstoppable(lord, 2.0, "phase")
	BossControlService.clear_phase_unstoppable(lord)
	var keep_res: bool = BossControlService.is_unstoppable(lord) and str(lord.trait_state.get("_boss_unstoppable_kind", "")) == "resilience" and lord.stun_immune_timer > 1.0 and int(lord.get_meta("asc_cc_shield", 0)) == 1 and int(lord.get_meta("trinket_icd_emp_shock", 0)) == 999999
	BossControlService.tick_boss_control(lord, 1.6)
	var res_expired: bool = not BossControlService.is_unstoppable(lord)
	# Phase-only clear purges stun_immune_timer & global_stun_lock_until_ms
	lord.set_meta("global_stun_lock_until_ms", BattleClock.now_ms() + 5000)
	lord.stun_immune_timer = 5.0
	BossControlService._grant_unstoppable(lord, 2.0, "phase")
	BossControlService.clear_phase_unstoppable(lord)
	var ph_purged: bool = (not BossControlService.is_unstoppable(lord)) and is_equal_approx(lord.stun_immune_timer, 0.0) and (not lord.has_meta("global_stun_lock_until_ms"))

	# Real-frame 60s coverage sampling across all 4 mainline bosses
	var cov_parts: Array[String] = []
	var cov_ok: bool = true
	var dt: float = 1.0 / 60.0
	for spec: Array in [["pansidong_queen", 4000.0, 1], ["baiguling_banner", 11000.0, 2], ["baiguling_lord", 26000.0, 3], ["red_eye_tyrant", 30000.0, 3]]:
		var b: ZombieBase = _spawn_boss(gm, str(spec[0]), 1, 850.0, float(spec[1]), int(spec[2]))
		BattleClock.reset(0)
		var stun_frames: int = 0
		var butter_cd: float = 0.0
		for f: int in range(3600):
			BattleClock.tick(dt)
			butter_cd -= dt
			if butter_cd <= 0.0:
				b.apply_stun(4.8, "kernel_butter")
				butter_cd = 2.8
			BossControlService.tick_boss_control(b, dt)
			BuildCombatEngine.tick_zombie_stun(b, dt)
			if b.is_stunned:
				stun_frames += 1
		var pct: float = float(stun_frames) / 36.0
		cov_parts.append("%s=%.1f%%" % [str(spec[0]), pct])
		if pct < 40.0 or pct > 90.0:
			cov_ok = false
		b.queue_free()
	print("  [CC_COVERAGE] 4★玉米+T4专精+极寒核心 60s真实帧覆盖率: " + ", ".join(cov_parts))

	_ok(r, keep_res and res_expired and ph_purged and cov_ok,
		"CCR-06: 真实帧Boss多来源免控清理(不误清韧性/饰品ICD/A9盾)与4Boss覆盖率采样",
		"kr=%s re=%s pp=%s cov=%s" % [str(keep_res), str(res_expired), str(ph_purged), ", ".join(cov_parts)])
	await r.call("_free_game", gm)


static func _test_chomper_and_ash_antifarm(r: Node) -> void:
	RunData.start_brain_run("ocd", ["chomper", "cherry_bomb"], "day_frontyard", "normal", 9307)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BuildCombatEngine.reset_wave_counters()

	# 1) Body-size swallow rules
	var can_swallow_ok: bool = true
	for sid: String in ["disco_dancing", "frontyard_bucket_breaker", "frontyard_tackle_captain", "frost_rime_guard", "canal_sailor", "football", "bobsled"]:
		var zt: ZombieBase = _spawn_z(gm, sid, 0, 800.0, false)
		if ZombieCCResistanceCatalog.is_unswallowable(zt): can_swallow_ok = false
		zt.queue_free()
	var no_swallow_ok: bool = true
	for nid: String in ["zomboni", "catapult", "frost_ice_roller", "gargantuar", "giga_gargantuar", "baiguling_lord", "red_eye_tyrant"]:
		var znt: ZombieBase = _spawn_z(gm, nid, 0, 800.0, false)
		if not ZombieCCResistanceCatalog.is_unswallowable(znt): no_swallow_ok = false
		znt.queue_free()

	# 2) 4-star Chomper heavy-biting boss yields 0 heal / 0 sun; swallowing no_farm yields heal / 0 sun
	var ch: Chomper = (load("res://scenes/plants/chomper.tscn") as PackedScene).instantiate() as Chomper
	ch.setup(DataRegistry.get_plant("chomper"), 4, 0, 0); gm.add_child(ch); ch.set_process(false)
	ch.current_health = 50.0
	var sun0: int = gm.current_sun
	var boss: ZombieBase = _spawn_boss(gm, "red_eye_tyrant", 2, ch.position.x + 30.0, 50000.0, 3)
	ch._chomp(boss); ch._finish_chewing()
	var no_boss_farm: bool = is_equal_approx(ch.current_health, 50.0) and gm.current_sun == sun0
	var nf_minion: ZombieBase = _spawn_z(gm, "basic", 2, ch.position.x + 30.0, false)
	nf_minion.set_meta("boss_summon_no_farm", true)
	ch._chomp(nf_minion); ch._finish_chewing()
	var nf_heal_no_sun: bool = ch.current_health > 50.0 and gm.current_sun == sun0

	# 3) Ash bomb killing no_farm summons yields 0 kill-sun & 0 bomber CD reduction
	RunData.owned_items.assign(["napalm_seed"])
	BuildCombatEngine.wave_ash_kills = 0
	var sun_ash0: int = gm.current_sun
	var nf2: ZombieBase = _spawn_z(gm, "basic", 1, 500.0, false)
	nf2.set_meta("boss_summon_no_farm", true); nf2.current_health = 10.0
	var cb: CherryBomb = (load("res://scenes/plants/cherry_bomb.tscn") as PackedScene).instantiate() as CherryBomb
	cb.setup(DataRegistry.get_plant("cherry_bomb"), 1, 0, 0); cb.position = nf2.position; gm.add_child(cb); cb.set_process(false)
	cb._explode()
	var ash_nf_ok: bool = (not is_instance_valid(nf2) or not nf2.is_active) and BuildCombatEngine.wave_ash_kills == 0 and gm.current_sun == sun_ash0

	_ok(r, can_swallow_ok and no_swallow_ok and no_boss_farm and nf_heal_no_sun and ash_nf_ok,
		"CCR-07: 大嘴花严格按体型吞噬(含迪斯科/禁载具巨人Boss)、重咬Boss零收益、召唤物回血不产阳、灰烬召唤物不返阳",
		"sw=%s nsw=%s nbf=%s nf=%s ash=%s" % [str(can_swallow_ok), str(no_swallow_ok), str(no_boss_farm), str(nf_heal_no_sun), str(ash_nf_ok)])
	await r.call("_free_game", gm)


static func _test_garlic_and_displacement_exempt(r: Node) -> void:
	RunData.start_brain_run("ocd", ["garlic"], "day_frontyard", "normal", 9308)
	RunModifierHelper.add_duo(RunData, "duo_garlic_vortex")
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BattleClock.reset(0)

	# 1) 4-star Garlic crushed by armored frost_ice_roller dies, no divert, leaves 18% vuln, NO toxic cloud
	var g4: Garlic = (load("res://scenes/plants/garlic.tscn") as PackedScene).instantiate() as Garlic
	g4.setup(DataRegistry.get_plant("garlic"), 4, 0, 0); g4.grid_pos = Vector2i(4, 2)
	g4.position = gm.grid_manager.grid_to_world(2, 4); gm.add_child(g4); gm.grid_manager.place_plant(g4, 2, 4)
	var bystander: ZombieBase = _spawn_z(gm, "basic", 2, g4.position.x + 60.0)
	var b_hp0: float = bystander.current_health
	var rol: ZombieBase = _spawn_z(gm, "frost_ice_roller", 2, g4.position.x + 30.0)
	ZombieFrostRoller.on_before_bite(rol, g4)
	var crush_ok: bool = (not is_instance_valid(g4) or not g4.is_active) and rol.row == 2 \
		and is_equal_approx(ZombieCCResistanceService.get_vuln_mult(rol), 1.18) and is_equal_approx(bystander.current_health, b_hp0)

	# 2) Ranged attack does NOT trigger Garlic vuln
	var g3: Garlic = (load("res://scenes/plants/garlic.tscn") as PackedScene).instantiate() as Garlic
	g3.setup(DataRegistry.get_plant("garlic"), 3, 0, 0); g3.grid_pos = Vector2i(3, 1)
	g3.position = gm.grid_manager.grid_to_world(1, 3); gm.add_child(g3); gm.grid_manager.place_plant(g3, 1, 3)
	var r_att: ZombieBase = _spawn_z(gm, "basic", 1, g3.position.x + 300.0)
	r_att.set_meta("_is_ranged_attack", true); g3.take_damage(10.0, r_att); r_att.remove_meta("_is_ranged_attack")
	var no_ranged_vuln: bool = is_equal_approx(ZombieCCResistanceService.get_vuln_mult(r_att), 1.0) and r_att.row == 1

	# 3) Independent vuln slots: 4★ Garlic (1.18 / 6s) + Duo Vortex (1.25 / 4.5s)
	var slot_z: ZombieBase = _spawn_z(gm, "basic", 3, 800.0)
	ZombieCCResistanceService.apply_vuln_slot(slot_z, "garlic", 1.18, 6000)
	ZombieCCResistanceService.apply_vuln_slot(slot_z, "duo_vortex", 1.25, 4500)
	BattleClock.advance_ms(4000); var vm_4s: float = ZombieCCResistanceService.get_vuln_mult(slot_z)
	BattleClock.advance_ms(1000); var vm_5s: float = ZombieCCResistanceService.get_vuln_mult(slot_z)
	var slot_ok: bool = is_equal_approx(vm_4s, 1.25) and is_equal_approx(vm_5s, 1.18)

	# 4) Boss house breach bypasses Door Latch & Immortal Charm
	RunData.owned_items.assign(["iron_door_latch", "immortal_brain_charm"])
	RunModifierHelper.set_mod(RunData, VitalityItemEffects.MOD_IMMORTAL_CHARGES, 1)
	gm.lives = 5; RunData.run_lives = 5
	var boss_b: ZombieBase = _spawn_boss(gm, "red_eye_tyrant", 2, 30.0, 30000.0, 3)
	boss_b._reach_house()
	var breach_ok: bool = BossEscapeService.get_battle_outcome(gm) == "defeat" or int(gm.lives) < 5

	_ok(r, crush_ok and no_ranged_vuln and slot_ok and breach_ok,
		"CCR-08: 4★大蒜被压路王碾死留18%易伤不放毒雾、远程不误触、易伤独立分槽、Boss进屋绕过门闩/金脑",
		"cr=%s nr=%s sl=%.2f->%.2f br=%s" % [str(crush_ok), str(no_ranged_vuln), vm_4s, vm_5s, str(breach_ok)])
	await r.call("_free_game", gm)


static func _test_ui_and_popup_throttle(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9309)
	BattleClock.reset(0)
	var t_rol: String = ZombieCCResistanceUi.format_intel_bbcode("frost_ice_roller", false)
	var t_ty: String = ZombieCCResistanceUi.format_intel_bbcode("red_eye_tyrant", true)
	var t_lord: String = ZombieCCResistanceUi.format_intel_bbcode("baiguling_lord", true)
	var t_dis: String = ZombieCCResistanceUi.format_intel_bbcode("disco_dancing", false)
	var t_bas: String = ZombieCCResistanceUi.format_intel_bbcode("basic", false)
	var ui_ok: bool = ("寒抗·极" in t_rol) and ("破轮后" in t_rol) and ("不可吞噬" in t_rol) \
		and ("寒抗·中" in t_ty) and ("晕抗·高" in t_ty) and ("稳重·极" in t_ty) \
		and ("破甲后" in t_lord) and (not ("不可吞噬" in t_dis)) and (t_bas == "")

	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var rol: ZombieBase = _spawn_z(gm, "frost_ice_roller", 0, 800.0)
	var p1: bool = ZombieCCResistanceUi.try_spawn_resist_popup(rol, "frost")
	BattleClock.advance_ms(3000)
	var p2: bool = ZombieCCResistanceUi.try_spawn_resist_popup(rol, "frost")
	BattleClock.advance_ms(2100)
	var p3: bool = ZombieCCResistanceUi.try_spawn_resist_popup(rol, "frost")
	var pop_ok: bool = p1 and (not p2) and p3

	_ok(r, ui_ok and pop_ok,
		"CCR-09: 图鉴/敌情抗性标签(寒抗/晕抗/稳重/破甲降抗/不可吞噬)完整且战中弹字>=5s限频",
		"ui=%s pop=%s/%s/%s" % [str(ui_ok), str(p1), str(p2), str(p3)])
	await r.call("_free_game", gm)
