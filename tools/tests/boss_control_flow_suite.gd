extends RefCounted
class_name BossControlFlowSuite

## 主线 4 位移动 Boss 取消硬超时、新移速、控制专精、强控升级、霸体韧性、冻裂与防刷回归套件


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _spawn_boss(gm: GameManager, zid: String, row: int, x: float, total_hp: float, act_i: int = 1, travel: bool = false) -> ZombieBase:
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.is_boss = true; zb.row = row
	if travel: zb.set_meta("_travel_boss", true)
	zb.position = Vector2(x, GridManager.GRID_START_Y + (float(row) + 0.5) * GridManager.CELL_SIZE.y)
	zb.setup(DataRegistry.get_zombie(zid))
	gm.add_child(zb); zb.set_process(false)
	zb.current_armor_health = 0.0; zb.current_health = total_hp
	zb.set_meta("affix_max_hp", total_hp); zb.set_meta("affix_max_armor", 0.0)
	var cfg: BossSkillConfig = BossSkillConfig.resolve_debug_boss(act_i, zid, DataRegistry.get_theme("day_frontyard"))
	var ctrl: BossFsmController = BossFsmController.attach_to_boss(zb, null, cfg)
	if ctrl != null: ctrl.set_process(false); ctrl._max_total_hp = total_hp; ctrl._hp_locked = true
	return zb


static func _clear_ctrl_build() -> void:
	RunData.owned_items.clear(); RunData.boss_relics.clear(); RunData.run_upgrades.clear()
	RunData.deck.clear(); RunData.battle_loadout.clear()


static func _equip_tier4_build() -> void:
	_clear_ctrl_build()
	RunData.add_plant_card("ice_shroom", 3, true)
	RunData.add_plant_card("kernel_pult", 3, true)
	RunData.add_plant_card("snow_pea", 2, true)
	RunData.add_plant_card("winter_melon", 2, true)
	RunData.owned_items.assign(["butter_jar", "shatter_prism", "frost_core"])
	RunData.boss_relics.assign(["relic_butter_crown"])


static func _equip_tier3_build() -> void:
	_clear_ctrl_build()
	RunData.add_plant_card("ice_shroom", 2, true)
	RunData.add_plant_card("snow_pea", 2, true)
	RunData.add_plant_card("winter_melon", 2, true)
	RunData.owned_items.assign(["butter_jar", "shatter_prism", "frost_core"])


static func run(r: Node) -> void:
	print("\n--- [BossControlFlow] 取消超时/移速/控制专精/霸体韧性/冻裂/防刷 ---")
	await _test_timeout_and_speeds(r)
	await _test_remote_stun_freeze_and_interrupt(r)
	await _test_mastery_tiers_and_stun_upgrade(r)
	await _test_resilience_unstoppable_and_phase_break(r)
	await _test_frost_fracture_isolation_and_order(r)
	await _test_summon_antifarm_and_stalemate_ui(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_timeout_and_speeds(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9101)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BattleClock.reset(0)
	var no_to_ok: bool = true; var info: String = ""
	for zid: String in ["pansidong_queen", "baiguling_banner", "baiguling_lord", "red_eye_tyrant"]:
		var zb: ZombieBase = _spawn_boss(gm, zid, 2, 900.0, 10000.0)
		BattleClock.reset(0); BossEscapeService.tick_boss_timer(zb, 0.016)
		BattleClock.advance_ms(200000)
		if BossEscapeService.tick_boss_timer(zb, 0.016) or not BossEscapeService.has_breach_penalty(zb):
			no_to_ok = false; info += zid + " "
		zb.queue_free()
	var zmb: ZombieBase = _spawn_boss(gm, "dr_zomboss", 2, 975.0, 20000.0, 4)
	BattleClock.reset(0); zmb.trait_state["_boss_timer_start_sec"] = 0.0
	BattleClock.advance_ms(181000)
	var zmb_to: bool = BossEscapeService.tick_boss_timer(zmb, 0.016)
	var trv: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 900.0, 4000.0, 1, true)
	BattleClock.reset(0); BossEscapeService.tick_boss_timer(trv, 0.016)
	BattleClock.advance_ms(151000)
	var trv_to: bool = BossEscapeService.tick_boss_timer(trv, 0.016)
	_ok(r, no_to_ok and zmb_to and trv_to, "BCF-01: 主线4移动Boss 200s不超时且保留进屋重罚，僵王180s与旅行150s照常超时", info)

	var want_spd := {"pansidong_queen": 15.30, "baiguling_banner": 16.00, "baiguling_lord": 14.25, "red_eye_tyrant": 13.50}
	var spd_ok: bool = true; var s_dbg: String = ""
	for zid: String in want_spd:
		var zd: ZombieData = DataRegistry.get_zombie(zid)
		var got: float = zd.speed * EarlyBossCatalog.absolute_speed_mult(zid, {}, "normal")
		if absf(got - float(want_spd[zid])) > 0.05:
			spd_ok = false; s_dbg += "%s=%.2f " % [zid, got]
	var trv_spd: float = DataRegistry.get_zombie("baiguling_banner").speed * EarlyBossCatalog.absolute_speed_mult("baiguling_banner", {"travel_mode": true, "boss_speed_mult": 0.78}, "normal")
	var m: ZombieBase = _spawn_boss(gm, "baiguling_banner", 2, 850.0, 11000.0, 2)
	var m_ctrl: BossFsmController = m.get_node_or_null("BossFsmController") as BossFsmController
	m.speed_factors.clear_factor("boss_enter")
	m.current_health = 2000.0; m_ctrl._update_phase()
	var m_p3_ok: bool = m_ctrl.get_phase() == 3 and is_equal_approx(m.speed_factors.get_product(), 1.25)
	_ok(r, spd_ok and absf(trv_spd - 19.50) < 0.05 and m_p3_ok, "BCF-02: 主线4Boss P1降速(15.3/16/14.25/13.5)、元帅P3限1.25×、旅行不受影响", s_dbg + "trv=%.2f" % trv_spd)
	await r.call("_free_game", gm)


static func _test_remote_stun_freeze_and_interrupt(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9102)
	_clear_ctrl_build()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 850.0, 4000.0, 1)
	var ctrl: BossFsmController = q.get_node_or_null("BossFsmController") as BossFsmController
	ctrl.fsm.request_state("advance"); ctrl.fsm.advance(0.0)
	q.apply_stun(2.0, "kernel_butter")
	var adv_slow: float = BossControlService.tick_fsm_frame(ctrl, q, 1.0)
	q.is_stunned = false; q.stun_timer = 0.0; q.stun_immune_timer = 0.0
	ctrl.fsm.request_state("skill_cast", {"skill_id": "silk_bind_matrix"}); ctrl.fsm.advance(0.0)
	q.apply_stun(2.0, "kernel_butter")
	var prep_frozen: float = BossControlService.tick_fsm_frame(ctrl, q, 1.0)
	var int_ok: bool = q.apply_stun(4.0, "ice_shroom") and ctrl.get_state_id() == "advance" and not q.speed_factors._factors.has("boss_cast")
	_ok(r, is_equal_approx(adv_slow, 0.20) and is_equal_approx(prep_frozen, 0.0) and int_ok, "BCF-03: 普通晕冷却降速20%并冻结前摇，T3寒冰菇打断prepare并解除boss_cast锁", "adv=%.2f pf=%.2f int=%s" % [adv_slow, prep_frozen, str(int_ok)])
	await r.call("_free_game", gm)


static func _test_mastery_tiers_and_stun_upgrade(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9103)
	_clear_ctrl_build()
	var m0: Dictionary = BossControlService.get_control_mastery(RunData)
	RunData.boss_relics.assign(["relic_butter_crown"])
	var m_single_relic: Dictionary = BossControlService.get_control_mastery(RunData)
	_equip_tier3_build()
	var m3: Dictionary = BossControlService.get_control_mastery(RunData)
	_equip_tier4_build()
	var m4: Dictionary = BossControlService.get_control_mastery(RunData)
	_ok(r, int(m0["tier"]) == 0 and int(m_single_relic["tier"]) <= 1 and int(m3["tier"]) == 3 and is_equal_approx(float(m3["dur_mult"]), 0.60) and is_equal_approx(float(m3["imm_sec"]), 0.8) and is_equal_approx(float(m3["fracture_pct"]), 0.03) and int(m4["tier"]) == 4 and is_equal_approx(float(m4["dur_mult"]), 0.65) and is_equal_approx(float(m4["imm_sec"]), 0.5) and is_equal_approx(float(m4["fracture_pct"]), 0.04), "BCF-04: 控制专精5档门槛严格，单圣物不可解锁Tier3/4", "t0=%d sr=%d t3=%d t4=%d" % [int(m0["tier"]), int(m_single_relic["tier"]), int(m3["tier"]), int(m4["tier"])])

	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 850.0, 4000.0, 1)
	var ctrl: BossFsmController = q.get_node_or_null("BossFsmController") as BossFsmController
	var s1: bool = q.apply_stun(1.75, "butter_passive")
	var s2: bool = q.apply_stun(4.8, "kernel_butter")
	var t_after_t2: float = q.stun_timer
	var no_same: bool = not q.apply_stun(4.8, "kernel_butter")
	var no_down: bool = not q.apply_stun(1.75, "butter_passive")
	ctrl.fsm.request_state("skill_cast", {"skill_id": "silk_bind_matrix"}); ctrl.fsm.advance(0.0)
	var t3_up: bool = q.apply_stun(4.0, "ice_shroom") and is_equal_approx(q.stun_timer, t_after_t2) and ctrl.get_state_id() == "advance"
	# Test ice piercing normal immune window on Tier 3+
	q.is_stunned = false; q.stun_timer = 0.0; q.stun_immune_timer = 0.7
	var no_t2_pierce: bool = not q.apply_stun(4.8, "kernel_butter")
	var t3_pierce: bool = q.apply_stun(4.0, "ice_shroom")
	_ok(r, s1 and s2 and no_same and no_down and t3_up and no_t2_pierce and t3_pierce, "BCF-05: 强控升级(T1→T2→T3不叠时且打断)、禁同级/低级覆写、高级专精冰菇穿普通免控", "s=%s/%s ns=%s nd=%s u3=%s p=%s/%s" % [str(s1), str(s2), str(no_same), str(no_down), str(t3_up), str(no_t2_pierce), str(t3_pierce)])
	await r.call("_free_game", gm)


static func _test_resilience_unstoppable_and_phase_break(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9104)
	_equip_tier4_build()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var b: ZombieBase = _spawn_boss(gm, "baiguling_lord", 2, 850.0, 26000.0, 3)
	b.set_meta("force_phase_shield", true)
	# Mechanic stuns excluded from resilience & fracture
	b.apply_stun(2.0, "phase_break")
	BossControlService.tick_boss_control(b, 5.0)
	var mech_excl: bool = is_equal_approx(float(b.trait_state.get("_boss_resilience_acc", 0.0)), 0.0) and is_equal_approx(float(b.trait_state.get("_boss_fracture_acc", 0.0)), 0.0)
	b.is_stunned = false; b.stun_timer = 0.0; b.stun_immune_timer = 0.0
	b.apply_stun(20.0, "kernel_butter")
	for _i: int in range(12):
		BossControlService.tick_boss_control(b, 1.0)
	var unstop_ok: bool = BossControlService.is_unstoppable(b) and (not b.is_stunned) and (not b.apply_stun(4.0, "ice_shroom"))
	b.apply_slow(0.5, 2.0)
	var slow_allowed: bool = b.is_slowed
	# Advance past 1.5s unstoppable + 3s free time -> decay 2s/s
	BossControlService.tick_boss_control(b, 1.6)
	b.trait_state["_boss_resilience_acc"] = 8.0; b.trait_state["_boss_free_t"] = 3.0
	BossControlService.tick_boss_control(b, 1.0)
	var decay_ok: bool = is_equal_approx(float(b.trait_state.get("_boss_resilience_acc", 0.0)), 6.0)

	# Phase break split: Lord ignores fsm_phase, breaks on phase_shield; keeps fracture_acc; clears on shield break
	b.stun_immune_timer = 0.0; b.is_stunned = false; b.stun_timer = 0.0
	b.trait_state["_boss_resilience_acc"] = 5.0; b.trait_state["_boss_fracture_acc"] = 4.0
	b.apply_stun(4.0, "kernel_butter")
	BossControlService.on_phase_break(b, "fsm_phase", 2)
	var lord_ign_fsm: bool = b.is_stunned and (not BossControlService.is_unstoppable(b))
	BossControlService.on_phase_break(b, "phase_shield", 2)
	var lord_brk_sh: bool = (not b.is_stunned) and BossControlService.is_unstoppable(b) and is_equal_approx(float(b.trait_state.get("_boss_resilience_acc", -1.0)), 0.0) and is_equal_approx(float(b.trait_state.get("_boss_fracture_acc", -1.0)), 4.0)
	BossControlService.clear_phase_unstoppable(b)
	var cleared_ok: bool = not BossControlService.is_unstoppable(b)
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 850.0, 4000.0, 1)
	q.apply_stun(4.0, "kernel_butter")
	BossControlService.on_phase_break(q, "fsm_phase", 2)
	var q_brk_fsm: bool = (not q.is_stunned) and BossControlService.is_unstoppable(q)
	_ok(r, mech_excl and unstop_ok and slow_allowed and decay_ok, "BCF-06: 12s韧性挣脱1.5s霸体拒T3允许减速，3s后2s/s衰减，机制硬直排除", "me=%s un=%s sl=%s dc=%s" % [str(mech_excl), str(unstop_ok), str(slow_allowed), str(decay_ok)])
	_ok(r, lord_ign_fsm and lord_brk_sh and cleared_ok and q_brk_fsm, "BCF-07: 大将仅70/35护盾解控、蛛母65/30解控、破盾清霸体且保留冻裂累计", "ig=%s sh=%s cl=%s qb=%s" % [str(lord_ign_fsm), str(lord_brk_sh), str(cleared_ok), str(q_brk_fsm)])
	await r.call("_free_game", gm)


static func _test_frost_fracture_isolation_and_order(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 9105)
	_equip_tier4_build()
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var ty: ZombieBase = _spawn_boss(gm, "red_eye_tyrant", 2, 850.0, 30000.0, 3)
	ty.set_meta("garlic_vuln_until", BattleClock.now_ms() + 10000); ty.set_meta("garlic_vuln_mult", 2.0)
	ty.apply_slow(0.5, 10.0); ty.apply_stun(25.0, "kernel_butter")
	var hp0: float = ty.current_health
	for _i: int in range(6):
		BossControlService.tick_boss_control(ty, 1.0)
	var dmg1: float = hp0 - ty.current_health
	var iso_ok: bool = absf(dmg1 - 1200.0) < 2.0
	for _i: int in range(6):
		BossControlService.tick_boss_control(ty, 1.0)
	var dmg2: float = hp0 - ty.current_health - dmg1
	var order_ok: bool = absf(dmg2 - 1200.0) < 2.0 and BossControlService.is_unstoppable(ty)
	_ok(r, iso_ok and order_ok, "BCF-08: 冻裂4%隔离全部易伤(精准1200)且第12s先结算第2次冻裂再触发挣脱", "d1=%.1f d2=%.1f un=%s" % [dmg1, dmg2, str(BossControlService.is_unstoppable(ty))])
	await r.call("_free_game", gm)


static func _test_summon_antifarm_and_stalemate_ui(r: Node) -> void:
	RunData.start_brain_run("warlord", ["peashooter"], "day_frontyard", "normal", 9106)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var lord: ZombieBase = _spawn_boss(gm, "baiguling_lord", 2, 850.0, 26000.0, 3)
	lord.set_meta("force_phase_shield", true)
	var ps: Dictionary = BossPhaseShieldHelper._get_state(lord)
	BossPhaseShieldHelper._activate_shield(lord, lord.get_node("BossFsmController"), ps, 2, 26000.0)
	var esc_ids: Array = (ps.get("escort_ids", []) as Array).duplicate()
	var k0: int = RunData.total_zombies_killed
	var g0: int = RunData.gold
	var esc_flagged: bool = not esc_ids.is_empty()
	var esc_node_sun: int = 0
	for z_v: Variant in gm.get_tree().get_nodes_in_group("zombies").duplicate():
		var oz: ZombieBase = z_v as ZombieBase
		if oz != null and (oz.get_instance_id() in esc_ids):
			esc_flagged = esc_flagged and BossControlService.is_non_farm_summon(oz)
			esc_node_sun += WarlordEconomyHelper.calc_kill_drop_sun(oz, RunData)
			oz.take_damage(999999.0, "true")
	var no_farm_ok: bool = esc_flagged and esc_node_sun == 0 and RunData.total_zombies_killed == k0 and RunData.gold == g0
	var broke_ok: bool = not BossPhaseShieldHelper.is_shield_active(lord)
	_ok(r, no_farm_ok and broke_ok, "BCF-09: 阶段护卫补防刷标记且不计击杀/军阀产阳，但击杀仍正常触发破盾", "nf=%s br=%s k=%d/%d" % [str(no_farm_ok), str(broke_ok), k0, RunData.total_zombies_killed])

	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 850.0, 4000.0, 1)
	BattleClock.reset(0); BossEscapeService.tick_boss_timer(q, 0.016)
	BattleClock.advance_ms(83000)
	var ws: Dictionary = BossHpBarFx.get_warning_state(q)
	var pre_push_ok: bool = float(ws.get("pre_push_u", 0.0)) > 0.2 and (not bool(ws.get("warn", true)))
	q.trait_state["_boss_strong_push"] = true
	BossControlService.tick_stalemate(q, 1.0)
	BossControlService.tick_stalemate(q, 90.0)
	var stale_ok: bool = bool(q.trait_state.get("_stalemate_warned", false))
	_ok(r, pre_push_ok and stale_ok, "BCF-10: 强攻前10s金橙预警脉冲且无超时红闪，90s无进展触发僵持提示", "pp=%.2f st=%s" % [float(ws.get("pre_push_u", 0.0)), str(stale_ok)])
	await r.call("_free_game", gm)
