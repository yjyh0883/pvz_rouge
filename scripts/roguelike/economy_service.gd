extends RefCounted
class_name EconomyService



const BASE_STARTING_GOLD: = 35
const INTEREST_STEP: = 50
const INTEREST_PER_STEP: = 5
const INTEREST_CAP: = 20
const MOWER_REPAIR_COST: = 20
const HEAL_LIFE_COST: = 45
const MAX_OVERFLOW_GOLD: = 20


static func round_to_5(val: float) -> int:
	return maxi(5, int(round(val / 5.0)) * 5)


static func get_starting_gold(hero: Resource, difficulty_id: String) -> int:
	var h_bonus: = int(hero.get("starting_gold_bonus")) if hero != null and hero.get("starting_gold_bonus") != null else 0
	var d_bonus: = int(DifficultyConfig.get_tier(difficulty_id).get("gold_bonus", 0))
	return maxi(15, BASE_STARTING_GOLD + h_bonus + d_bonus)


static func get_item_discount_mult(run_data: Node = null) -> float:
	var rd: = run_data
	if rd == null:
		var loop: = Engine.get_main_loop() as SceneTree
		rd = loop.root.get_node_or_null("RunData") if loop else null
	var extra: = RunModifierHelper.get_shop_price_mult(rd) * PowerCurseItemEffects.get_shop_price_mult(rd) * AscensionConfig.get_shop_price_mult(rd) * VitalityCombatEffects.get_shop_price_mult(rd)
	var items: Variant = rd.get("owned_items") if rd else null
	if items is Array and "dave_taco" in items:
		return 0.88 * extra
	return 1.0 * extra


static func get_plant_offer_price(pd: PlantData, offer_tier: int, wave: int, discount_mult: float = 1.0) -> int:
	if pd == null:
		return 25
	var tier_mult: = 1.75 if offer_tier >= 2 else 1.0
	var wave_mult: = minf(1.85, 1.0 + float(maxi(0, wave - 1)) * 0.04)
	return maxi(10, round_to_5(float(pd.shop_price) * tier_mult * wave_mult * discount_mult * BrainTraitService.get_shop_price_mult() * get_item_discount_mult()))


static func get_item_offer_price(it: ItemData, wave: int, discount_mult: float = 1.0) -> int:
	if it == null:
		return 25
	var r_mult: = 1.40 if it.rarity == "legend" else (1.30 if it.rarity == "epic" else (1.15 if it.rarity == "rare" else 1.0))
	var wave_mult: = minf(1.85, 1.0 + float(maxi(0, wave - 1)) * 0.04)
	return maxi(15, round_to_5(float(it.price) * r_mult * wave_mult * discount_mult * BrainTraitService.get_shop_price_mult() * get_item_discount_mult() * VitalityEconomyService.get_vitality_price_mult(it)))


static func get_reroll_cost(reroll_count: int) -> int:
	var n: = maxi(0, reroll_count)
	var base: = 10 if n == 0 else (15 if n == 1 else (20 + (n - 2) * 10))
	return maxi(5, int(round(float(base) * BrainTraitService.get_shop_reroll_mult() * AscensionConfig.get_reroll_cost_mult() * PowerCurseItemEffects.get_shop_price_mult())))


const RECOVERY_VOUCHER_MOD: = "p3_recovery_voucher"


static func _resolve_run(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("RunData") if loop else null


static func apply_battle_grade_side_effects(run_data: Node, grade: String) -> void :
	if run_data == null or grade != "B":
		return
	var mods: = RunModifierHelper.get_mods(run_data)
	if mods.has(RECOVERY_VOUCHER_MOD):
		return
	RunModifierHelper.set_mod(run_data, RECOVERY_VOUCHER_MOD, {"state": "pending"})
	run_data.call("record_buff_acquired", "险胜补给", "下家商店回血/修车五折（一次）", "battle_grade")


static func begin_shop_visit(run_data: Node) -> void :
	ShopSpecialServices.reset_shop_visit(run_data)
	var mods: = RunModifierHelper.get_mods(run_data)
	var voucher: Dictionary = mods.get(RECOVERY_VOUCHER_MOD, {})
	if str(voucher.get("state", "")) == "pending":
		voucher["state"] = "active"


static func end_shop_visit(run_data: Node) -> void :
	if run_data != null:
		RunModifierHelper.get_mods(run_data).erase(RECOVERY_VOUCHER_MOD)
		ShopPromoHelper.clear_active_promo(run_data)


static func has_recovery_voucher(run_data: Node = null) -> bool:
	var rd: = _resolve_run(run_data)
	if rd == null:
		return false
	var voucher: Dictionary = RunModifierHelper.get_mods(rd).get(RECOVERY_VOUCHER_MOD, {})
	return str(voucher.get("state", "")) == "active"


static func consume_recovery_voucher(run_data: Node) -> void :
	if has_recovery_voucher(run_data):
		RunModifierHelper.get_mods(run_data).erase(RECOVERY_VOUCHER_MOD)


static func _discounted_recovery_cost(base_cost: int, run_data: Node = null) -> int:
	return round_to_5(float(base_cost) * 0.5) if has_recovery_voucher(run_data) else base_cost


static func get_mower_repair_cost(run_data: Node = null) -> int:
	var rd: = _resolve_run(run_data)
	var act: = clampi(int(rd.get("current_act")) if rd != null else 1, 1, 3)
	var diff: = str(rd.get("difficulty_id")) if rd != null else "normal"
	var base: int = ([25, 35, 45] if diff == "nightmare" else ([20, 30, 40] if diff == "hard" else [20, 25, 35]))[act - 1]
	base = maxi(5, base - ItemPoolPolicy.get_mower_discount(rd) - ToolUpgradeService.get_mower_repair_discount(rd))
	return _discounted_recovery_cost(base, rd)


static func get_heal_life_cost(run_data: Node = null) -> int:
	var rd: = _resolve_run(run_data)
	var act: = clampi(int(rd.get("current_act")) if rd != null else 1, 1, 3)
	var act_base: int = [45, 55, 65][act - 1]
	var mult: = AscensionConfig.get_heal_cost_mult(rd) * EndingRouteService.get_heal_cost_mult(rd)
	var base: = act_base if mult <= 1.0 else round_to_5(float(act_base) * mult)
	return _discounted_recovery_cost(base, rd)


static func get_plant_refund_gold(base_shop_price: int, tier: int, exp: int = 0) -> int:
	var p: = float(maxi(15, base_shop_price))
	match clampi(tier, 1, PlantGrowthService.MAX_TIER):
		2: return int(round(p * 0.85)) + maxi(0, exp) * 10
		3: return int(round(p * 1.5)) + maxi(0, exp) * 12
		4: return int(round(p * 2.4))
		_: return maxi(5, int(round(p * 0.45)))


static var _wave_yeti_kills: int = 0


static func reset_wave_yeti_kills() -> void :
	_wave_yeti_kills = 0


static func get_wave_yeti_kills() -> int:
	return _wave_yeti_kills


static func get_yeti_kill_gold(wave: int, act_index: int = 0, kill_index: int = 0, is_travel: bool = false) -> int:
	if is_travel:
		return 25 + maxi(1, wave) * 5
	var act: = clampi(act_index, 1, 3) if act_index > 0 else clampi((maxi(1, wave) - 1) / BalanceCurveService.LAYERS_PER_ACT + 1, 1, 3)
	var base: = 25 if act == 1 else (40 if act == 2 else 55)
	if kill_index <= 0:
		return base
	if kill_index == 1:
		return int(ceil(float(base) * 0.5))
	return 0


static func claim_yeti_kill_gold(wave: int, act_index: int = 0, is_travel: bool = false) -> int:
	var idx: = _wave_yeti_kills
	_wave_yeti_kills += 1
	return get_yeti_kill_gold(wave, act_index, idx, is_travel)


static func get_yeti_preview_total_gold(yeti_count: int, act_index: int) -> int:
	var total: = 0
	for i in range(maxi(0, yeti_count)):
		total += get_yeti_kill_gold(1, act_index, i, false)
	return total


static func format_yeti_preview_suffix(zombie_preview: Array, act_index: int) -> String:
	var cnt: = 0
	for zp in zombie_preview:
		if zp is Dictionary and str((zp as Dictionary).get("id", "")) == "yeti_treasure":
			cnt += int((zp as Dictionary).get("count", 0))
	if cnt <= 0:
		return ""
	var tot: = get_yeti_preview_total_gold(cnt, act_index)
	return (" · 💰含宝藏雪人(+%dG)" % tot) if cnt == 1 else (" · 💰含宝藏雪人×%d(+%dG)" % [cnt, tot])


static func should_inject_yeti(col: int, node_type: int, wave_mod_id: String, rng: RandomNumberGenerator) -> int:
	if col <= 1:
		return 0
	if wave_mod_id == "treasure":
		return 2 if (node_type == MapNode.NodeType.ELITE or col >= 4) else 1
	if node_type == MapNode.NodeType.ELITE:
		return 1 if rng.randf() < 0.6 else 0
	if node_type == MapNode.NodeType.BATTLE:
		return 1 if rng.randf() < 0.25 else 0
	return 0


static func settle_wave_gold(wave: int, wave_mod: Dictionary, env_hazard: Dictionary, lives: int, start_lives: int, mowers_used: int, rem_sun: int, cur_gold: int, difficulty_id: String, yeti_gold: int = 0, pricing_wave: int = -1) -> Dictionary:
	var mod_id: = str(wave_mod.get("id", "calm"))
	var diff_mult: = float(DifficultyConfig.get_tier(difficulty_id).get("gold_mult", 1.0))
	var base_gold: = BalanceCurveService.get_base_gold(wave, mod_id, diff_mult, pricing_wave)

	var grade: = BalanceCurveService.get_grade(lives, start_lives, mowers_used)
	var grade_label: = "完美无伤" if grade == "S" else ("稳健守线" if grade == "A" else "险胜破防")
	var perf_gold: = BalanceCurveService.get_performance_gold(base_gold, grade)

	var haz_ratio: = maxf(0.0, float(env_hazard.get("exp_mult", 1.0)) - 1.0)
	if mod_id in ["rush", "horde", "grave_ambush"]:
		haz_ratio += 0.15
	haz_ratio = clampf(haz_ratio, 0.0, 0.3)
	var hazard_gold: = int(round(float(base_gold) * haz_ratio))

	var sg: = BrainTraitService.get_sun_gold_params()
	var sun_gold: = mini(int(sg["cap"]), int(floor(float(maxi(0, rem_sun)) / float(sg["step"]))) * int(sg["rate"]))
	var interest_gold: = 0 if wave <= 1 else mini(ItemRelicBonusHelper.get_interest_cap(null, difficulty_id), int(floor(float(maxi(0, cur_gold)) / float(INTEREST_STEP))) * INTEREST_PER_STEP)
	var miser_interest_gold: = BrainTraitService.get_miser_interest_gold(cur_gold)
	var total_gold: = base_gold + perf_gold + hazard_gold + sun_gold + interest_gold + miser_interest_gold + ItemPoolPolicy.get_battle_bonus_gold()

	return {
		"base_gold": base_gold, "perf_gold": perf_gold, "hazard_gold": hazard_gold, 
		"sun_gold": sun_gold, "interest_gold": interest_gold, "miser_interest_gold": miser_interest_gold, 
		"yeti_gold": yeti_gold, "total_gold": total_gold, 
		"grade": grade, "grade_label": grade_label, "recovery_voucher": grade == "B", 
	}


static func apply_settlement_gold_mult(g_set: Dictionary, g_mult: float) -> void :
	if is_equal_approx(g_mult, 1.0):
		return
	var int_g: = int(g_set.get("interest_gold", 0)) + int(g_set.get("miser_interest_gold", 0))
	var scalable: = maxi(0, int(g_set.get("total_gold", 0)) - int_g)
	g_set["total_gold"] = int(round(float(scalable) * g_mult)) + int_g


static func build_settlement_banner(st: Dictionary, carry_sun: int, cleared_wave: int) -> String:
	var gs: Dictionary = st.get("gold_settlement", {})
	var grade: = str(gs.get("grade", "S" if bool(st.get("is_perfect", false)) else "B"))
	var g_lbl: = str(gs.get("grade_label", "完美无伤" if grade == "S" else "完胜"))
	var total_g: = int(gs.get("total_gold", 0))
	var interest_g: = int(gs.get("interest_gold", 0))
	var miser_g: = int(gs.get("miser_interest_gold", 0))
	var yeti_g: = int(gs.get("yeti_gold", 0))
	var extra: = ""
	if interest_g > 0:
		extra += " (含息+%dG)" % interest_g
	if miser_g > 0:
		extra += " · 守财息+%dG" % miser_g
	if yeti_g > 0:
		extra += " · 雪人+%dG" % yeti_g
	if carry_sun > 0:
		extra += " · 余阳+%d" % carry_sun
	return "第%d波【%s】%s级·%s · +%d脑细胞 · +%dG%s" % [
		int(st.get("wave", cleared_wave)), str(st.get("difficulty_label", "普通关")), 
		grade, g_lbl, int(st.get("total_exp", 0)), total_g, extra
	]
