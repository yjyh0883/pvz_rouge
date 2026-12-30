extends RefCounted
class_name AndroidGameOverScenarios

## 终局结算界面 v2.0 极简重构 6 个 Android 专项画板场景（零静态 Autoload 引用）

const GO_SCENARIOS: Array[Dictionary] = [
	{"id": "26_gameover_win_12_4act", "category": "终局结算专项", "title": "4幕真结局 · 12株双排与继续旅行", "ref_note": "GO-01"},
	{"id": "27_gameover_defeat", "category": "终局结算专项", "title": "常规战败 · 第14层与8株五字名", "ref_note": "GO-02/12"},
	{"id": "28_gameover_survival", "category": "终局结算专项", "title": "幸存结局 · 扣30♥绝境脱身", "ref_note": "GO-05"},
	{"id": "29_gameover_travel_end", "category": "终局结算专项", "title": "无尽旅行终结 · 止步第3轮", "ref_note": "旅行态"},
	{"id": "30_gameover_report_modal", "category": "终局结算专项", "title": "独立战报弹窗 · 逃生/击杀与分层", "ref_note": "战报"},
	{"id": "31_gameover_leave_confirm", "category": "终局结算专项", "title": "继续旅行防误触确认弹窗", "ref_note": "GO-09"},
]


static func get_scenarios() -> Array[Dictionary]:
	return GO_SCENARIOS


static func has_id(sid: String) -> bool:
	for s: Dictionary in GO_SCENARIOS:
		if str(s["id"]) == sid: return true
	return false


static func _wait(tree: SceneTree, n: int) -> void:
	for _i: int in range(n): await tree.process_frame


static func _seed_battles(rd: Node, count: int, dur_each: float) -> void:
	BattleMetricsService.reset_run_history()
	for _i: int in range(count):
		BattleMetricsService.begin_battle(rd, null, {"id": "calm"}, 1)
		BattleMetricsService.tick(dur_each)
		BattleMetricsService.finish_battle(true, 4, 0)


static func _seed_items(rd: Node, dr: Node, max_n: int, include_ending: bool = false) -> void:
	var items: Array[String] = []
	if include_ending:
		items.append("ending_scorch_tile")
		items.append("ending_bone_banner")
	for it: ItemData in dr.call("get_all_items"):
		if it == null or EndingRouteService.is_ending_item(it) or (it.item_id in items): continue
		items.append(it.item_id)
		if items.size() >= max_n: break
	rd.set("owned_items", items)


static func run_scenario(sid: String, sub_vp: SubViewport, tree: SceneTree, rd: Node, dr: Node) -> Dictionary:
	match sid:
		"26_gameover_win_12_4act":
			var pids: Array[String] = ["sunflower", "peashooter", "wallnut", "snow_pea", "potato_mine", "squash", "jalapeno", "fume_shroom", "kernel_pult", "starfruit", "cactus", "imitater"]
			rd.call("start_brain_run", "ocd", pids.slice(0, 6), "day_frontyard", "hard", 202641)
			for i: int in range(6, pids.size()): rd.call("add_plant_card", pids[i], 3 if i % 2 == 0 else 2, false)
			var deck_a: Array = rd.get("deck") as Array
			for j: int in range(deck_a.size()):
				(deck_a[j] as Dictionary)["star"] = 2 + (j % 3)
			CardInscriptionService.apply_to_slot(rd, 1, "vanguard", 0)
			CardInscriptionService.apply_to_slot(rd, 3, "sniper", 0)
			var im_i: int = rd.call("find_plant_slot", "imitater")
			if im_i >= 0: (deck_a[im_i] as Dictionary)["mimic_id"] = "peashooter"
			rd.set("card_slots", 12); rd.call("set_battle_loadout", pids)
			rd.set("current_act", 4); rd.set("max_acts", 4); rd.set("cleared_acts", [1, 2, 3, 4])
			rd.set("total_zombies_killed", 386); rd.set("run_lives", 4)
			rd.set("boss_relics", ["relic_butter_crown", "relic_burn_bridges"])
			_seed_items(rd, dr, 16, true)
			_seed_battles(rd, 18, 92.0)
			RunMetaHelper.set_settlement_unlocks(rd, ["已解锁进阶 A2", "达成「裂界征服者」"])
			RunModifierHelper.set_mod(rd, "travel_continue_ready", true)
			RunModifierHelper.set_mod(rd, "travel_continue_snapshot", [])
			rd.set("last_run_victory", true)
			var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
			sub_vp.add_child(go); await _wait(tree, 4); go.finish_intro_immediately(); await _wait(tree, 4)

		"27_gameover_defeat":
			var lo: Array[String] = ["cob_cannon", "split_pea", "snow_pea", "winter_melon", "potato_mine", "twin_sunflower", "explode_o_nut", "giant_wallnut"]
			rd.call("start_brain_run", "minimalist", lo.slice(0, 6), "pool_day", "normal", 202642)
			rd.call("add_plant_card", "explode_o_nut", 2, false); rd.call("add_plant_card", "giant_wallnut", 2, false)
			rd.set("card_slots", 8); rd.call("set_battle_loadout", lo)
			rd.call("ensure_map_initialized"); rd.set("current_act", 2); rd.set("run_lives", 0)
			rd.set("total_zombies_killed", 124)
			var cmap: Dictionary = rd.get("current_map") as Dictionary
			cmap["current_layer"] = 1
			var pn := MapNode.new(); pn.act_index = 2; pn.col = 2; pn.node_name = "精英战"; pn.node_type = MapNode.NodeType.ELITE
			pn.env_hazard = {"name": "暴雨"}
			cmap["pending_node"] = pn
			rd.set("next_env_hazard", {"name": "暴雨"})
			rd.set("last_defeat_context", TowerActConfig.capture_defeat_context(rd))
			RunMetaHelper.record_act_boss_outcome(rd, 1, "killed", "盘丝蛛母", "a2_spider_queen", 0)
			_seed_items(rd, dr, 4, false)
			_seed_battles(rd, 7, 85.0)
			RunMetaHelper.set_settlement_unlocks(rd, [])
			var go2 := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
			go2.victory = false
			sub_vp.add_child(go2); await _wait(tree, 4); go2.finish_intro_immediately(); await _wait(tree, 4)

		"28_gameover_survival":
			rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut", "snow_pea", "squash", "jalapeno"], "day_frontyard", "normal", 202643)
			rd.set("current_act", 3); rd.set("run_lives", 2); rd.set("total_zombies_killed", 215)
			RunModifierHelper.set_mod(rd, BossEscapeSettlementHelper.MOD_SURVIVAL_FLAG, true)
			RunModifierHelper.set_mod(rd, BossEscapeSettlementHelper.MOD_SURVIVAL_INFO, {"act_index": 3, "boss_name": "白骨大将", "escape_penalty": 30, "lives_left": 2, "global_floor": 36, "total_floors": 36})
			_seed_items(rd, dr, 5, false)
			_seed_battles(rd, 12, 88.0)
			RunMetaHelper.set_settlement_unlocks(rd, [])
			var go3 := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
			sub_vp.add_child(go3); await _wait(tree, 4); go3.finish_intro_immediately(); await _wait(tree, 4)

		"29_gameover_travel_end":
			rd.call("start_brain_run", "warlord", ["peashooter", "repeater", "wallnut", "snow_pea", "torchwood", "spikeweed", "starfruit"], "day_frontyard", "hard", 202644)
			rd.set("card_slots", 7); rd.call("set_battle_loadout", ["peashooter", "repeater", "wallnut", "snow_pea", "torchwood", "spikeweed", "starfruit"])
			RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 3, "max_cleared_round": 2})
			rd.set("run_lives", 0); rd.set("total_zombies_killed", 520)
			_seed_items(rd, dr, 9, false)
			_seed_battles(rd, 24, 75.0)
			RunMetaHelper.set_settlement_unlocks(rd, [])
			var go4 := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
			go4.victory = false
			sub_vp.add_child(go4); await _wait(tree, 4); go4.finish_intro_immediately(); await _wait(tree, 4)

		"30_gameover_report_modal":
			rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut", "snow_pea", "potato_mine", "squash"], "day_frontyard", "normal", 202645)
			rd.call("add_plant_card", "jalapeno", 2, false); rd.call("add_plant_card", "cherry_bomb", 2, false)
			CardInscriptionService.apply_to_slot(rd, 1, "vanguard", 0)
			rd.set("card_slots", 6); rd.call("set_battle_loadout", ["sunflower", "peashooter", "wallnut", "snow_pea", "potato_mine", "squash"])
			rd.set("current_act", 3); rd.set("cleared_acts", [1, 2, 3]); rd.set("run_lives", 4); rd.set("total_zombies_killed", 248)
			rd.set("boss_relics", ["relic_butter_crown"])
			RunMetaHelper.record_act_boss_outcome(rd, 1, "escaped", "盘丝蛛母", "a2_spider_queen", 10)
			RunMetaHelper.record_act_boss_outcome(rd, 2, "escaped", "白骨元帅", "a3_baiguling_marshal", 20)
			RunMetaHelper.record_act_boss_outcome(rd, 3, "killed", "白骨大将", "a3_baiguling_lord", 0)
			_seed_items(rd, dr, 8, false)
			_seed_battles(rd, 10, 96.0)
			rd.set("last_run_victory", true)
			var go5 := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
			sub_vp.add_child(go5); await _wait(tree, 4); go5.finish_intro_immediately()
			go5.open_report_modal(""); await _wait(tree, 6)

		"31_gameover_leave_confirm":
			rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut", "snow_pea", "potato_mine", "squash"], "day_frontyard", "normal", 202646)
			rd.set("current_act", 3); rd.set("cleared_acts", [1, 2, 3]); rd.set("run_lives", 5); rd.set("total_zombies_killed", 198)
			_seed_items(rd, dr, 5, false)
			_seed_battles(rd, 9, 90.0)
			RunModifierHelper.set_mod(rd, "travel_continue_ready", true)
			RunModifierHelper.set_mod(rd, "travel_continue_snapshot", [])
			rd.set("last_run_victory", true)
			var go6 := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
			sub_vp.add_child(go6); await _wait(tree, 4); go6.finish_intro_immediately()
			go6.main_menu_button.pressed.emit(); await _wait(tree, 5)
	return {"skip_world": false}
