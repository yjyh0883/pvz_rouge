extends RefCounted
class_name VitalityBalanceP2Suite

## Phase B P2：30 种子多维度平衡验证（非稀释 / 专精生命可达性 / 双连逃生代价 / M大脑DPS对比 / 无尽压力 / UI展示）

const SEEDS_COUNT: int = 30


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func run(r: Node) -> void:
	print("\n--- [VitalityBalanceP2] 30种子平衡模拟与UI收口验证 ---")
	await _test_bal1_normal_dps_non_dilution(r)
	await _test_bal2_dedicated_vitality_reachability(r)
	await _test_bal3_double_escape_cost_and_anti_afk(r)
	await _test_bal4_masochist_dps_comparison(r)
	await _test_bal5_endless_travel_and_high_hp(r)
	await _test_bal6_ui_polish_assertions(r)


static func _is_any_vit(item_id: String) -> bool:
	return VitalityEconomyService.is_expansion_vitality_item(item_id) or item_id in ["dave_mint_tea", "vitality_vine", "blood_converter", "life_vault"]


static func _test_bal1_normal_dps_non_dilution(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var total_item_offers: int = 0
	var vit_item_offers: int = 0
	for s_i in range(SEEDS_COUNT):
		var seed_v: int = 12000 + s_i
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_v
		rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", seed_v)
		for act in [1, 2, 3]:
			rd.set("current_act", act)
			for w in [(act - 1) * 12 + 4, (act - 1) * 12 + 9]:
				rd.set("current_wave", w)
				var offers: Array[Dictionary] = ShopService.roll_shop_offers(w, "day_frontyard", 5, 1.0, rng)
				for o: Dictionary in offers:
					if str(o.get("kind", "")) == "item":
						total_item_offers += 1
						if _is_any_vit(str(o.get("item_id", ""))):
							vit_item_offers += 1
				var elites: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(rd, 2, rng)
				for eo: Dictionary in elites:
					total_item_offers += 1
					if _is_any_vit(str(eo.get("item_id", ""))):
						vit_item_offers += 1
	var vit_share: float = float(vit_item_offers) / float(maxi(1, total_item_offers))
	var non_vit_share: float = 1.0 - vit_share
	print("  [P2-BAL-1] 普通输出构筑饰品样本=%d, 生命类占比=%.1f%%, 非生命占比=%.1f%%" % [total_item_offers, vit_share * 100.0, non_vit_share * 100.0])
	rd.call("reset_run")
	_ok(r, non_vit_share >= 0.75, "P2-BAL-1: 普通DPS构筑下饰品池未稀释（非生命占比 >= 75%）", "non_vit=%.1f%% (%d/%d)" % [non_vit_share * 100.0, total_item_offers - vit_item_offers, total_item_offers])
	await r.get_tree().process_frame


static func _buy_vit_from_offers(rd: Node, dr: Node, offers: Array[Dictionary], bought_stats: Dictionary) -> void:
	for o: Dictionary in offers:
		if bool(o.get("sold", false)) or str(o.get("kind", "")) != "item":
			continue
		var iid: String = str(o.get("item_id", ""))
		if not VitalityEconomyService.is_expansion_vitality_item(iid):
			continue
		var it: ItemData = dr.call("get_item", iid) as ItemData
		if it == null:
			continue
		var price: int = EconomyService.get_item_offer_price(it, int(rd.get("current_wave")), float(rd.get("shop_discount_mult")))
		if bool(o.get("on_sale", false)):
			price = maxi(10, EconomyService.round_to_5(float(price) * 0.65))
		if int(rd.get("gold")) >= price:
			rd.call("spend_gold", price)
			rd.call("acquire_item", it)
			bought_stats["spent"] = int(bought_stats.get("spent", 0)) + price
			bought_stats["count"] = int(bought_stats.get("count", 0)) + 1
			o["sold"] = true
			VitalityEconomyService.reprice_shop_offers(offers, rd)


static func _test_bal2_dedicated_vitality_reachability(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var reach_11_f12: int = 0
	var reach_21_f24: int = 0
	var reach_31_f36: int = 0
	var reach_41_f41: int = 0
	var sum_max_f12: int = 0; var sum_max_f24: int = 0; var sum_max_f36: int = 0
	var sum_cur_f12: int = 0; var sum_cur_f24: int = 0; var sum_cur_f36: int = 0
	var max_f36_seen: int = 0
	var sum_spent: int = 0; var sum_rem_gold: int = 0; var sum_bought: int = 0

	for s_i in range(SEEDS_COUNT):
		var seed_v: int = 23000 + s_i
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_v
		rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", seed_v)
		var stats_acc: Dictionary = {"spent": 0, "count": 0}
		for act in [1, 2, 3]:
			rd.set("current_act", act)
			var act_gold_mult: float = BalanceCurveService.get_act_gold_mult(act)
			for col in range(1, 13):
				var gf: int = (act - 1) * 12 + col
				rd.set("current_wave", gf)
				if col in [4, 8]:
					# 精英掉落（优先选扩容饰品）
					var drops: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(rd, 2, rng)
					var picked_e: String = ""
					for d_o: Dictionary in drops:
						var diid: String = str(d_o.get("item_id", ""))
						if VitalityEconomyService.is_expansion_vitality_item(diid):
							picked_e = diid; break
					if picked_e != "":
						rd.call("acquire_item", dr.call("get_item", picked_e))
						stats_acc["count"] = int(stats_acc["count"]) + 1
					else:
						rd.call("add_gold", PostBattleLootHelper.ELITE_SKIP_GOLD)
				elif col in [5, 10]:
					# 商店（5格 + 特价 + 1次免费刷新 + 金币充足时最多2次生命扩容定向刷新）
					ShopSpecialServices.reset_shop_visit(rd)
					var offers: Array[Dictionary] = ShopService.roll_shop_offers(gf, "day_frontyard", 5, 1.0, rng)
					PostBattleLootHelper.apply_on_sale_tag(offers, rng)
					_buy_vit_from_offers(rd, dr, offers, stats_acc)
					var free_fresh: Array[Dictionary] = ShopService.roll_shop_offers(gf, "day_frontyard", 5, 1.0, rng)
					_buy_vit_from_offers(rd, dr, free_fresh, stats_acc)
					for _tr_i in range(2):
						var rc: int = ShopSpecialServices.get_targeted_reroll_cost(rd)
						if int(rd.get("gold")) < rc + 50:
							break
						var tr_res: Dictionary = ShopSpecialServices.roll_targeted_offers(rd, 5, rng, "vitality")
						if bool(tr_res.get("ok", false)):
							stats_acc["spent"] = int(stats_acc["spent"]) + rc
							_buy_vit_from_offers(rd, dr, tr_res.get("offers", []) as Array[Dictionary], stats_acc)
				elif col == 6:
					# 营地百分比回血（15%，保底2）
					rd.call("heal_run_lives", BalanceCurveService.get_rest_heal(act, RunModifierHelper.get_max_lives(rd), 0))
				elif col == 7:
					# 秘藏宝箱：直接拿金币投入生命构筑
					rd.call("add_gold", int(BalanceCurveService.get_treasure_rewards(act)["gold"]))
				else:
					var mod_id: String = "boss" if col == 12 else "calm"
					var g_set: Dictionary = EconomyService.settle_wave_gold(gf, {"id": mod_id}, {}, int(rd.get("run_lives")), int(rd.get("run_lives")), 0, 120, int(rd.get("gold")), "normal", 0, col)
					rd.call("add_gold", int(round(float(g_set["total_gold"]) * act_gold_mult)))
				if col == 12:
					var m_hp: int = RunModifierHelper.get_max_lives(rd)
					var c_hp: int = int(rd.get("run_lives"))
					if act == 1:
						sum_max_f12 += m_hp; sum_cur_f12 += c_hp
						if c_hp >= 11: reach_11_f12 += 1
					elif act == 2:
						sum_max_f24 += m_hp; sum_cur_f24 += c_hp
						if c_hp >= 21: reach_21_f24 += 1
					elif act == 3:
						sum_max_f36 += m_hp; sum_cur_f36 += c_hp
						max_f36_seen = maxi(max_f36_seen, m_hp)
						if c_hp >= 31: reach_31_f36 += 1
					if act < 3:
						var rels: Array[Dictionary] = TowerActConfig.roll_boss_relic_choices(rd.get("boss_relics") as Array, 3, rng)
						for rv: Dictionary in rels:
							if str(rv.get("id", "")) == "relic_aegis_seed":
								TowerActConfig.apply_boss_relic(rd, "relic_aegis_seed"); break
						rd.call("heal_run_lives", 1)
		# 第四幕前额外1店（含1次生命扩容定向）+1营地
		ShopSpecialServices.reset_shop_visit(rd)
		var f41_offers: Array[Dictionary] = ShopService.roll_shop_offers(39, "day_frontyard", 5, 1.0, rng)
		_buy_vit_from_offers(rd, dr, f41_offers, stats_acc)
		var f41_tr: Dictionary = ShopSpecialServices.roll_targeted_offers(rd, 5, rng, "vitality")
		if bool(f41_tr.get("ok", false)):
			stats_acc["spent"] = int(stats_acc["spent"]) + int(f41_tr.get("cost", 0))
			_buy_vit_from_offers(rd, dr, f41_tr.get("offers", []) as Array[Dictionary], stats_acc)
		rd.call("heal_run_lives", BalanceCurveService.get_rest_heal(3, RunModifierHelper.get_max_lives(rd), 0))
		if int(rd.get("run_lives")) >= 41:
			reach_41_f41 += 1
		sum_spent += int(stats_acc["spent"])
		sum_bought += int(stats_acc["count"])
		sum_rem_gold += int(rd.get("gold"))

	var f12_rate: float = float(reach_11_f12) / float(SEEDS_COUNT)
	var f24_rate: float = float(reach_21_f24) / float(SEEDS_COUNT)
	var f36_rate: float = float(reach_31_f36) / float(SEEDS_COUNT)
	var avg_f36: float = float(sum_max_f36) / float(SEEDS_COUNT)
	print("  [P2-BAL-2] 专精生命30种子: F12 avg=%.1f/%.1f (>=11:%d/%d %.0f%%) | F24 avg=%.1f/%.1f (>=21:%d/%d %.0f%%) | F36 avg=%.1f/%.1f max=%d (>=31:%d/%d %.0f%%) | F41>=41:%d/%d | avg购入=%.1f件 花费=%dG 余=%dG" % [
		float(sum_cur_f12) / SEEDS_COUNT, float(sum_max_f12) / SEEDS_COUNT, reach_11_f12, SEEDS_COUNT, f12_rate * 100.0,
		float(sum_cur_f24) / SEEDS_COUNT, float(sum_max_f24) / SEEDS_COUNT, reach_21_f24, SEEDS_COUNT, f24_rate * 100.0,
		float(sum_cur_f36) / SEEDS_COUNT, avg_f36, max_f36_seen, reach_31_f36, SEEDS_COUNT, f36_rate * 100.0,
		reach_41_f41, SEEDS_COUNT, float(sum_bought) / SEEDS_COUNT, int(sum_spent / SEEDS_COUNT), int(sum_rem_gold / SEEDS_COUNT)
	])
	rd.call("reset_run")
	_ok(r, f12_rate >= 0.50 and f24_rate >= 0.35 and f36_rate >= 0.20 and avg_f36 <= 75.0,
		"P2-BAL-2: 专精生命构筑F12/F24/F36逃生线可达且未失控膨胀",
		"F12=%.0f%% F24=%.0f%% F36=%.0f%% avg36=%.1f" % [f12_rate * 100.0, f24_rate * 100.0, f36_rate * 100.0, avg_f36])
	await r.get_tree().process_frame


static func _test_bal3_double_escape_cost_and_anti_afk(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 24001)
	RunModifierHelper.add_max_lives_bonus(rd, 35, false)
	rd.set("run_lives", 28)
	var hp_after_esc1: int = int(rd.get("run_lives")) - VitalityEconomyService.get_next_boss_penalty(rd)
	rd.set("run_lives", hp_after_esc1)
	# 逃生跨幕不回血：无休整直接迎战第2幕Boss（20♥）必死，营地仅回15%无法抵消空城摆烂
	rd.set("current_act", 2)
	var pen2: int = VitalityEconomyService.get_next_boss_penalty(rd)
	var camp_heal_1: int = BalanceCurveService.get_rest_heal(2, RunModifierHelper.get_max_lives(rd), 0)
	var die_without_heal: bool = hp_after_esc1 <= pen2
	# 空城放掉普通波次18只僵尸（1只=1♥）必然大幅失血且营地15%回血无法补平
	var afk_loss: int = 18
	var net_afk: int = camp_heal_1 - afk_loss
	rd.call("reset_run")
	_ok(r, hp_after_esc1 == 18 and pen2 == 20 and camp_heal_1 == 6 and die_without_heal and net_afk < -10,
		"P2-BAL-3: 连续两次Boss逃生合计失血30♥且营地15%回血无法支撑空城摆烂",
		"esc1=%d pen2=%d camp=%d net_afk=%d" % [hp_after_esc1, pen2, camp_heal_1, net_afk])
	await r.get_tree().process_frame


static func _test_bal4_masochist_dps_comparison(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var rep_pd: PlantData = dr.call("get_plant", "repeater") as PlantData
	var dps_map: Dictionary = {}
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	for bid: String in ["masochist", "ocd", "warlord", "bipolar", "miser"]:
		rd.call("start_brain_run", bid, ["repeater", "wallnut"], "day_frontyard", "normal", 25001)
		if bid == "masochist":
			RunModifierHelper.add_max_lives_bonus(rd, 25, false)
			rd.set("run_lives", 25)
			rd.call("acquire_item", dr.call("get_item", "blood_converter"))
			BloodEventHelper.pay_current_lives(rd, 6)
		var rt: Node = gm.brain_runtime
		rt.call("on_battle_start")
		VitalityCombatEffects.on_battle_start(gm, rd)
		if bid == "ocd":
			rt.set("ocd_stacks", 5)
			var bs: Dictionary = rd.get("brain_state") as Dictionary
			bs["ocd_perm"] = 4
		elif bid == "bipolar":
			rt.set("bipolar_stance", "red")
		elif bid == "miser":
			gm.current_sun = 400
		elif bid == "warlord":
			rt.set("warlord_frenzy_timer", 2.0)
		var dmg: float = StatPipeline.get_plant_stat(rep_pd, "attack_damage", 2, 0, 0)
		var cd: float = StatPipeline.get_plant_stat(rep_pd, "attack_cooldown", 2, 0, 0)
		dps_map[bid] = dmg / maxf(0.1, cd)
	await r.call("_free_game", gm)
	var other_dps: Array[float] = [float(dps_map["ocd"]), float(dps_map["warlord"]), float(dps_map["bipolar"]), float(dps_map["miser"])]
	other_dps.sort()
	var med_other: float = (other_dps[1] + other_dps[2]) * 0.5
	var max_other: float = other_dps[3]
	var maso_dps: float = float(dps_map["masochist"])
	var ratio_med: float = maso_dps / maxf(1.0, med_other)
	var ratio_max: float = maso_dps / maxf(1.0, max_other)
	print("  [P2-BAL-4] 2阶双发射手有效DPS对比: M大脑血怒=%.1f | ocd=%.1f | warlord=%.1f | bipolar红=%.1f | miser400=%.1f | M/中位=%.2f× M/最高=%.2f×" % [
		maso_dps, float(dps_map["ocd"]), float(dps_map["warlord"]), float(dps_map["bipolar"]), float(dps_map["miser"]), ratio_med, ratio_max
	])
	rd.call("reset_run")
	_ok(r, ratio_med >= 0.85 and ratio_max <= 1.35,
		"P2-BAL-4: M大脑血怒过载DPS具竞争力且未失衡碾压纯输出大脑",
		"maso=%.1f med=%.1f max=%.1f" % [maso_dps, med_other, max_other])


static func _test_bal5_endless_travel_and_high_hp(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 26001)
	RunModifierHelper.set_mod(rd, "travel_continue_ready", true)
	RunModifierHelper.set_mod(rd, "travel_continue_snapshot", [])
	TravelRunService.enter_from_victory(rd)
	var pens: Array[int] = []
	for rnd in [6, 12, 18, 24, 30]:
		var st: Dictionary = TravelRunService.get_state(rd)
		st["round"] = rnd
		TravelRunService.set_state(rd, st)
		pens.append(VitalityEconomyService.get_next_boss_penalty(rd))
	var mono_ok: bool = pens == [15, 20, 25, 30, 35]
	RunModifierHelper.add_max_lives_bonus(rd, 155, false)
	rd.set("run_lives", 140)
	var high_hp_ok: bool = (
		RunModifierHelper.get_max_lives(rd) == 160
		and VitalityEconomyService.get_tier_price_mult(160) >= 3.20
		and BalanceCurveService.get_rest_heal(3, 160, 0) == 24
		and BalanceCurveService.get_rest_heal(3, 160, 5) == 16
	)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.hud.update_lives(140)
	var hud_ok: bool = gm.hud.lives_label.text == "140/160"
	await r.call("_free_game", gm)
	TravelSaveService.clear_save()
	rd.call("reset_run")
	_ok(r, mono_ok and high_hp_ok and hud_ok,
		"P2-BAL-5: 无尽旅行罚命单调递增(15->35)且160♥高血量定价/回血/HUD稳定",
		"pens=%s max160=%s hud=%s" % [str(pens), str(high_hp_ok), str(hud_ok)])


static func _test_bal6_ui_polish_assertions(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "masochist", ["peashooter"], "day_frontyard", "normal", 27001)
	RunModifierHelper.add_max_lives_bonus(rd, 25, false)
	rd.set("run_lives", 25)
	BloodEventHelper.pay_current_lives(rd, 6)
	var banner_txt: String = MapBrainBanner._format_persistent_stacks("masochist", rd.get("brain_state") as Dictionary)
	var banner_ok: bool = banner_txt.contains("永久起手+1/4") and banner_txt.contains("下战血怒+6")
	var tag_txt: String = ShopUIRenderer._get_offer_top_tag({"item_id": "filler_spare_sod"}, false, false, 0, 0, 0, false, false)
	var tag_ok: bool = tag_txt.contains("扩容溢价")
	rd.set("gold", 500)
	ShopSpecialServices.reset_shop_visit(rd)
	var tr_rng: RandomNumberGenerator = RandomNumberGenerator.new(); tr_rng.seed = 27009
	var tr_vit: Dictionary = ShopSpecialServices.roll_targeted_offers(rd, 5, tr_rng, "vitality")
	var tr_offers: Array = tr_vit.get("offers", []) as Array
	var tr_vit_ok: bool = bool(tr_vit.get("ok", false)) and not tr_offers.is_empty() and str((tr_offers[0] as Dictionary).get("counter_tag", "")) == "生命定向" and VitalityEconomyService.is_expansion_vitality_item(str((tr_offers[0] as Dictionary).get("item_id", "")))
	RunModifierHelper.set_mod(rd, "travel_continue_ready", true)
	RunModifierHelper.set_mod(rd, "travel_continue_snapshot", [])
	TravelRunService.enter_from_victory(rd)
	rd.set("last_wave_settlement", {"travel_boss_escaped": true, "escape_penalty": 15})
	var hub: Control = (load("res://scenes/ui/travel_hub.tscn") as PackedScene).instantiate() as Control
	r.add_child(hub)
	await r.get_tree().process_frame
	var top_lbl: Label = hub.get("_top_lbl") as Label
	var hint_lbl: Label = hub.get("_hint_lbl") as Label
	var hub_ok: bool = top_lbl != null and top_lbl.text.contains("首领-15♥") and hint_lbl != null and hint_lbl.text.contains("上轮首领重罚逃生")
	hub.queue_free()
	TravelSaveService.clear_save()
	rd.call("reset_run")
	await r.get_tree().process_frame
	_ok(r, banner_ok and tag_ok and tr_vit_ok and hub_ok,
		"P2-BAL-6: 地图横幅血怒状态、商店扩容溢价角标、生命扩容定向与旅行营地提示渲染正常",
		"ban=%s tag=%s tr_vit=%s hub=%s" % [banner_txt, tag_txt, str(tr_vit_ok), str(hub_ok)])
