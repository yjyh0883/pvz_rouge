extends RefCounted
class_name Phase2DifficultyAscensionSuite

## Phase 2 Batch D 独立回归套件：四档难度基线与开局预算审计、A0-A5 边界及单源休整回血一致性


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- X. Phase 2 Batch D 难度体检与进阶去重 ----------")
	var old_tel: bool = RunTelemetryService.enabled
	RunTelemetryService.enabled = false
	_test_difficulty_baseline_and_budget(r)
	_test_rest_heal_and_ascension_bounds(r)
	RunTelemetryService.enabled = old_tel
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame


static func _test_difficulty_baseline_and_budget(r: Node) -> void:
	var c_cas := DifficultyConfig.get_tier("casual")
	var c_nor := DifficultyConfig.get_tier("normal")
	var c_hrd := DifficultyConfig.get_tier("hard")
	var c_nht := DifficultyConfig.get_tier("nightmare")
	var nor_frozen := is_equal_approx(float(c_nor["hp_mult"]), 1.0) and is_equal_approx(float(c_nor["budget_mult"]), 1.0)
	nor_frozen = nor_frozen and is_equal_approx(float(c_nor["speed_mult"]), 0.88) and is_equal_approx(float(c_nor["interval_mult"]), 1.0)
	nor_frozen = nor_frozen and int(c_nor["sun_bonus"]) == 0 and int(c_nor["starting_lives"]) == 4
	var mono := float(c_cas["hp_mult"]) < float(c_nor["hp_mult"]) and float(c_nor["hp_mult"]) < float(c_hrd["hp_mult"]) and float(c_hrd["hp_mult"]) < float(c_nht["hp_mult"])
	mono = mono and float(c_cas["budget_mult"]) < float(c_nor["budget_mult"]) and float(c_nor["budget_mult"]) < float(c_hrd["budget_mult"]) and float(c_hrd["budget_mult"]) < float(c_nht["budget_mult"])
	mono = mono and float(c_cas["speed_mult"]) < float(c_nor["speed_mult"]) and float(c_nor["speed_mult"]) < float(c_hrd["speed_mult"]) and float(c_hrd["speed_mult"]) < float(c_nht["speed_mult"])
	mono = mono and float(c_cas["interval_mult"]) > float(c_nor["interval_mult"]) and float(c_nor["interval_mult"]) > float(c_hrd["interval_mult"]) and float(c_hrd["interval_mult"]) > float(c_nht["interval_mult"])
	_ok(r, nor_frozen and mono, "Batch D1: 四档难度严格单调且标准档数值冻结")

	var rd: Node = r.get_node("/root/RunData")
	var expected_brain := {"casual": 145, "normal": 125, "hard": 115, "nightmare": 110}
	var expected_hero := {"casual": 50, "normal": 35, "hard": 35, "nightmare": 25}
	var budget_ok := true
	for did in ["casual", "normal", "hard", "nightmare"]:
		rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", did, 94001)
		if int(rd.get("total_gold_earned")) != int(expected_brain[did]):
			budget_ok = false
		if EconomyService.get_starting_gold(null, did) != int(expected_hero[did]):
			budget_ok = false
	_ok(r, budget_ok, "Batch D1: 大脑开局预算与英雄起步金币独立结算无双重扣减")


static func _test_rest_heal_and_ascension_bounds(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var heal_ok := true
	for lv: int in range(6):
		for cap_hp: int in range(1, 7):
			rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 94002)
			rd.set("current_act", 2)
			AscensionConfig.apply_run_start(rd, lv)
			var pen := RunModifierHelper.MAX_BASE_LIVES - cap_hp
			if pen > 0:
				RunModifierHelper.add_max_lives_penalty(rd, pen)
			elif pen < 0:
				RunModifierHelper.add_max_lives_bonus(rd, -pen, false)
			var cur_cap := RunModifierHelper.get_max_lives(rd)
			var got := AscensionConfig.get_rest_heal_amount(rd)
			var exp_val := BalanceCurveService.get_rest_heal(2, cur_cap, lv)
			if got != exp_val:
				heal_ok = false
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 94002)
	AscensionConfig.apply_run_start(rd, 0)
	RunModifierHelper.add_max_lives_penalty(rd, 4)
	heal_ok = heal_ok and RunModifierHelper.get_max_lives(rd) == 1 and AscensionConfig.get_rest_heal_amount(rd) == 1
	_ok(r, heal_ok, "Batch D2: AscensionConfig.get_rest_heal_amount 与 BalanceCurveService.get_rest_heal 完全一致")

	var a4_ok := true
	for did in ["hard", "nightmare"]:
		rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", did, 94003)
		AscensionConfig.apply_run_start(rd, 4)
		if RunModifierHelper.get_max_lives(rd) != 4 or int(rd.get("run_lives")) != 3:
			a4_ok = false
	RunModifierHelper.add_max_lives_penalty(rd, 10)
	a4_ok = a4_ok and RunModifierHelper.get_max_lives(rd) == 1 and int(rd.get("run_lives")) == 1
	_ok(r, a4_ok, "Batch D1: 困难/噩梦叠加 A4 降上限 5->4 而非误降初始 3 命且最低保底 1 命")

	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "nightmare", 94004)
	AscensionConfig.apply_run_start(rd, 5)
	TowerActConfig.apply_boss_relic(rd, "relic_burn_bridges")
	var blocked := RunModifierHelper.get_blocked_mower_rows(rd)
	var mower_ok := blocked.size() == 3 and (0 in blocked) and (1 in blocked) and (3 in blocked) and not (2 in blocked) and not (4 in blocked)
	var a2_ok := is_equal_approx(AscensionConfig.adjust_prep_delay(2.0, 0, rd), 1.5)
	var a3_ok := (not AscensionConfig.has_free_shop_reroll(rd)) and is_equal_approx(AscensionConfig.get_reroll_cost_mult(rd), 1.20) and is_equal_approx(AscensionConfig.get_heal_cost_mult(rd), 1.20)
	_ok(r, mower_ok and a2_ok and a3_ok, "Batch D4: A5+破釜沉舟仍保留第3/5行推车底线且 A2/A3 规则准确")
