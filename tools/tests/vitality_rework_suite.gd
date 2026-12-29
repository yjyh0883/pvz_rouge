extends RefCounted
class_name VitalityReworkSuite

## Phase B 回归测试：无限生命/阶梯定价/营地百分比回血/旅行Boss逃生/6件新饰品/血祭事件/M大脑血怒过载（VR-1..VR-7）


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func run(r: Node) -> void:
	print("\n--- [VitalityRework] 无限生命/血祭经济/旅行逃生/M大脑联动 ---")
	await _test_vr1_uncapped_save_and_hud(r)
	await _test_vr2_tiered_pricing_and_anti_cheese(r)
	await _test_vr3_camp_pct_heal_preview_and_caps(r)
	await _test_vr4_travel_boss_escape(r)
	await _test_vr5_six_new_items_and_snapshot(r)
	await _test_vr6_blood_events_and_guardrails(r)
	await _test_vr7_masochist_blood_rage(r)


static func _test_vr1_uncapped_save_and_hud(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9601)
	rd.call("ensure_map_initialized")
	RunModifierHelper.add_max_lives_bonus(rd, 115, false)
	rd.set("run_lives", 105)
	var max_before: int = RunModifierHelper.get_max_lives(rd)
	var saved_ok: bool = RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
	rd.call("reset_run")
	var loaded_ok: bool = RunSaveService.load_into_run_data(rd) != ""
	var max_after: int = RunModifierHelper.get_max_lives(rd)
	var lives_after: int = int(rd.get("run_lives"))
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.hud.update_lives(105)
	var hud_txt: String = gm.hud.lives_label.text
	var bt_lbl: Label = gm.hud.lives_panel.get_node_or_null("BossThresholdLabel") as Label
	var bt_ok: bool = bt_lbl != null and bt_lbl.text.contains("可逃") and bt_lbl.text.contains("10")
	await r.call("_free_game", gm)
	RunSaveService.clear_save()
	rd.call("reset_run")
	_ok(r, max_before == 120 and saved_ok and loaded_ok and max_after == 120 and lives_after == 105 and hud_txt == "105/120" and bt_ok,
		"VR-1: 突破100♥存档重载完整保留且HUD显示cur/max与首领可逃门槛",
		"mb=%d ma=%d lv=%d hud=%s bt=%s" % [max_before, max_after, lives_after, hud_txt, bt_lbl.text if bt_lbl else "null"])


static func _test_vr2_tiered_pricing_and_anti_cheese(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9602)
	var m_ok: bool = (
		is_equal_approx(VitalityEconomyService.get_tier_price_mult(15), 1.00)
		and is_equal_approx(VitalityEconomyService.get_tier_price_mult(16), 1.15)
		and is_equal_approx(VitalityEconomyService.get_tier_price_mult(30), 1.35)
		and is_equal_approx(VitalityEconomyService.get_tier_price_mult(50), 1.60)
		and is_equal_approx(VitalityEconomyService.get_tier_price_mult(70), 2.00)
		and is_equal_approx(VitalityEconomyService.get_tier_price_mult(90), 2.40)
	)
	var sod: ItemData = dr.call("get_item", "filler_spare_sod") as ItemData
	var tea: ItemData = dr.call("get_item", "dave_mint_tea") as ItemData
	var non_vit: ItemData = dr.call("get_item", "heavy_pea") as ItemData
	var p_sod_low: int = EconomyService.get_item_offer_price(sod, 1, 1.0)
	var p_tea_low: int = EconomyService.get_item_offer_price(tea, 1, 1.0)
	var p_nv_low: int = EconomyService.get_item_offer_price(non_vit, 1, 1.0)
	var heal_low: int = EconomyService.get_heal_life_cost(rd)
	RunModifierHelper.add_max_lives_bonus(rd, 35, false)
	var p_sod_high: int = EconomyService.get_item_offer_price(sod, 1, 1.0)
	var p_tea_high: int = EconomyService.get_item_offer_price(tea, 1, 1.0)
	var p_nv_high: int = EconomyService.get_item_offer_price(non_vit, 1, 1.0)
	var heal_high: int = EconomyService.get_heal_life_cost(rd)
	# 血祭扣上限不得降低定价基准
	RunModifierHelper.add_max_lives_penalty(rd, 30)
	var cheese_blocked: bool = VitalityEconomyService.get_pricing_basis_lives(rd) == 40 and is_equal_approx(VitalityEconomyService.get_vitality_price_mult(sod, rd), 1.35)
	var offers: Array = [{"kind": "item", "item_id": "filler_spare_sod", "price": 10, "orig_price": 10, "sold": false}]
	VitalityEconomyService.reprice_shop_offers(offers, rd)
	var reprice_ok: bool = int((offers[0] as Dictionary)["price"]) == p_sod_high
	rd.call("reset_run")
	_ok(r, m_ok and p_sod_high > p_sod_low and p_tea_high == p_tea_low and p_nv_high == p_nv_low and heal_high == heal_low and cheese_blocked and reprice_ok,
		"VR-2: 温和阶梯溢价仅作用于扩容饰品，纯回血/服务不涨且扣上限防压价",
		"sod=%d->%d tea=%d->%d nv=%d->%d heal=%d->%d cheese=%s rep=%s" % [p_sod_low, p_sod_high, p_tea_low, p_tea_high, p_nv_low, p_nv_high, heal_low, heal_high, str(cheese_blocked), str(reprice_ok)])
	await r.get_tree().process_frame


static func _test_vr3_camp_pct_heal_preview_and_caps(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var h_ok: bool = (
		BalanceCurveService.get_rest_heal(1, 5, 0) == 2
		and BalanceCurveService.get_rest_heal(1, 20, 0) == 3
		and BalanceCurveService.get_rest_heal(1, 40, 0) == 6
		and BalanceCurveService.get_rest_heal(1, 60, 0) == 9
		and BalanceCurveService.get_rest_heal(1, 100, 0) == 15
		and BalanceCurveService.get_rest_heal(1, 5, 5) == 1
		and BalanceCurveService.get_rest_heal(1, 40, 5) == 4
		and BalanceCurveService.get_rest_heal(1, 100, 5) == 10
	)
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9603)
	RunModifierHelper.add_max_lives_bonus(rd, 45, false)
	rd.set("run_lives", 1)
	var rest_node: MapNode = MapNode.new()
	rest_node.node_type = MapNode.NodeType.REST
	rest_node.act_index = 1
	var prev_txt: String = MapEncounterTextHelper.resolve_preview(rest_node, rd)
	var prev_ok: bool = prev_txt.contains("+7")
	TowerActConfig.apply_boss_relic(rd, "relic_aegis_seed")
	var aegis_ok: bool = RunModifierHelper.get_max_lives(rd) == 52 and int(rd.get("run_lives")) == 16
	rd.set("run_lives", 1)
	rd.call("acquire_item", dr.call("get_item", "immortal_brain_charm"))
	var charm_cap_ok: bool = RunModifierHelper.get_max_lives(rd) == 57 and int(rd.get("run_lives")) == 13
	rd.call("reset_run")
	_ok(r, h_ok and prev_ok and aegis_ok and charm_cap_ok,
		"VR-3: 营地15%/10%回血、动态预览、圣盾古种限回15♥、金脑护符限回12♥",
		"h=%s prev=%s aegis=%s(max=%d hp=%d) charm=%s" % [str(h_ok), prev_txt, str(aegis_ok), RunModifierHelper.get_max_lives(rd), int(rd.get("run_lives")), str(charm_cap_ok)])
	await r.get_tree().process_frame


static func _test_vr4_travel_boss_escape(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9604)
	RunModifierHelper.set_mod(rd, "travel_continue_ready", true)
	RunModifierHelper.set_mod(rd, "travel_continue_snapshot", [])
	TravelRunService.enter_from_victory(rd)
	var st: Dictionary = TravelRunService.get_state(rd)
	st["round"] = 6
	st["pending_boss_relic"] = true
	TravelRunService.set_state(rd, st)
	var pen6: int = VitalityEconomyService.get_next_boss_penalty(rd)
	st["round"] = 18
	TravelRunService.set_state(rd, st)
	var pen18: int = VitalityEconomyService.get_next_boss_penalty(rd)
	st["round"] = 6
	TravelRunService.set_state(rd, st)
	RunModifierHelper.add_max_lives_bonus(rd, 40, false)
	rd.set("run_lives", 30)
	var g0: int = int(rd.get("gold"))
	var cells0: int = int(rd.get("brain_cells"))
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	gm.lives = 15
	gm.set_meta(BossEscapeService.META_OUTCOME, "escaped")
	gm.set_meta(BossEscapeService.META_RECORD, {"penalty": pen6, "reason": "timeout", "boss_name": "旅行首领"})
	var handled: bool = BossEscapeService.try_handle_escape_transition(gm)
	var st_after: Dictionary = TravelRunService.get_state(rd)
	var ok_all: bool = (
		handled
		and pen6 == 15 and pen18 == 25
		and TravelRunService.is_active(rd)
		and not BossEscapeSettlementHelper.is_survival_ending(rd)
		and int(st_after.get("round", 0)) == 7
		and not bool(st_after.get("pending_boss_relic", true))
		and int(rd.get("gold")) == g0
		and int(rd.get("brain_cells")) == cells0
	)
	await r.call("_free_game", gm)
	TravelSaveService.clear_save()
	rd.call("reset_run")
	_ok(r, ok_all, "VR-4: 旅行模式Boss逃生按周期递增罚命且不误判终局幸存结局、没收当轮奖励并推进轮次",
		"pen=%d/%d active=%s surv=%s rnd=%d" % [pen6, pen18, str(TravelRunService.is_active(rd)), str(BossEscapeSettlementHelper.is_survival_ending(rd)), int(st_after.get("round", 0))])


static func _test_vr5_six_new_items_and_snapshot(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["wallnut", "peashooter"], "day_frontyard", "normal", 9605)
	var base_max: int = RunModifierHelper.get_max_lives(rd)
	rd.call("acquire_item", dr.call("get_item", "giant_vitality_fruit"))
	rd.call("acquire_item", dr.call("get_item", "blood_energy_tank"))
	rd.call("acquire_item", dr.call("get_item", "life_mortgage_pact"))
	var max_ok: bool = RunModifierHelper.get_max_lives(rd) == base_max + 6 + 5 + 8
	var mortgage_ok: bool = is_equal_approx(VitalityCombatEffects.get_shop_price_mult(rd), 1.10)
	var stats_now: Dictionary = rd.get("stats") as Dictionary
	var trade_ok: bool = float(stats_now.get("damage_pct", 0.0)) < -0.07 and float(stats_now.get("sun_efficiency", 0.0)) < -0.06
	# 置换撤销生命果上限
	rd.set("gold", 999)
	ShopSpecialServices.execute_item_swap(rd, "giant_vitality_fruit", "dave_mint_tea")
	var swap_ok: bool = RunModifierHelper.get_max_lives(rd) == base_max + 5 + 8
	# 生机藤蔓快照 + 鲜血转化器 + 生命保险箱
	rd.call("acquire_item", dr.call("get_item", "vitality_vine"))
	rd.call("acquire_item", dr.call("get_item", "blood_converter"))
	rd.call("acquire_item", dr.call("get_item", "life_vault"))
	RunModifierHelper.add_max_lives_bonus(rd, 30, false)
	rd.set("run_lives", 40)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	var vine_cap_ok: bool = VitalityCombatEffects.get_vine_stacks() == 10
	var nut_pd: PlantData = dr.call("get_plant", "wallnut") as PlantData
	var def_hp_ok: bool = is_equal_approx(VitalityCombatEffects.get_defender_hp_bonus(nut_pd), 0.50)
	var thorns_ok: bool = is_equal_approx(VitalityCombatEffects.get_thorns_damage_mult(), 1.80)
	var conv_ok: bool = VitalityCombatEffects.is_converter_active() and gm.lives == 38 and is_equal_approx(VitalityCombatEffects.get_battle_speed_bonus(rd), 0.10)
	# 战中掉血不影响已快照层数
	gm.lives = 5; rd.set("run_lives", 5)
	var snap_stable: bool = VitalityCombatEffects.get_vine_stacks() == 10
	# 生命保险箱：无损给 min(20, cur)，掉血给 0
	var g_before: int = int(rd.get("gold"))
	var lv_loss: int = VitalityCombatEffects.grant_life_vault_gold(rd, 5, 38)
	var lv_win: int = VitalityCombatEffects.grant_life_vault_gold(rd, 38, 38)
	var vault_ok: bool = lv_loss == 0 and lv_win == 20 and int(rd.get("gold")) == g_before + 20
	await r.call("_free_game", gm)
	rd.call("reset_run")
	_ok(r, max_ok and mortgage_ok and trade_ok and swap_ok and vine_cap_ok and def_hp_ok and thorns_ok and conv_ok and snap_stable and vault_ok,
		"VR-5: 6件新生命/转化饰品、生机藤蔓10层快照安全、转化器与生命保险箱全部正确",
		"max=%s mort=%s trade=%s swap=%s vine=%s def=%s conv=%s snap=%s vault=%s" % [str(max_ok), str(mortgage_ok), str(trade_ok), str(swap_ok), str(vine_cap_ok), str(def_hp_ok), str(conv_ok), str(snap_stable), str(vault_ok)])


static func _test_vr6_blood_events_and_guardrails(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9606)
	rd.call("acquire_item", dr.call("get_item", "immortal_brain_charm"))
	RunModifierHelper.add_max_lives_bonus(rd, 30, false)
	rd.set("run_lives", 30)
	var rev_before: int = VitalityItemEffects.get_immortal_revive_charges(rd)
	var altar: Dictionary = MapEventService.get_event_for_run("blood_altar_covenant", rd)
	var market: Dictionary = MapEventService.get_event_for_run("crimson_black_market", rd)
	var r_evo: Dictionary = MapEventService.apply_choice(rd, altar, 0)
	var r_epi: Dictionary = MapEventService.apply_choice(rd, altar, 1)
	var r_war: Dictionary = MapEventService.apply_choice(rd, altar, 2)
	var g0: int = int(rd.get("gold"))
	var r_pawn: Dictionary = MapEventService.apply_choice(rd, market, 0)
	var r_exp: Dictionary = MapEventService.apply_choice(rd, market, 2)
	# 给 1 道诅咒后测试洗罪
	var curse_it: ItemData = dr.call("get_item", "curse_iron_carapace") as ItemData
	var purify_ok: bool = true
	if curse_it != null:
		rd.call("acquire_item", curse_it)
		rd.set("run_lives", 10)
		var market_cursed: Dictionary = MapEventService.get_event_for_run("crimson_black_market", rd)
		var r_pur: Dictionary = MapEventService.apply_choice(rd, market_cursed, 1)
		purify_ok = str(r_pur.get("summary", "")).contains("已移除诅咒") and BossCurseService.get_owned_curses(rd).is_empty()
	# 至少保留 1♥ 护栏
	rd.set("run_lives", 4)
	var r_block: Dictionary = MapEventService.apply_choice(rd, market, 0)
	var guard_ok: bool = int(rd.get("run_lives")) == 4 and str(r_block.get("summary", "")).contains("至少需保留")
	# 领取上限：战争献祭上限 3 次
	rd.set("run_lives", 20)
	MapEventService.apply_choice(rd, altar, 2)
	MapEventService.apply_choice(rd, altar, 2)
	var altar_after: Dictionary = MapEventService.get_event_for_run("blood_altar_covenant", rd)
	var cap_ok: bool = bool(((altar_after["choices"] as Array)[2] as Dictionary).get("disabled", false))
	# 不消耗复活次数
	var no_hook_ok: bool = VitalityItemEffects.get_immortal_revive_charges(rd) == rev_before
	# 旧卖血事件在高上限下动态涨价
	var legacy_cost: int = BloodEventHelper.get_scaled_legacy_life_cost(rd, 1)
	var legacy_ok: bool = legacy_cost >= 3
	var pawn_ok: bool = int(rd.get("gold")) == g0 + 120 and str(r_pawn.get("summary", "")).contains("+120G")
	var all_ok: bool = (
		str(r_evo.get("summary", "")).contains("血契进化")
		and str(r_epi.get("summary", "")).contains("禁忌移植")
		and str(r_war.get("summary", "")).contains("战争献祭")
		and pawn_ok and str(r_exp.get("summary", "")).contains("疯狂实验")
		and purify_ok and guard_ok and cap_ok and no_hook_ok and legacy_ok
	)
	rd.call("reset_run")
	_ok(r, all_ok, "VR-6: 6类血祭交易、至少保留1♥护栏、次数上限、不触发复活且旧卖血事件自适应涨价",
		"pur=%s grd=%s cap=%s nh=%s leg=%d" % [str(purify_ok), str(guard_ok), str(cap_ok), str(no_hook_ok), legacy_cost])
	await r.get_tree().process_frame


static func _test_vr7_masochist_blood_rage(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "masochist", ["peashooter", "wallnut"], "day_frontyard", "normal", 9607)
	RunModifierHelper.add_max_lives_bonus(rd, 35, false)
	rd.set("run_lives", 35)
	rd.call("acquire_item", dr.call("get_item", "blood_converter"))
	# 非战斗血祭：消耗 6♥ -> pending 6（上限6），total_lost 6 -> perm_start 1
	BloodEventHelper.pay_current_lives(rd, 4)
	BloodEventHelper.pay_current_lives(rd, 3)
	var st_pre: Dictionary = MasochistBloodHelper.get_state(rd)
	var pre_ok: bool = int(st_pre["pending_stacks"]) == 6 and int(st_pre["perm_start_stacks"]) == 1
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	var rt: Node = gm.brain_runtime
	# 开战消耗 pending(6) + perm(1) = 7 -> normal 6 + overdrive 1; 转化器 -2♥ (+4) -> normal 6 + overdrive 4(封顶)
	var n_val: int = int(rt.get("maso_stacks"))
	var od_val: int = int(rt.get("maso_overdrive_stacks"))
	var st_battle_ok: bool = n_val == 6 and od_val == 4
	var dmg_m: float = BrainTraitModifiers.get_global_damage_mult(rd, gm, rt, "masochist")
	var spd_m: float = BrainTraitModifiers.get_global_speed_mult(rd, rt, "masochist", gm)
	var mult_ok: bool = is_equal_approx(dmg_m, 1.0 + 6 * 0.06 + 4 * 0.06) and is_equal_approx(spd_m, 1.0 + 4 * 0.03)
	# Boss 逃生固定给 6 层 pending，不按 30/40♥ 线性爆表
	MasochistBloodHelper.on_boss_escape(rd, 40)
	var esc_ok: bool = int(MasochistBloodHelper.get_state(rd)["pending_stacks"]) == 6
	# 非 M大脑完全不受影响
	await r.call("_free_game", gm)
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9608)
	RunModifierHelper.add_max_lives_bonus(rd, 20, false); rd.set("run_lives", 20)
	BloodEventHelper.pay_current_lives(rd, 4)
	var iso_ok: bool = int(MasochistBloodHelper.get_state(rd)["pending_stacks"]) == 0
	rd.call("reset_run")
	_ok(r, pre_ok and st_battle_ok and mult_ok and esc_ok and iso_ok,
		"VR-7: M大脑扣血/血祭/转化器充入血怒过载(+6%伤/+3%速,封顶4层)且不干扰其他大脑",
		"pre=%s bat=%s(n=%d od=%d) dm=%.2f sm=%.2f esc=%s iso=%s" % [str(pre_ok), str(st_battle_ok), n_val, od_val, dmg_m, spd_m, str(esc_ok), str(iso_ok)])
