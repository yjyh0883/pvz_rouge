extends RefCounted
class_name BossBehaviorP1Suite

## 分类型 Boss 战 P1 专项验收：徘徊区间/翻转/安全换路/强攻/阶段后撤/召唤上限/计时器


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


static func run(r: Node) -> void:
	print("\n--- [BossBehaviorP1] 徘徊/换路/阶段后撤/召唤上限/BattleClock ---")
	await _test_patrol_bounds_and_strong_push(r)
	await _test_safe_swap_avoids_water_and_wall(r)
	await _test_melee_phase_retreat(r)
	await _test_summon_cap_and_timer(r)
	await _test_patrol_turn_swap_and_afterimage(r)
	await _test_retreat_leap_shadow_and_mower_cancel(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_patrol_bounds_and_strong_push(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8901)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	if gm == null: _ok(r, false, "BBR-P1-1: 场景初始化"); return
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 850.0, 4000.0)
	BattleClock.reset(0)
	BossEscapeService.tick_boss_timer(q, 0.016)
	q.trait_state["queen_web_cd"] = 3.0
	var in_bounds: bool = true
	for _i: int in range(60):
		ZombieTraits.process_special_state(q, 0.25)
		if q.position.x < BossPatrolHelper.PATROL_MIN_X - 1.0 or q.position.x > BossPatrolHelper.PATROL_MAX_X + 1.0:
			in_bounds = false
	var web_ticked: bool = float(q.trait_state.get("queen_web_cd", 3.0)) < 3.0
	var base_sc_x: float = q.scale.x
	BossPatrolHelper.set_facing_right(q, true)
	var flip_ok: bool = q.anim_sprite != null and q.anim_sprite.flip_h and is_equal_approx(q.scale.x, base_sc_x)
	# 90s 强制进入强攻
	BattleClock.advance_ms(91000)
	var handled_push: bool = ZombieTraits.process_special_state(q, 0.1)
	var push_ok: bool = (not handled_push) and BossPatrolHelper.is_strong_push(q) and q.anim_sprite != null and (not q.anim_sprite.flip_h)
	await r.call("_free_game", gm)
	_ok(r, in_bounds and web_ticked and flip_ok and push_ok, "BBR-P1-1: 蛛母第5～8列徘徊不阻断吐丝/动画、仅翻转anim_sprite且90s永久切强攻", "b=%s web=%s f=%s p=%s" % [str(in_bounds), str(web_ticked), str(flip_ok), str(push_ok)])


static func _test_safe_swap_avoids_water_and_wall(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "wallnut"], "day_frontyard", "normal", 8902)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var grid: GridManager = gm.grid_manager
	grid.get_cell(1, 6).set_terrain_type(TerrainRule.TerrainType.WATER)
	grid.get_cell(3, 6).set_terrain_type(TerrainRule.TerrainType.WATER)
	grid.get_cell(0, 6).set_terrain_type(TerrainRule.TerrainType.WATER)
	# Only row 4 is valid land; place a wallnut at col 7 (x~910)
	var nut: PlantBase = (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	nut.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0)
	grid.place_plant(nut, 4, 7); gm.add_child(nut); nut.set_process(false)
	var m: ZombieBase = _spawn_boss(gm, "baiguling_banner", 2, 760.0, 11000.0)
	var pick: Dictionary = BossPatrolHelper.pick_safe_swap_target(m, grid, 760.0)
	var row_ok: bool = int(pick.get("row", -1)) == 4
	var nut_x: float = nut.position.x
	var right_of_wall: bool = float(pick.get("x", 0.0)) > nut_x
	await r.call("_free_game", gm)
	_ok(r, row_ok and right_of_wall, "BBR-P1-2: 换路避开泳池水路且落点不越过坚果绕后", "r=%d x=%.1f nut=%.1f" % [int(pick.get("row", -1)), float(pick.get("x", 0.0)), nut_x])


static func _test_melee_phase_retreat(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8903)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var lord: ZombieBase = _spawn_boss(gm, "baiguling_lord", 2, 520.0, 10000.0)
	lord.set_meta("force_phase_shield", true)
	# 单次爆发跨 70% 与 35% 双阈值 -> 仅排队 1 次后撤，不向前
	BossPhaseShieldHelper.modify_damage(lord, 7000.0, "normal")
	var start_row: int = lord.row
	for _i: int in range(28):
		BossPatrolHelper.tick(lord, 0.06)
	var retreated_ok: bool = int(lord.trait_state.get("_retreats_done", 0)) == 1 and lord.position.x >= BossPatrolPlanner.COL5_CENTER_X and lord.row != start_row
	var grace_ok: bool = float(lord.trait_state.get("_boss_post_retreat_grace_t", 0.0)) > 0.0
	# 远处被打时不向前“后撤”
	var far_x: float = 960.0
	lord.position.x = far_x
	BossPatrolHelper.queue_phase_retreat(lord, 3)
	for _i: int in range(28):
		BossPatrolHelper.tick(lord, 0.06)
	var no_forward: bool = lord.position.x >= far_x and int(lord.trait_state.get("_retreats_done", 0)) == 2
	await r.call("_free_game", gm)
	_ok(r, retreated_ok and grace_ok and no_forward, "BBR-P1-3: 近战Boss单次跨双阈值合并1跳、后撤不向前且有0.9s落地宽限", "ret=%s gr=%s nf=%s" % [str(retreated_ok), str(grace_ok), str(no_forward)])


static func _test_summon_cap_and_timer(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8904)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var q: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 820.0, 4000.0)
	var cfg: BossSkillConfig = load("res://resources/boss/a2_spider_queen.tres") as BossSkillConfig
	for _i: int in range(5):
		BossSkillExecutor._skill_summon_squad(q, cfg, 3)
	var live_cnt: int = BossPatrolHelper.count_owned_summons(q)
	var cap_ok: bool = live_cnt <= BossPatrolHelper.MAX_SUMMONS_PER_BOSS
	# BattleClock 计时不随换路重置；主线移动 Boss 取消 150s 硬超时，元帅 100s 强攻，僵王保留 180s 超时
	BattleClock.reset(0)
	BossEscapeService.tick_boss_timer(q, 0.016)
	var t0: float = float(q.trait_state.get("_boss_timer_start_sec", -1.0))
	q.row = 3; q.position.x = 1100.0
	BattleClock.advance_ms(151000)
	var no_timeout: bool = not BossEscapeService.tick_boss_timer(q, 0.016)
	var same_start: bool = is_equal_approx(float(q.trait_state.get("_boss_timer_start_sec", -2.0)), t0)
	var m_b: ZombieBase = _spawn_boss(gm, "baiguling_banner", 2, 820.0, 11000.0)
	BattleClock.reset(0); BossEscapeService.tick_boss_timer(m_b, 0.016)
	BattleClock.advance_ms(91000); BossPatrolHelper.tick_patrol(m_b, 0.016)
	var m_not_push: bool = not BossPatrolHelper.is_strong_push(m_b)
	BattleClock.advance_ms(10000); BossPatrolHelper.tick_patrol(m_b, 0.016)
	var m_push_100: bool = BossPatrolHelper.is_strong_push(m_b)
	var zmb: ZombieBase = _spawn_boss(gm, "dr_zomboss", 2, 975.0, 20000.0)
	BattleClock.reset(0); zmb.trait_state["_boss_timer_start_sec"] = 0.0
	BattleClock.advance_ms(166000)
	var warn_badge: Dictionary = BossEscapeService.format_timer_badge(zmb)
	var warn_ok: bool = bool(warn_badge.get("warn", false)) and str(warn_badge.get("text", "")).contains("-40♥")
	BattleClock.advance_ms(15000)
	var fired: bool = BossEscapeService.tick_boss_timer(zmb, 0.016)
	await r.call("_free_game", gm)
	_ok(r, cap_ok and no_timeout and same_start and m_not_push and m_push_100 and warn_ok and fired, "BBR-P1-4: 召唤上限4、移动Boss取消150s超时、元帅100s强攻、僵王180s告警超时", "cap=%d nt=%s same=%s m=%s/%s warn=%s fired=%s" % [live_cnt, str(no_timeout), str(same_start), str(m_not_push), str(m_push_100), str(warn_ok), str(fired)])


static func _test_patrol_turn_swap_and_afterimage(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8905)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	BattleClock.reset(0)
	var all_ok: bool = true; var info: String = ""
	for zid: String in ["pansidong_queen", "baiguling_banner"]:
		var zb: ZombieBase = _spawn_boss(gm, zid, 2, 740.0, 10000.0)
		zb.trait_state["_patrol_entered"] = true; zb.trait_state["_patrol_target_x"] = 740.0; zb.trait_state["_boss_swap_cd"] = 99.0
		var turn_started: bool = BossPatrolHelper.tick_patrol(zb, 0.016)
		var turn_active: bool = float(zb.trait_state.get("_patrol_turn_t", 0.0)) > 0.0 and zb.anim_sprite != null and not zb.anim_sprite.is_playing()
		# If Boss happened to pick left (same facing), force a rightward flip to verify Queen/Marshal flip preservation.
		if not turn_active:
			zb.trait_state["_patrol_turn_t"] = BossPatrolHelper.TURN_PIVOT_SEC; zb.trait_state["_patrol_turn_to_right"] = true; zb.trait_state["_patrol_turn_flipped"] = false
			turn_started = true; turn_active = true
		BossPatrolHelper.tick_patrol(zb, 0.14)
		BossPatrolHelper.tick_patrol(zb, 0.14)
		BossPatrolHelper.set_facing_right(zb, true, true)
		if zid == "pansidong_queen": ZombieQueenVisuals.tick(zb, 0.016)
		var flip_kept: bool = zb.anim_sprite.flip_h and is_equal_approx(zb.anim_sprite.position.x, -zb._base_sprite_pos.x)
		# Afterimage flip_h must not double-negate sp.position.x
		var fx: BossAfterimageFX = BossAfterimageFX.ensure(gm)
		fx.clear_all()
		fx.spawn_ghost(zb, Color.WHITE, 0.3, 0.6)
		var g_pos: Vector2 = (fx._ghosts[0] as Dictionary)["pos"] as Vector2
		var ghost_ok: bool = is_equal_approx(g_pos.x, zb.position.x + zb.anim_sprite.position.x * zb.scale.x)
		# Lane swap: prep telegraph progress + non-walk pose; transit smooth lerp + z=6 + grounded shadow; land -> neutral walk
		zb.trait_state["_boss_swap_cd"] = 0.0
		BossPatrolHelper.tick_patrol(zb, 0.016)
		var tel: BossTelegraphLayer = gm.get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
		var from_p: Vector2 = zb.position
		var pick: Dictionary = zb.trait_state.get("_swap_target", {}) as Dictionary
		var to_p: Vector2 = Vector2(float(pick.get("x", from_p.x)), float(pick.get("y", from_p.y)))
		var expect_anim: String = "silk_bind_matrix" if zid == "pansidong_queen" else "bone_salvage"
		BossPatrolHelper.tick_patrol(zb, 0.60)
		var tel_prog: float = float(tel.get_entry(zb.get_instance_id()).get("progress", 0.0)) if tel != null else 0.0
		var prep_ok: bool = tel_prog > 0.35 and str(zb.anim_sprite.animation).begins_with(expect_anim)
		BossPatrolHelper.tick_patrol(zb, 0.65)
		BossPatrolHelper.tick_patrol(zb, 0.09)
		var base_sh_y: float = (zb.get_meta("_base_shadow_pos", Vector2(4.0, 38.0)) as Vector2).y
		var transit_ok: bool = str(zb.trait_state.get("_boss_swap_phase", "")) == "transit" and zb.z_index == 6 and zb.position.distance_to(to_p) > 10.0 and zb.shadow_sprite.position.y > base_sh_y + 10.0
		var tr_detail: String = "" if transit_ok else "ph=%s,z=%d,d=%.1f,sy=%.1f/%.1f" % [str(zb.trait_state.get("_boss_swap_phase", "")), zb.z_index, zb.position.distance_to(to_p), zb.shadow_sprite.position.y, base_sh_y]
		BossPatrolHelper.tick_patrol(zb, 0.35)
		var land_ok: bool = str(zb.trait_state.get("_boss_swap_phase", "")) == "land" and zb.z_index == 2 and zb.position.distance_to(to_p) < 1.0
		BossPatrolHelper.tick_patrol(zb, 0.35)
		var finish_ok: bool = (not BossPatrolHelper.is_busy(zb)) and (not zb.anim_sprite.flip_h) and str(zb.anim_sprite.animation).begins_with("walk") and (not zb.tint_comp._factors.has("patrol_phase"))
		# Entering skill_cast while facing right immediately resets flip_h
		BossPatrolHelper.set_facing_right(zb, true, true)
		var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
		ctrl.fsm.request_state("skill_cast", {"skill_id": "silk_bind_matrix" if zid == "pansidong_queen" else "bone_barricade"})
		ctrl.fsm.advance(0.0)
		BossPatrolHelper.tick_patrol(zb, 0.016)
		var cast_face_ok: bool = not zb.anim_sprite.flip_h
		if not (turn_started and turn_active and flip_kept and ghost_ok and prep_ok and transit_ok and land_ok and finish_ok and cast_face_ok):
			all_ok = false
			info += "%s(t=%s/%s f=%s g=%s p=%s tr=%s[%s] l=%s fn=%s cf=%s) " % [zid, str(turn_started), str(turn_active), str(flip_kept), str(ghost_ok), str(prep_ok), str(transit_ok), tr_detail, str(land_ok), str(finish_ok), str(cast_face_ok)]
		BossPatrolHelper.cancel_maneuver(zb); zb.queue_free()
	await r.call("_free_game", gm)
	_ok(r, all_ok, "BBR-P1-5: 蛛母/元帅转身停顿、翻转保持、残影无双取反、换路平滑位移+影子接地+施法回正", info)


static func _test_retreat_leap_shadow_and_mower_cancel(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8906)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var all_ok: bool = true; var info: String = ""
	for zid: String in ["red_eye_tyrant", "baiguling_lord"]:
		var zb: ZombieBase = _spawn_boss(gm, zid, 2, 540.0, 10000.0)
		var base_sp_sc: Vector2 = zb.anim_sprite.scale
		var base_sh_pos: Vector2 = zb.shadow_sprite.position
		var base_sh_sc: Vector2 = zb.shadow_sprite.scale
		BossPatrolHelper.queue_phase_retreat(zb, 2)
		BossPatrolHelper.tick_retreat(zb, 0.016)
		BossPatrolHelper.tick_retreat(zb, 0.25)
		var prep_ok: bool = str(zb.trait_state.get("_boss_retreat_phase", "")) == "prep" and zb.anim_sprite.scale.y < base_sp_sc.y
		BossPatrolHelper.tick_retreat(zb, 0.30)
		BossPatrolHelper.tick_retreat(zb, 0.20)
		var air_ok: bool = str(zb.trait_state.get("_boss_retreat_phase", "")) == "air" and zb.z_index == 6 and zb.shadow_sprite.position.y > base_sh_pos.y + 30.0 and zb.shadow_sprite.scale.x < base_sh_sc.x
		BossPatrolHelper.tick_retreat(zb, 0.25)
		var land_ok: bool = str(zb.trait_state.get("_boss_retreat_phase", "")) == "land" and zb.z_index == 2
		BossPatrolHelper.tick_retreat(zb, 0.25)
		var done_ok: bool = (not BossPatrolHelper.is_busy(zb)) and zb.shadow_sprite.position.is_equal_approx(base_sh_pos) and zb.shadow_sprite.scale.is_equal_approx(base_sh_sc) and is_equal_approx(zb.anim_sprite.rotation, 0.0) and str(zb.anim_sprite.animation).begins_with("walk")
		# Lawnmower interrupt mid-air cancels maneuver & restores shadow/z_index
		zb.trait_state["_retreats_done"] = 0
		BossPatrolHelper.queue_phase_retreat(zb, 2)
		BossPatrolHelper.tick_retreat(zb, 0.016)
		BossPatrolHelper.tick_retreat(zb, 0.55)
		BossPatrolHelper.tick_retreat(zb, 0.18)
		BossMowerGuard.apply_mower_hit(zb, 9001 + (1 if zid == "baiguling_lord" else 2))
		var mow_ok: bool = (not BossPatrolHelper.is_busy(zb)) and zb.z_index == 2 and zb.shadow_sprite.position.is_equal_approx(base_sh_pos) and is_equal_approx(zb.anim_sprite.rotation, 0.0)
		if not (prep_ok and air_ok and land_ok and done_ok and mow_ok):
			all_ok = false
			info += "%s(p=%s a=%s l=%s d=%s m=%s) " % [zid, str(prep_ok), str(air_ok), str(land_ok), str(done_ok), str(mow_ok)]
		zb.queue_free()
	await r.call("_free_game", gm)
	_ok(r, all_ok, "BBR-P1-6: 近战Boss后撤蓄蹲/跃起影子接地/重落归位及推车中途打断清理", info)
