extends RefCounted
class_name BalanceRoundSixP3Test

## 第六轮 P3 回归测试：商店三大后期消费项、事件战局债与纯幸运占比、高难度维修/利息/营地修车上限


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


static func run(r: Node) -> void:
	print("\n---------- Z4. 第六轮 P3 商店消费槽/事件战局债/高难度阶梯经济 ----------")
	_test_shop_special_services(r)
	_test_events_and_battle_debt(r)
	_test_tiered_economy_and_camp_caps(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_shop_special_services(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 66301)
	RunData.gold = 500
	EconomyService.begin_shop_visit(RunData)
	CardInscriptionService.apply_to_slot(RunData, 0, "vanguard", 0, false)
	var g0 := RunData.gold
	var rf := ShopSpecialServices.reforge_inscription(RunData, 0, "sniper")
	var rf_ok := bool(rf.get("ok", false)) and RunData.gold == g0 - ShopSpecialServices.REFORGE_BASE_COST and str((RunData.deck[0] as Dictionary).get("inscription", "")) == "sniper"

	var old_it := DataRegistry.get_item("sharp_thorns")
	if old_it == null:
		old_it = DataRegistry.get_item("heavy_pea")
	RunData.acquire_item(old_it)
	var dmg_before := float(RunData.stats.get("damage_pct", 0.0))
	var cands := ShopSpecialServices.roll_swap_candidates(RunData, old_it.item_id, 3, RunRngService.derive_rng(66301, "sw", 1))
	var sw_ok := false
	if not cands.is_empty():
		var g1 := RunData.gold
		var sw := ShopSpecialServices.execute_item_swap(RunData, old_it.item_id, cands[0].item_id)
		var old_gone := not (old_it.item_id in RunData.owned_items)
		var new_in := cands[0].item_id in RunData.owned_items
		var dmg_mod_ok := not old_it.stat_mods.has("damage_pct") or absf(float(RunData.stats.get("damage_pct", 0.0)) - (dmg_before - float(old_it.stat_mods.get("damage_pct", 0.0)) + float(cands[0].stat_mods.get("damage_pct", 0.0)))) < 0.001
		sw_ok = bool(sw.get("ok", false)) and old_gone and new_in and dmg_mod_ok and RunData.gold == g1 - ShopSpecialServices.SWAP_BASE_COST and not ShopSpecialServices.can_swap_item(RunData)

	var g2 := RunData.gold
	var tr := ShopSpecialServices.roll_targeted_offers(RunData, 4, RunRngService.derive_rng(66301, "tr", 1))
	var offers: Array = tr.get("offers", []) as Array
	var tr_ok := bool(tr.get("ok", false)) and RunData.gold == g2 - ShopSpecialServices.TARGETED_REROLL_BASE_COST and not offers.is_empty() and str((offers[0] as Dictionary).get("counter_tag", "")) == "定向核心"
	_ok(r, rf_ok and sw_ok and tr_ok,
		"R6-P3-1: 商店铭文重铸(55G)、饰品置换(60G含属性回滚/每店1次)、定向流派刷新(45G)",
		"rf=%s sw=%s tr=%s" % [str(rf_ok), str(sw_ok), str(tr_ok)])


static func _test_events_and_battle_debt(r: Node) -> void:
	var vault := MapEventService.get_event("dave_secret_vault")
	var vault_ok := str(vault.get("id", "")) == "dave_secret_vault" and (vault.get("choices", []) as Array).size() == 4
	var lucky_cnt := 0
	var total_ev := MapEventCatalog.EVENTS.size()
	for ev_v in MapEventCatalog.EVENTS:
		var ev := ev_v as Dictionary
		var eid := str(ev.get("id", ""))
		if eid in ["star_sunfield", "star_greenhouse", "gene_anvil", "dave_pod", "lost_cart"]:
			lucky_cnt += 1
	var ratio_ok := float(lucky_cnt) / maxf(1.0, float(total_ev)) >= 0.20

	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 66302)
	var debt_res := MapEventService.apply_choice(RunData, vault, 1)
	var debts := BattleDebtService.get_pending_debts(RunData)
	var node := MapNode.new()
	node.act_index = 2
	node.col = 3
	node.node_type = MapNode.NodeType.BATTLE
	node.spawn_entries = [{"id": "basic", "golden": false}]
	var sz0 := node.spawn_entries.size()
	var hz := {"id": "clear"}
	BattleDebtService.apply_pending_battle_effects(null, RunData, node, {}, hz)
	var sz1 := node.spawn_entries.size()
	var cleared := BattleDebtService.get_pending_debts(RunData).is_empty()
	_ok(r, vault_ok and ratio_ok and debts.size() == 1 and sz1 == sz0 + 2 and cleared,
		"R6-P3-2: 秘密仓库事件(4项)上线、保留>=20%纯正向事件、战局债下战兑现并清队列",
		"vault=%s ratio=%d/%d debts=%d sz=%d->%d sum=%s" % [str(vault_ok), lucky_cnt, total_ev, debts.size(), sz0, sz1, str(debt_res.get("summary", ""))])


static func _test_tiered_economy_and_camp_caps(r: Node) -> void:
	var costs_ok := true
	var expect_mower := {"normal": [20, 25, 35], "hard": [20, 30, 40], "nightmare": [25, 35, 45]}
	var expect_heal := [45, 55, 65]
	for diff: String in ["normal", "hard", "nightmare"]:
		RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", diff, 66303)
		for act_i: int in [1, 2, 3]:
			RunData.current_act = act_i
			if EconomyService.get_mower_repair_cost(RunData) != int(expect_mower[diff][act_i - 1]):
				costs_ok = false
			if EconomyService.get_heal_life_cost(RunData) != int(expect_heal[act_i - 1]):
				costs_ok = false
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "nightmare", 66304)
	var nm_base_cap := ItemRelicBonusHelper.get_interest_cap(RunData)
	RunData.add_item("filler_piggy_bank")
	var nm_cap := ItemRelicBonusHelper.get_interest_cap(RunData)
	RunData.boss_relics.append("relic_greed_chalice")
	var nm_chalice_cap := ItemRelicBonusHelper.get_interest_cap(RunData)
	var int_ok := nm_base_cap == 0 and nm_cap == 15 and nm_chalice_cap == 25

	var cap_ok := true
	var expect_camp := {"normal": 5, "hard": 3, "nightmare": 2}
	for diff: String in ["normal", "hard", "nightmare"]:
		RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", diff, 66305)
		RunData.damaged_mower_rows = [0, 1, 2, 3, 4]
		var rep := CampRestService.repair_camp_mowers(RunData)
		if rep != int(expect_camp[diff]):
			cap_ok = false
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 66306)
	AscensionConfig.apply_run_start(RunData, 5)
	RunData.damaged_mower_rows = [0, 1, 2, 3, 4]
	cap_ok = cap_ok and CampRestService.repair_camp_mowers(RunData) == 1
	_ok(r, costs_ok and int_ok and cap_ok,
		"R6-P3-3: 难度分级修车(20/25/35|20/30/40|25/35/45)、回血(45/55/65)、噩梦息顶15G及营地修车上限",
		"costs=%s int=%d/%d cap=%s" % [str(costs_ok), nm_cap, nm_chalice_cap, str(cap_ok)])
