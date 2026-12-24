extends RefCounted
class_name BalanceP3Test

## 平衡方案 P3：事件收益、评级补偿与芯片排序时机的无头回归。


static func run(r: Node) -> void:
	print("\n---------- P3 体验打磨与数值回归 ----------")
	_test_event_curve(r)
	_test_remaining_event_contracts(r)
	_test_rating_curve(r)
	_test_curve_consistency(r)
	_test_recovery_voucher(r)
	_test_usage_sort_timing(r)
	await _test_shop_voucher_ui(r)


static func _fresh_run(act: int = 1) -> Node:
	RunData.start_brotato_run("gardener", "day_frontyard", "normal", 61000)
	RunData.current_act = act
	return RunData


static func _test_event_curve(r: Node) -> void:
	var star: Dictionary = MapEventService.get_event("star_align")
	var star_power: Dictionary = star["choices"][1]
	r._ok(int(star_power.get("amount", 0)) == 35 and is_equal_approx(float(star_power.get("chance", 0.0)), 0.40),
		"P3-1: 五星连线40%暴击+12%及30G，失败35G")
	var fungal: Dictionary = MapEventService.get_event("fungal_residue")
	var grow: Dictionary = fungal["choices"][1]
	r._ok(is_equal_approx(float(grow.get("atk_mult", 0.0)), 1.08)
		and is_equal_approx(float(grow.get("sun_mult", 0.0)), 0.92)
		and grow.get("stat_key", "") == "sun_efficiency", "P3-2: 菌毯增伤8%/回能8%并付出5%阳光效率代价")

	var ancient: Dictionary = MapEventService.get_event("ancient_grave")
	r._ok(int(ancient["choices"][0].get("requires", {}).get("min_lives", 0)) == 2,
		"P3-3: 古墓献祭要求至少保留1命")
	var rd: Node = _fresh_run()
	rd.run_lives = 4
	rd.gold = 0
	rd.brain_cells = 0
	MapEventService.apply_choice(rd, ancient, 0)
	r._ok(rd.run_lives == 3 and rd.gold == 75 and rd.total_brain_cells == 85,
		"P3-4: 古墓献祭真实扣1命并结算75G/85细胞")
	rd = _fresh_run()
	rd.run_lives = 1
	rd.gold = 0
	var blocked: Dictionary = MapEventService.apply_choice(rd, ancient, 0)
	r._ok(blocked.get("summary", "").contains("生命不足") and rd.run_lives == 1 and rd.gold == 0,
		"P3-5: 1命时献祭被拦截且无资源副作用")

	for act in range(1, 4):
		rd = _fresh_run(act)
		var rest: Dictionary = MapEventService.get_rest_event(rd)
		var treasure: Dictionary = MapEventService.get_treasure_event(rd)
		var max_hp := RunModifierHelper.get_max_lives(rd)
		var expected_heal := mini(max_hp, 2)
		var expected_cells := BalanceCurveService.get_rest_cells(act)
		r._ok(int(rest["choices"][0]["amount"]) == expected_heal
			and int(rest["choices"][2]["amount"]) == expected_cells,
			"P3-6: 第%d幕休整回血封顶2且脑细胞随幕缩放" % act)
		var expected_treasure := BalanceCurveService.get_treasure_rewards(act)
		var gold_run := _fresh_run(act)
		gold_run.gold = 0
		MapEventService.apply_choice(gold_run, treasure, 0)
		r._ok(treasure["choices"].size() == 3 and gold_run.gold == int(expected_treasure["gold"]),
			"P3-7: 第%d幕宝箱85G选项真实入账" % act)
		var item_run := _fresh_run(act)
		item_run.gold = 0
		var owned_before: int = item_run.owned_items.size()
		MapEventService.apply_choice(item_run, treasure, 1)
		r._ok(item_run.owned_items.size() == owned_before + 1 and item_run.gold == 0,
			"P3-7: 第%d幕宝箱饰品不附赠额外金币" % act)
		var cell_run := _fresh_run(act)
		MapEventService.apply_choice(cell_run, treasure, 2)
		r._ok(int(cell_run.total_brain_cells) == int(expected_treasure["cells"]),
			"P3-7: 第%d幕宝箱脑细胞按幕缩放并真实入账" % act)

	rd = _fresh_run()
	rd.deck.clear()
	rd.deck.append({"plant_id": "peashooter", "star": 1, "exp": 0})
	MapEventService.apply_choice(rd, MapEventService.get_rest_event(rd), 3)
	r._ok(int(rd.deck[0].get("star", 0)) == 2 and int(rd.deck[0].get("exp", -1)) == 1,
		"P3-8: 休整指定绿卡 +1EXP 并追加 +1EXP")
	rd = _fresh_run()
	rd.deck.clear()
	rd.deck.append({"plant_id": "starfruit", "star": 1, "exp": 0})
	MapEventService.apply_choice(rd, MapEventService.get_rest_event(rd), 3)
	r._ok(int(rd.deck[0].get("star", 0)) == 2 and int(rd.deck[0].get("exp", -1)) == 0,
		"P3-9: 休整指定史诗植物只 +1EXP")


static func _test_remaining_event_contracts(r: Node) -> void:
	var rd: Node = _fresh_run()
	rd.gold = 100
	var market: Dictionary = MapEventService.get_event("gold_gambler")
	var buy: Dictionary = market["choices"][0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	var picks := MapEventChainHelper.roll_tier2_card_choices(rd, rng)
	r._ok(int(buy.get("gold_cost", 0)) == 45 and buy.get("effect_type", "") == "buy_tier2_card_pick"
		and picks.size() == 3 and picks[0] != picks[1] and picks[1] != picks[2] and picks[0] != picks[2],
		"P3-18: 黑市45G生成3张互不重复的二阶候选")
	MapEventService.apply_choice(rd, market, 0)
	r._ok(rd.gold == 55 and rd.deck.any(func(s: Dictionary) -> bool: return int(s.get("star", 0)) == 2),
		"P3-19: 黑市实际扣45G并发放二阶卡")

	rd = _fresh_run()
	var starfield: Dictionary = MapEventService.get_event("star_sunfield")
	MapEventService.apply_choice(rd, starfield, 0)
	r._ok(rd.starting_sun_bonus == 35 and is_equal_approx(float(rd.stats.get("sun_efficiency", 0.0)), 0.12),
		"P3-28: 星辉花田真实入账35阳光与12%产阳")
	rd = _fresh_run()
	MapEventService.apply_choice(rd, starfield, 1)
	r._ok(is_equal_approx(float(rd.stats.get("plant_hp_pct", 0.0)), 0.15)
		and is_equal_approx(float(rd.stats.get("damage_pct", 0.0)), 0.08),
		"P3-29: 星辉花田攻防选项真实入账15%生命与8%伤害")
	rd = _fresh_run()
	MapEventService.apply_choice(rd, MapEventService.get_event("fungal_cellar"), 1)
	r._ok(is_equal_approx(float(rd.stats.get("crit_chance", 0.0)), 0.08)
		and is_equal_approx(float(rd.stats.get("attack_speed_pct", 0.0)), 0.08)
		and is_equal_approx(float(rd.stats.get("sun_efficiency", 0.0)), -0.05),
		"P3-30: 真菌秘窖8%双增益与5%产阳代价真实入账")
	rd = _fresh_run()
	rd.gold = 0
	rd.run_lives = 3
	MapEventService.apply_choice(rd, market, 1)
	r._ok(rd.gold == 95 and rd.run_lives == 2, "P3-31: 黑市赏金契约真实扣1命并入账95G")
	rd.run_lives = 1
	MapEventService.apply_choice(rd, market, 1)
	r._ok(rd.gold == 95 and rd.run_lives == 1, "P3-31: 1命时赏金契约被拦截且无资源副作用")
	rd = _fresh_run()
	rd.gold = 0
	MapEventService.apply_choice(rd, MapEventService.get_event("gene_anvil"), 1)
	r._ok(rd.gold == 65, "P3-32: 拆解铭文铁砧真实入账65G")

	rd = _fresh_run()
	rd.gold = 100
	var gene: Dictionary = MapEventService.get_event("gene_mutation")
	MapEventService.apply_choice(rd, gene, 0)
	r._ok(rd.gold == 65 and rd.total_brain_cells == 150,
		"P3-20: 基因实验室35G兑换150经验")

	rd = _fresh_run()
	rd.gold = 0
	rd.run_lives = 4
	var mystery: Dictionary = MapEventService.get_event("mystery_seed_3")
	MapEventService.apply_choice(rd, mystery, 1)
	r._ok(rd.gold == 220 and rd.total_brain_cells == 180 and rd.run_lives == 5,
		"P3-21: 古种拍卖双资源+回血结局真实入账")
	rd = _fresh_run()
	rd.gold = 0
	rd.deck.clear()
	rd.deck.append({"plant_id": "starfruit", "star": 1, "exp": 0})
	MapEventChainHelper.apply_seed_bloom(rd, 0, RandomNumberGenerator.new())
	r._ok(rd.gold == 50 and int(rd.deck[0].get("star", 0)) == 2 and int(rd.deck[0].get("exp", -1)) == 1,
		"P3-22: 古种盛放为指定+2EXP而非整阶提升")
	rd = _fresh_run()
	rd.current_act = 3
	RunMetaHelper.set_ascension(rd, 5)
	r._ok(int(MapEventService.get_rest_event(rd)["choices"][0]["amount"]) == 1,
		"P3-23: A5休整回血优先固定为1")


static func _test_rating_curve(r: Node) -> void:
	var expected_bonus := {"S": 8, "A": 4, "B": 0}
	for grade in ["S", "A", "B"]:
		var mowers := 1 if grade == "A" else 0
		var lives := 4 if grade == "B" else 5
		var g: Dictionary = EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, lives, 5, mowers, 0, 0, "normal")
		r._ok(int(g.get("perf_gold", -1)) == expected_bonus[grade],
			"P3-10: %s级普通战表现金币 = %d" % [grade, expected_bonus[grade]])
		var exp_result: Dictionary = BrainExpService.settle_wave(3, {"id": "calm"}, {"id": "clear"}, lives, 5, 0.0, mowers)
		var exp_base := int(exp_result.get("base_exp", 0))
		var want_perf := BalanceCurveService.get_performance_exp(exp_base, 0, grade)
		r._ok(int(exp_result.get("perfect_bonus", -1)) == want_perf
			and (want_perf == 0 if grade == "B" else (want_perf > 0 and float(want_perf) <= float(exp_base) * 0.22))
			and int(exp_result.get("supply_picks", 0)) == 3,
			"P3-11: %s级经验加成收敛且补给始终3选1" % grade)


static func _test_curve_consistency(r: Node) -> void:
	var consistent := true
	for wave in [1, 7, 8, 15, 21, 24]:
		for mod_id in ["calm", "elite", "boss", "horde", "rush"]:
			for grade in ["S", "A", "B"]:
				var lives := 4 if grade == "B" else 5
				var mowers := 1 if grade == "A" else 0
				var gold := EconomyService.settle_wave_gold(wave, {"id": mod_id}, {"id": "clear"}, lives, 5, mowers, 0, 0, "normal")
				var exp := BrainExpService.settle_wave(wave, {"id": mod_id}, {"id": "clear"}, lives, 5, 0.0, mowers)
				var base_gold := BalanceCurveService.get_base_gold(wave, mod_id)
				var base_exp := BalanceCurveService.get_base_exp(wave, mod_id)
				consistent = consistent and int(gold["base_gold"]) == base_gold
				consistent = consistent and int(gold["perf_gold"]) == BalanceCurveService.get_performance_gold(base_gold, grade)
				consistent = consistent and int(exp["base_exp"]) == base_exp
				consistent = consistent and int(exp["perfect_bonus"]) == BalanceCurveService.get_performance_exp(base_exp, 0, grade)
	r._ok(consistent, "P3-27: 真实金币/经验结算与纯曲线服务跨波次、关卡类型、评级一致")


static func _test_recovery_voucher(r: Node) -> void:
	var rd: Node = _fresh_run()
	rd.current_wave = 3
	rd.next_wave_mod = {"id": "calm"}
	rd.next_env_hazard = {"id": "clear"}
	rd.wave_start_lives = 5
	TowerActConfig.finalize_battle_settlement(rd, 4, 0)
	r._ok(str(rd.last_wave_settlement.get("gold_settlement", {}).get("grade", "")) == "B"
		and bool(rd.last_wave_settlement.get("gold_settlement", {}).get("recovery_voucher", false))
		and not EconomyService.has_recovery_voucher(rd), "P3-13: B级结算发券但进店前不可提前使用")
	EconomyService.begin_shop_visit(rd)
	r._ok(EconomyService.has_recovery_voucher(rd) and EconomyService.get_heal_life_cost(rd) == 25
		and EconomyService.get_mower_repair_cost(rd) == 10, "P3-14: 下家商店激活回血/修车五折")
	EconomyService.consume_recovery_voucher(rd)
	r._ok(not EconomyService.has_recovery_voucher(rd) and EconomyService.get_heal_life_cost(rd) == 45
		and EconomyService.get_mower_repair_cost(rd) == 20, "P3-15: 任一用途成功后立即消耗，不重复折扣")
	EconomyService.apply_battle_grade_side_effects(rd, "B")
	EconomyService.begin_shop_visit(rd)
	EconomyService.end_shop_visit(rd)
	r._ok(not EconomyService.has_recovery_voucher(rd) and EconomyService.get_heal_life_cost(rd) == 45,
		"P3-16: 未使用补偿券离店即过期")
	EconomyService.apply_battle_grade_side_effects(rd, "A")
	r._ok(not rd.run_modifiers.has(EconomyService.RECOVERY_VOUCHER_MOD), "P3-17: A级不会误发掉命补偿券")


static func _test_usage_sort_timing(r: Node) -> void:
	var rd: Node = _fresh_run()
	PlantUsageTracker.begin_battle()
	for i in range(10):
		PlantUsageTracker.record_placed("peashooter", 50)
	PlantUsageTracker.finish_battle(null, rd)
	var low_value_rare: Array[String] = []
	for sample in range(40):
		var rng := RandomNumberGenerator.new()
		rng.seed = 9000 + sample
		var choices: Array[Dictionary] = ShopService.roll_level_up_choices(4, 3, 3, rng)
		for chip in choices:
			if str(chip.get("title", "")) in ["高压储能", "超级脑细胞"]:
				low_value_rare.append("%d:%s" % [sample, chip.get("title", "")])
	if not low_value_rare.is_empty():
		print("  旧排序反例: ", low_value_rare.slice(0, 8))
	r._ok(low_value_rare.is_empty(), "P3-12: 先按使用权重排序再截断稀有池，低相关稀有芯片不再漏入")


static func _test_shop_voucher_ui(r: Node) -> void:
	var rd: Node = _fresh_run()
	EconomyService.apply_battle_grade_side_effects(rd, "B")
	rd.gold = 100
	rd.run_lives = 3
	rd.damaged_mower_rows.clear()
	rd.damaged_mower_rows.append(1)
	r.get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
	await r._wait(0.25)
	var shop := r.get_tree().current_scene
	if shop == null or not shop.scene_file_path.ends_with("shop_ui.tscn"):
		r._ok(false, "P3-24: 补偿券真实商店入口")
		return
	r._ok(EconomyService.has_recovery_voucher(rd) and EconomyService.get_heal_life_cost(rd) == 25
		and str(shop.get("shop_title").text).contains("补偿券5折"), "P3-24: 商店入口激活并展示补偿券")
	shop.call("_on_heal_life_pressed")
	r._ok(rd.run_lives == 4 and rd.gold == 75 and not EconomyService.has_recovery_voucher(rd),
		"P3-25: 真实回血按钮只扣25G并消耗券")
	shop.call("_on_repair_mower_pressed")
	r._ok(rd.damaged_mower_rows.is_empty() and rd.gold == 55,
		"P3-26: 券消耗后修车恢复20G原价")
