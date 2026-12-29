extends RefCounted
class_name BossBehaviorP0Suite

## 分类型 Boss 战 P0 专项验收：推车保护/原子扣命/逃生没收奖励/幸存结局/生命构筑扩容


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _spawn_boss(gm: GameManager, zid: String, row: int, x: float, total_hp: float = 10000.0) -> ZombieBase:
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.is_boss = true
	zb.row = row
	zb.position = Vector2(x, GridManager.GRID_START_Y + (float(row) + 0.5) * GridManager.CELL_SIZE.y)
	zb.setup(DataRegistry.get_zombie(zid))
	gm.add_child(zb)
	zb.set_process(false)
	zb.current_armor_health = 0.0
	zb.current_health = total_hp
	zb.set_meta("affix_max_hp", total_hp)
	zb.set_meta("affix_max_armor", 0.0)
	var ctrl: BossFsmController = BossFsmController.attach_to_boss(zb, null, BossSkillConfig.resolve_debug_boss(1, zid, DataRegistry.get_theme("day_frontyard")))
	if ctrl != null:
		ctrl.set_process(false)
		ctrl._max_total_hp = total_hp
		ctrl._hp_locked = true
	return zb


static func run(r: Node) -> void:
	print("\n--- [BossBehaviorP0] 主线Boss推车保护/原子扣命/逃生结算/生命扩容 ---")
	await _test_mower_guard(r)
	await _test_atomic_penalty_and_bypass(r)
	await _test_multi_boss_and_kill_priority(r)
	await _test_escape_settlement_and_survival(r)
	await _test_active_wave_and_save_idempotency(r)
	await _test_vitality_repeat_and_swap_revoke(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_mower_guard(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8801)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	if gm == null: _ok(r, false, "BBR-P0-1: 场景初始化"); return
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)

	var all_ok: bool = true
	var detail: String = ""
	for zid: String in ["pansidong_queen", "baiguling_banner", "baiguling_lord", "red_eye_tyrant"]:
		var zb: ZombieBase = _spawn_boss(gm, zid, 2, 300.0, 10000.0)
		var not_early_cap: bool = not EarlyBossCombat.has_boss_cap(zb)
		BossMowerGuard.apply_mower_hit(zb, 1001)
		var after1: float = zb.current_health
		BossMowerGuard.apply_mower_hit(zb, 1001) # 同车重复接触不二次扣血
		var after_dup: float = zb.current_health
		var recovering: bool = BossMowerGuard.is_recovering(zb) and BossMowerGuard.tick_recovery(zb, 1.0)
		var still_stun: bool = BossMowerGuard.is_recovering(zb)
		BossMowerGuard.tick_recovery(zb, 1.1)
		var ended_stun: bool = not BossMowerGuard.is_recovering(zb)
		BossMowerGuard.apply_mower_hit(zb, 1002) # 第二辆车受 65% 累计预算封顶
		var after2: float = zb.current_health
		var ok_one: bool = not_early_cap and is_equal_approx(after1, 5500.0) and is_equal_approx(after_dup, 5500.0) \
			and recovering and still_stun and ended_stun and is_equal_approx(after2, 3500.0) and zb.is_active
		if not ok_one: all_ok = false; detail += "%s(%.0f/%.0f/%.0f) " % [zid, after1, after_dup, after2]
		zb.queue_free()

	# 残血在预算内可被推车击杀
	var low_zb: ZombieBase = _spawn_boss(gm, "pansidong_queen", 1, 300.0, 10000.0)
	low_zb.current_health = 1200.0
	BossMowerGuard.apply_mower_hit(low_zb, 2001)
	var kill_ok: bool = not low_zb.is_active
	# 阶段盾/护甲不被 999999 假伤击穿：先限伤为 4500
	var sh_zb: ZombieBase = _spawn_boss(gm, "baiguling_lord", 3, 300.0, 10000.0)
	sh_zb.set_meta("force_phase_shield", true)
	BossMowerGuard.apply_mower_hit(sh_zb, 3001)
	var sh_ok: bool = sh_zb.is_active and sh_zb.current_health >= 5500.0
	sh_zb.queue_free()
	await r.call("_free_game", gm)
	_ok(r, all_ok and kill_ok and sh_ok, "BBR-P0-1: 4主线Boss推车45%/累计65%/去重/2s硬直/残血可杀且不扩EarlyBossCap", detail + "kill=%s sh=%s" % [str(kill_ok), str(sh_ok)])


static func _test_atomic_penalty_and_bypass(r: Node) -> void:
	var cases: Array = [
		[1, "pansidong_queen", 10, false],
		[1, "pansidong_queen", 11, true],
		[2, "baiguling_banner", 20, false],
		[2, "baiguling_banner", 21, true],
		[3, "baiguling_lord", 30, false],
		[3, "baiguling_lord", 31, true],
		[4, "dr_zomboss", 40, false],
		[4, "dr_zomboss", 41, true],
	]
	var all_ok: bool = true
	var info: String = ""
	for c: Array in cases:
		var act_i: int = int(c[0]); var zid: String = str(c[1]); var start_hp: int = int(c[2]); var expect_surv: bool = bool(c[3])
		RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8810 + act_i)
		RunData.current_act = act_i
		RunModifierHelper.add_max_lives_bonus(RunData, 50, false)
		RunData.run_lives = start_hp
		RunData.acquire_item(DataRegistry.get_item("iron_door_latch"))
		RunData.acquire_item(DataRegistry.get_item("immortal_brain_charm"))
		RunData.run_lives = start_hp
		var gm: GameManager = await r.call("_spawn_game") as GameManager
		gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
		gm.lives = start_hp; RunData.run_lives = start_hp
		var zb: ZombieBase = _spawn_boss(gm, zid, 2, 35.0 if zid != "dr_zomboss" else 975.0, 5000.0)
		var latch_before: int = int(RunModifierHelper.get_mods(RunData).get(VitalityItemEffects.MOD_LATCH_USED_ACT, -1))
		var rev_before: int = VitalityItemEffects.get_immortal_revive_charges(RunData)
		if zid == "dr_zomboss": BossEscapeService.trigger_boss_escape(zb, "timeout"); BossEscapeService.flush_pending_escapes(gm)
		else: BossEscapeService.handle_boss_house_breach(zb)
		var surv_ok: bool = (gm.lives == 1 and int(RunData.run_lives) == 1 and BossEscapeService.get_battle_outcome(gm) == "escaped") if expect_surv else (gm.lives == 0 and int(gm.game_state) == GameManager.GameState.GAME_OVER)
		var bypass_ok: bool = int(RunModifierHelper.get_mods(RunData).get(VitalityItemEffects.MOD_LATCH_USED_ACT, -1)) == latch_before and VitalityItemEffects.get_immortal_revive_charges(RunData) == rev_before
		if not (surv_ok and bypass_ok): all_ok = false; info += "A%d/%d(hp=%d,st=%d,b=%s) " % [act_i, start_hp, gm.lives, int(gm.game_state), str(bypass_ok)]
		FactorComposer.clear_all_pause_factors(gm.get_tree())
		await r.call("_free_game", gm)
	_ok(r, all_ok, "BBR-P0-2: 四幕罚命梯度(10/20/30/40)严格大于存活且绕过门闩/金脑复活", info)


static func _test_multi_boss_and_kill_priority(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8820)
	RunData.current_act = 1
	RunModifierHelper.add_max_lives_bonus(RunData, 40, false); RunData.run_lives = 21
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	gm.lives = 21; RunData.run_lives = 21
	var b1: ZombieBase = _spawn_boss(gm, "pansidong_queen", 1, 800.0, 5000.0)
	var b2: ZombieBase = _spawn_boss(gm, "pansidong_queen", 3, 800.0, 5000.0)
	var normal_z: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	normal_z.row = 4; normal_z.position = Vector2(900.0, 560.0); normal_z.setup(DataRegistry.get_zombie("basic")); gm.add_child(normal_z)
	var minion: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	minion.row = 1; minion.position = Vector2(700.0, 260.0); minion.set_meta("boss_summon_owner", b1.get_instance_id()); minion.setup(DataRegistry.get_zombie("basic")); gm.add_child(minion)

	BossEscapeService.trigger_boss_escape(b1, "timeout")
	BossEscapeService.trigger_boss_escape(b2, "timeout")
	BossEscapeService.flush_pending_escapes(gm)
	await r.get_tree().process_frame
	var merged_ok: bool = gm.lives == 1 and int(RunData.run_lives) == 1
	var minion_gone: bool = not is_instance_valid(minion) or not minion.is_active
	var normal_stays: bool = is_instance_valid(normal_z) and normal_z.is_active and int(gm.game_state) == GameManager.GameState.PLAYING

	# 同帧击杀优先于超时
	var b3: ZombieBase = _spawn_boss(gm, "pansidong_queen", 2, 800.0, 5000.0)
	BossEscapeService.trigger_boss_escape(b3, "timeout")
	BossEscapeService.on_boss_killed(gm, b3)
	var flushed_none: bool = not BossEscapeService.flush_pending_escapes(gm) and gm.lives == 1
	await r.call("_free_game", gm)
	_ok(r, merged_ok and minion_gone and normal_stays and flushed_none, "BBR-P0-3: 双Boss合并扣命、清召唤留普通怪、同帧击杀优先超时", "m=%s mg=%s ns=%s kp=%s" % [str(merged_ok), str(minion_gone), str(normal_stays), str(flushed_none)])


static func _test_escape_settlement_and_survival(r: Node) -> void:
	# 非终局逃生：无奖励、零结转、换幕不回血不修车
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8830)
	RunData.ensure_map_initialized()
	RunModifierHelper.add_max_lives_bonus(RunData, 20, false); RunData.run_lives = 15
	RunData.damaged_mower_rows.assign([1, 3])
	RunData.current_act = 1
	var g0: int = RunData.gold
	var b0: int = RunData.total_brain_cells
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	gm.lives = 5; gm.current_sun = 500
	gm.set_meta(BossEscapeService.META_OUTCOME, "escaped")
	gm.set_meta(BossEscapeService.META_RECORD, {"penalty": 10, "reason": "timeout", "boss_name": "盘丝蛛母"})
	var handled: bool = BossEscapeService.try_handle_escape_transition(gm)
	var no_reward_ok: bool = handled and RunData.gold == g0 and RunData.total_brain_cells == b0 and RunData.carryover_sun == 0 and bool(RunData.last_wave_settlement.get("act_boss_escaped", false))
	RunData.advance_to_next_act(true)
	var no_rec_ok: bool = RunData.current_act == 2 and RunData.run_lives == 5 and (1 in RunData.damaged_mower_rows) and (3 in RunData.damaged_mower_rows)
	await r.call("_free_game", gm)

	# 终局逃生：幸存结局，last_run_victory=false，胜场不增加
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8831)
	RunData.ensure_map_initialized(); RunData.current_act = 3; RunData.max_acts = 3
	var wins_before: int = SaveService.get_total_clears()
	var gm2: GameManager = await r.call("_spawn_game") as GameManager
	gm2.zombie_spawner.set_process(false); gm2.wave_director.set_process(false)
	gm2.lives = 5
	gm2.set_meta(BossEscapeService.META_OUTCOME, "escaped")
	gm2.set_meta(BossEscapeService.META_RECORD, {"penalty": 30, "reason": "timeout", "boss_name": "白骨大将"})
	BossEscapeService.try_handle_escape_transition(gm2)
	var surv_flag_ok: bool = BossEscapeSettlementHelper.is_survival_ending(RunData) and (not RunData.last_run_victory)
	var wins_after: int = SaveService.get_total_clears()
	BossEscapeSettlementHelper.consume_survival_ending(RunData)
	await r.call("_free_game", gm2)
	_ok(r, no_reward_ok and no_rec_ok and surv_flag_ok and wins_after == wins_before, "BBR-P0-4: 逃生没收全部奖励/不回血修车/终局进幸存结局不计胜场", "nr=%s nrec=%s sf=%s" % [str(no_reward_ok), str(no_rec_ok), str(surv_flag_ok)])


static func _test_vitality_repeat_and_swap_revoke(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8840)
	var sod: ItemData = DataRegistry.get_item("filler_spare_sod")
	var tea: ItemData = DataRegistry.get_item("dave_mint_tea")
	var latch: ItemData = DataRegistry.get_item("iron_door_latch")
	var many_sod: Array = []
	for _i in range(120): many_sod.append("filler_spare_sod")
	var rep_ok: bool = PostBattleLootHelper.can_offer_item(sod, many_sod) \
		and PostBattleLootHelper.can_offer_item(tea, ["dave_mint_tea"]) \
		and not PostBattleLootHelper.can_offer_item(latch, ["iron_door_latch", "iron_door_latch", "iron_door_latch"])
	var max0: int = RunModifierHelper.get_max_lives(RunData)
	RunData.acquire_item(latch)
	var max_with_latch: int = RunModifierHelper.get_max_lives(RunData)
	RunData.gold = 999
	ShopSpecialServices.execute_item_swap(RunData, "iron_door_latch", "dave_mint_tea")
	var max_after_swap: int = RunModifierHelper.get_max_lives(RunData)
	RunModifierHelper.add_max_lives_bonus(RunData, 100, false)
	var uncapped_ok: bool = RunModifierHelper.get_max_lives(RunData) == max0 + 100
	_ok(r, uncapped_ok and rep_ok and max_with_latch == max0 + 3 and max_after_swap == max0, "BBR-P0-5: 取消生命硬上限、草皮无限重复、门闩+3且置换撤销上限增量", "uncap=%s rep=%s m=%d->%d->%d" % [str(uncapped_ok), str(rep_ok), max0, max_with_latch, max_after_swap])


static func _test_active_wave_and_save_idempotency(r: Node) -> void:
	# 情况 A：激活波次仅剩 Boss，lives == penalty -> 必判战败，绝不误触发正常胜利
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8850)
	RunData.ensure_map_initialized(); RunData.current_act = 1
	RunModifierHelper.add_max_lives_bonus(RunData, 20, false); RunData.run_lives = 10
	var g0_a: int = RunData.gold
	var gm_a: GameManager = await r.call("_spawn_game") as GameManager
	gm_a.lives = 10; gm_a.wave_director.set_process(false); gm_a.zombie_spawner.set_process(false)
	gm_a.zombie_spawner.wave_active = true; gm_a.zombie_spawner.is_spawning = false
	gm_a.zombie_spawner.is_waiting_for_wave = false; gm_a.zombie_spawner.spawn_queue.clear()
	gm_a.zombie_spawner.clear_emitted = false
	var boss_a: ZombieBase = _spawn_boss(gm_a, "pansidong_queen", 2, 800.0, 4000.0)
	BossEscapeService.trigger_boss_escape(boss_a, "timeout")
	BossEscapeService.flush_pending_escapes(gm_a)
	var a_ok: bool = int(gm_a.game_state) == GameManager.GameState.GAME_OVER and gm_a.lives == 0 and (not RunData.last_run_victory) and RunData.gold == g0_a
	var gov_layer: Node = gm_a.get_tree().root.get_node_or_null("GameOverLayer")
	if gov_layer != null: gov_layer.queue_free()
	FactorComposer.clear_all_pause_factors(gm_a.get_tree())
	await r.call("_free_game", gm_a)

	# 情况 B：激活波次仅剩 Boss，lives == penalty + 1 -> 自动走逃生结算没收奖励 + 存档重载幂等
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 8851)
	RunData.ensure_map_initialized(); RunData.current_act = 1
	RunModifierHelper.add_max_lives_bonus(RunData, 20, false); RunData.run_lives = 11
	RunData.damaged_mower_rows.assign([2])
	var g0_b: int = RunData.gold
	var gm_b: GameManager = await r.call("_spawn_game") as GameManager
	gm_b.lives = 11; gm_b.current_sun = 450
	gm_b.wave_director.set_process(false); gm_b.zombie_spawner.set_process(false)
	gm_b.zombie_spawner.wave_active = true; gm_b.zombie_spawner.is_spawning = false
	gm_b.zombie_spawner.is_waiting_for_wave = false; gm_b.zombie_spawner.spawn_queue.clear()
	gm_b.zombie_spawner.clear_emitted = false
	var boss_b: ZombieBase = _spawn_boss(gm_b, "pansidong_queen", 2, 800.0, 4000.0)
	BossEscapeService.trigger_boss_escape(boss_b, "timeout")
	BossEscapeService.flush_pending_escapes(gm_b)
	var b_settle: Dictionary = RunData.last_wave_settlement
	var b_ok: bool = gm_b.lives == 1 and RunData.run_lives == 1 and RunData.gold == g0_b and RunData.carryover_sun == 0 \
		and bool(b_settle.get("act_boss_escaped", false)) and (not bool(b_settle.get("act_boss_cleared", true)))
	RunSaveService.load_into_run_data(RunData)
	var reload_ok: bool = RunData.run_lives == 1 and RunData.gold == g0_b and (2 in RunData.damaged_mower_rows) \
		and RunData.act_boss_pending_advance and bool(RunData.last_wave_settlement.get("act_boss_escaped", false))
	await r.call("_free_game", gm_b)
	_ok(r, a_ok and b_ok and reload_ok, "BBR-P0-6: 激活波次逃生/战败不误判正常胜利，且非终局逃生存档重载幂等", "a=%s b=%s r=%s" % [str(a_ok), str(b_ok), str(reload_ok)])
