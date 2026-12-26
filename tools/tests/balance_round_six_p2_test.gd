extends RefCounted
class_name BalanceRoundSixP2Test

## 第六轮 P2 回归测试：F24/F36首领两段护盾与破盾、主动急袭「乘胜追击」、普通难度「挑战契约」


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


static func run(r: Node) -> void:
	print("\n---------- Z3. 第六轮 P2 首领转阶段护盾/主动急袭/挑战契约 ----------")
	await _test_boss_phase_shield(r)
	await _test_active_surge_call(r)
	_test_challenge_pact_normal(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_boss_phase_shield(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 66201)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "R6-P2-1: 战斗场景初始化失败")
		return
	gm.zombie_spawner.set_process(false)
	gm.wave_director.set_process(false)
	var b_ps := load("res://scenes/zombies/baiguling_lord.tscn") as PackedScene
	var boss := b_ps.instantiate() as ZombieBase
	boss.is_boss = true
	boss.setup(DataRegistry.get_zombie("baiguling_lord"))
	boss.row = 2
	boss.position = Vector2(880.0, GridManager.GRID_START_Y + 2.5 * GridManager.CELL_SIZE.y)
	gm.add_child(boss)
	boss.set_process(false)
	boss.current_armor_health = 0.0
	boss.current_health = 10000.0
	var ctrl := BossFsmController.attach_to_boss(boss, null, load("res://resources/boss/a3_baiguling_lord.tres") as BossSkillConfig)
	ctrl.set_process(false)
	ctrl._max_total_hp = 10000.0
	ctrl._hp_locked = true
	boss.set_meta("force_phase_shield", true)

	# Cross 70% threshold with a huge single hit (3500): gate at 7000, 500 overflow partially absorbed by shield
	var eff_dmg := BossPhaseShieldHelper.modify_damage(boss, 3500.0, "normal")
	var sh_active := BossPhaseShieldHelper.is_shield_active(boss)
	var ps: Dictionary = boss.trait_state.get("phase_shield", {}) as Dictionary
	var esc_ids: Array = ps.get("escort_ids", []) as Array
	var esc_count := esc_ids.size()
	var overflow_partial := eff_dmg > 3000.0 and eff_dmg < 3500.0
	var stance_full := int(boss.trait_state.get("lord_stance", 0)) == ZombieBoneLord.STANCE_CAP

	# Kill both phase escorts -> breaks shield early & stuns boss
	for eid_v in esc_ids.duplicate():
		var esc := instance_from_id(int(eid_v)) as Node
		if esc != null and is_instance_valid(esc):
			BossPhaseShieldHelper.on_zombie_died(esc, boss)
			esc.queue_free()
	var broken_early := not BossPhaseShieldHelper.is_shield_active(boss) and boss.is_stunned

	# Re-activate at 35% threshold and verify interrupt break
	boss.current_health = 3600.0
	boss.is_stunned = false
	BossPhaseShieldHelper.modify_damage(boss, 500.0, "normal")
	var sh2_active := BossPhaseShieldHelper.is_shield_active(boss)
	BossPhaseShieldHelper.on_boss_interrupted(boss)
	var broken_interrupt := not BossPhaseShieldHelper.is_shield_active(boss)

	# Execute window < 15% bypasses shield completely
	boss.current_health = 1200.0
	var exec_dmg := BossPhaseShieldHelper.modify_damage(boss, 800.0, "normal")
	await r.call("_free_game", gm)
	_ok(r, sh_active and overflow_partial and esc_count == 2 and stance_full and broken_early and sh2_active and broken_interrupt and is_equal_approx(exec_dmg, 800.0),
		"R6-P2-1: 首领70%/35%转阶段护盾、溢出转盾伤、破卫/打断碎盾及<15%斩杀免盾",
		"sh1=%s ov=%.1f st=%s brk=%s sh2=%s int=%s ex=%.1f" % [str(sh_active), eff_dmg, str(stance_full), str(broken_early), str(sh2_active), str(broken_interrupt), exec_dmg])


static func _test_active_surge_call(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 66202)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "R6-P2-2: 战斗场景初始化失败")
		return
	var wd := gm.wave_director
	var th := DataRegistry.get_theme("day_frontyard")
	var entries := [{"id": "basic", "golden": false}, {"id": "basic", "golden": false}, {"id": "basic", "golden": false}]
	wd.begin(gm, entries, 3, th, {"id": "calm"})
	wd.set_process(false)
	wd._pacing.elapsed = 8.0
	var cleared := wd.on_cleared()
	var ws := wd.get_wait_state(gm.zombie_spawner)
	var g0 := RunData.gold
	var b0 := RunData.total_brain_cells
	var batch_sz0 := (wd.batches[wd.sub_index] as Array).size()
	var accepted := wd.skip_wait(gm.zombie_spawner, true)
	var g_gain := RunData.gold - g0
	var b_gain := RunData.total_brain_cells - b0
	var batch_sz1 := (wd.batches[wd.sub_index] as Array).size()
	await r.call("_free_game", gm)
	_ok(r, cleared and str(ws.get("kind", "")) == "surge_call" and accepted and g_gain == WaveSurgeHelper.REWARD_GOLD and b_gain == WaveSurgeHelper.REWARD_CELLS and batch_sz1 == batch_sz0 + 1,
		"R6-P2-2: 快速清波解锁「乘胜追击」，主动接受追加精英并发放+20G/+30☀/+25脑",
		"kind=%s acc=%s g=%d b=%d sz=%d->%d" % [str(ws.get("kind", "")), str(accepted), g_gain, b_gain, batch_sz0, batch_sz1])


static func _test_challenge_pact_normal(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 66203)
	RunData.current_act = 2
	var node := MapNode.new()
	node.act_index = 2
	node.col = 5
	node.wave_num = 17
	node.node_id = "elite_5"
	node.node_type = MapNode.NodeType.ELITE
	node.spawn_entries = [{"id": "basic", "golden": false}]
	var g0 := RunData.gold
	var res := ChallengePactService.sign_pact(RunData, node, "curse_coronation", RunRngService.derive_rng(66203, "cp1", 1))
	var cor := BossCurseService.compute_coronation_reward(RunData)
	var g_ok := RunData.gold == g0 + ChallengePactService.CURSE_SIGN_GOLD

	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 66204)
	RunData.current_act = 2
	var node2 := MapNode.new()
	node2.act_index = 2
	node2.col = 5
	node2.wave_num = 17
	node2.node_id = "elite_5"
	node2.node_type = MapNode.NodeType.ELITE
	node2.spawn_entries = [{"id": "basic", "golden": false}]
	var res2 := ChallengePactService.sign_pact(RunData, node2, "elite_duel")
	var sz0 := node2.spawn_entries.size()
	ChallengePactService.apply_battle_start(null, RunData, node2)
	var sz1 := node2.spawn_entries.size()
	var g2_0 := RunData.gold
	var st := {}
	ChallengePactService.on_battle_won(RunData, node2, st)
	_ok(r, bool(res.get("ok", false)) and g_ok and bool(cor.get("active", false)) and bool(res2.get("ok", false)) and sz1 == sz0 + 1 and RunData.gold == g2_0 + ChallengePactService.ELITE_DUEL_GOLD,
		"R6-P2-3: 普通难度第二幕可签挑战契约（逆境加冕诅咒契约 / 双词缀精英契约）",
		"cor=%s sz=%d->%d g=%d" % [str(cor.get("active", false)), sz0, sz1, RunData.gold - g2_0])
