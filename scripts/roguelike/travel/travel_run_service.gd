extends RefCounted
class_name TravelRunService



static var _active_node: MapNode = null


static func set_active_battle_node(node: MapNode) -> void :
	_active_node = node


static func clear_active_battle_node() -> void :
	_active_node = null


static func get_active_battle_node(_rd: Node = null) -> MapNode:
	return _active_node


static func is_active(rd: Node) -> bool:
	if rd == null:
		return false
	var tr: Variant = RunModifierHelper.get_mods(rd).get("travel", {})
	return tr is Dictionary and bool((tr as Dictionary).get("active", false))


static func get_state(rd: Node) -> Dictionary:
	if rd == null:
		return {}
	var tr: Variant = RunModifierHelper.get_mods(rd).get("travel", {})
	return (tr as Dictionary).duplicate(true) if tr is Dictionary else {}


static func set_state(rd: Node, st: Dictionary) -> void :
	if rd == null:
		return
	RunModifierHelper.set_mod(rd, "travel", st.duplicate(true))


static func capture_continue_snapshot(gm: Node, rd: Node) -> void :
	if gm == null or rd == null or gm.get("grid_manager") == null:
		return
	var snap: = TravelBoardSnapshot.capture(gm.get("grid_manager") as Node)
	RunModifierHelper.set_mod(rd, "travel_continue_snapshot", snap)
	RunModifierHelper.set_mod(rd, "travel_continue_ready", true)


static func can_continue_from_victory(rd: Node) -> bool:
	if rd == null or is_active(rd):
		return false
	return bool(RunModifierHelper.get_mods(rd).get("travel_continue_ready", false))


static func enter_from_victory(rd: Node) -> bool:
	if not can_continue_from_victory(rd):
		return false
	rd.set("telemetry_state", {})
	var mods: = RunModifierHelper.get_mods(rd)
	var raw_snap: Variant = mods.get("travel_continue_snapshot", [])
	var healed: = TravelBoardSnapshot.heal_snapshot(raw_snap as Array if raw_snap is Array else [], 0.2)
	RunModifierHelper.set_mod(rd, "travel_continue_ready", false)
	RunModifierHelper.set_mod(rd, "travel_continue_snapshot", [])
	RunModifierHelper.set_mod(rd, "_run_history_recorded", "")
	RunModifierHelper.set_mod(rd, "battle_log", [])
	var init_scene: = "eternal_night" if str(rd.get("selected_theme_id")) == "mist_night" else ("frost_tundra" if str(rd.get("selected_theme_id")) == "frostbite_cave" else "sun_frontyard")
	set_state(rd, {
		"active": true, 
		"round": 1, 
		"max_cleared_round": 0, 
		"scene_id": init_scene, 
		"board_snapshot": healed, 
		"pending_relocation": [], 
		"pending_contract": false, 
		"pending_migration": false, 
		"pending_boss_relic": false, 
		"shop_open": true, 
		"shop_visited_round": 0, 
		"ended_in_defeat": false, 
		"base_victory_recorded": true, 
	})
	rd.set("current_map", {})
	rd.set("current_wave", 22)
	rd.set("visited_nodes", [])
	rd.set("path_history", [])
	rd.set("act_boss_pending_advance", false)
	rd.call("heal_run_lives", 1)
	rd.call("repair_all_mowers")
	var ts: = RunTimeService.ensure_state(rd, RunTimeService.FIXED)
	ts["total_hours"] = RunTimeService.START_HOUR
	ts["season_index"] = SeasonMapDirector.SEASON_SPRING
	clear_active_battle_node()
	TravelSaveService.save_travel(rd)
	return true


static func prepare_next_battle(rd: Node, dr: Node) -> MapNode:
	var node: = TravelRoundDirector.build_round_node(rd, dr)
	_active_node = node
	rd.set("current_wave", 21 + maxi(1, int(node.wave_num)))
	rd.set("current_act", int(node.act_index))
	rd.set("next_wave_mod", node.wave_mod.duplicate(true))
	rd.set("next_env_hazard", node.env_hazard.duplicate(true))
	return node


static func on_round_cleared(gm: Node, rd: Node, lives: int, rem_sun: int) -> Dictionary:
	if rd == null or not is_active(rd):
		return {}
	var st: = get_state(rd)
	var r: = maxi(1, int(st.get("round", 1)))
	var scene: = TravelSceneCatalog.get_scene(str(st.get("scene_id", "sun_frontyard")))
	var snap: Array[Dictionary] = TravelBoardSnapshot.capture(gm.get("grid_manager") as Node) if gm != null else ([] as Array[Dictionary])
	var healed: = TravelBoardSnapshot.heal_snapshot(snap, 0.15)
	st["board_snapshot"] = healed
	st["pending_relocation"] = []
	st["ocd_relocate_grace"] = false

	rd.set("run_lives", clampi(lives, 1, RunModifierHelper.get_max_lives(rd)))
	rd.set("carryover_sun", mini(150, int(floor(float(maxi(0, rem_sun)) * 0.12))))
	var w_mod: Dictionary = rd.get("next_wave_mod") as Dictionary
	var e_haz: Dictionary = rd.get("next_env_hazard") as Dictionary
	var start_l: = int(rd.get("wave_start_lives"))
	var mow_u: = int(rd.get("wave_mowers_used"))
	var harvest: = float(StatPipeline.get_total_stats()["harvesting"])
	var eff_wave: = 21 + r
	var settle: = BrainExpService.settle_wave(eff_wave, w_mod, e_haz, lives, start_l, harvest, mow_u, r % 6 == 0, r % 6 in [3, 5])
	var exp_m: = float(DifficultyConfig.get_tier(str(rd.get("difficulty_id")))["exp_mult"])
	settle["total_exp"] = int(round(float(settle["total_exp"]) * exp_m))
	settle["exp_result"] = rd.call("add_brain_cells", int(settle["total_exp"]))
	var g_set: = EconomyService.settle_wave_gold(eff_wave, w_mod, e_haz, lives, start_l, mow_u, rem_sun, int(rd.get("gold")), str(rd.get("difficulty_id")), int(rd.get("wave_yeti_gold")))
	EconomyService.apply_battle_grade_side_effects(rd, str(g_set.get("grade", "B")))
	var g_mult: = float(scene.get("gold_mult", 1.0)) * ItemRelicBonusHelper.get_battle_gold_mult(rd) * BiomeEnvCatalog.get_battle_gold_mult(w_mod)
	EconomyService.apply_settlement_gold_mult(g_set, g_mult)
	g_set["total_gold"] = mini(260, int(g_set["total_gold"]))
	rd.call("add_gold", int(g_set["total_gold"]))
	var fert_res: = ItemRelicBonusHelper.try_golden_fertilizer_exp(rd)
	if not fert_res.is_empty():
		settle["golden_fertilizer"] = fert_res
	settle["gold_settlement"] = g_set
	settle["overlay_dismissed"] = true
	settle["travel_round"] = r
	RunTelemetryService.record(rd, "settlement", settle)
	rd.set("last_wave_settlement", settle)

	st["max_cleared_round"] = maxi(int(st.get("max_cleared_round", 0)), r)
	st["round"] = r + 1
	rd.set("current_wave", 21 + r + 1)
	st["pending_contract"] = (r % 3 == 0)
	st["pending_migration"] = (r % 3 == 0)
	st["pending_boss_relic"] = (r % 6 == 0)
	st["shop_open"] = (r % 3 == 0)
	st["shop_visited_round"] = 0
	set_state(rd, st)
	var ts_now: = RunTimeService.ensure_state(rd, RunTimeService.FIXED)
	RunTimeService.advance_hours(rd, 1)
	ts_now["season_index"] = posmod(int(r / 6), 4)
	clear_active_battle_node()
	TravelRecordService.record_progress(rd, r)
	TravelSaveService.save_travel(rd)
	return settle


static func on_travel_defeat(rd: Node) -> void :
	if rd == null or not is_active(rd):
		return
	var st: = get_state(rd)
	st["ended_in_defeat"] = true
	set_state(rd, st)
	TravelRecordService.record_defeat(rd)
	TravelSaveService.clear_save()
	clear_active_battle_node()


static func get_ocd_grace_sec(rd: Node = null) -> float:
	var use_rd: = rd
	if use_rd == null:
		var ml: = Engine.get_main_loop() as SceneTree
		use_rd = ml.root.get_node_or_null("RunData") if ml != null else null
	return 18.0 if bool(get_state(use_rd).get("ocd_relocate_grace", false)) else 8.0
