extends RefCounted
class_name MinigameBattleService



const MINIGAME_LIVES: = 2
const WIN_GOLD: = 65
const WIN_CELLS: = 110
const CONSOLATION_GOLD: = 20


static func is_active(rd: Node) -> bool:
	return MinigameCatalog.is_battle_minigame_active(rd) or FrozenLakeDirector.is_event_battle_active(rd)


static func build_minigame_node(mg_id: String, rd: Node, dr: Node) -> MapNode:
	var n: = MapNode.new()
	n.node_type = MapNode.NodeType.BATTLE
	n.act_index = clampi(int(rd.get("current_act")) if rd else 1, 1, 3)
	n.wave_num = 1
	n.sub_waves = 2
	n.time_of_day = "day"
	n.terrain_preset = "standard"
	n.env_hazard = EnvironmentService.get_hazard_template("clear")
	var def: = MinigameCatalog.get_def(mg_id)
	n.node_name = str(def.get("title", "小游戏"))
	n.wave_mod = {"id": mg_id, "name": n.node_name, "desc": str(def.get("desc", "")), "count_mult": 1.0, "exp_mult": 1.0, "speed_mult": 1.0}
	n.spawn_entries.clear()
	if mg_id == "wallnut_bowling":
		var seq: = [
			{"id": "basic", "c": 7}, {"id": "cone", "c": 5}, {"id": "bucket", "c": 3}, {"id": "flag", "c": 1}, 
		]
		for item in seq:
			for _i in range(int(item["c"])):
				n.spawn_entries.append({"id": str(item["id"]), "golden": false})
	else:
		var act: = n.act_index
		var seq_c: = [
			{"id": "basic", "c": 6}, {"id": "cone", "c": 4 + act}, {"id": "bucket", "c": 1 + act}, {"id": "flag", "c": 1}, 
		]
		for item in seq_c:
			if dr == null or dr.call("get_zombie", str(item["id"])) != null:
				for _i in range(int(item["c"])):
					n.spawn_entries.append({"id": str(item["id"]), "golden": false})
	return n


static func setup_battle_if_active(gm: GameManager, rd: Node) -> Dictionary:
	if gm == null or not is_active(rd):
		return {}
	var dr: = gm.get_tree().root.get_node_or_null("DataRegistry") if gm.get_tree() else null
	if FrozenLakeDirector.is_event_battle_active(rd):
		var fl_node: = FrozenLakeDirector.build_event_battle_node(rd, dr)
		gm.set_meta("is_minigame_battle", true)
		gm.lives = MINIGAME_LIVES
		return {"active_node": fl_node, "wave_mod": fl_node.wave_mod, "env_hazard": fl_node.env_hazard, "use_normal_deck": true}
	var act: = MinigameCatalog.get_active_minigame(rd)
	var mg_id: = str(act.get("id", "conveyor"))
	var node: = build_minigame_node(mg_id, rd, dr)
	gm.set_meta("is_minigame_battle", true)
	gm.lives = MINIGAME_LIVES
	gm.sky_sun_interval = 0.0
	return {"active_node": node, "wave_mod": node.wave_mod, "env_hazard": node.env_hazard}


static func handle_mower_triggered(gm: GameManager, _row: int) -> bool:
	return gm != null and bool(gm.get_meta("is_minigame_battle", false))


static func handle_house_breach(gm: GameManager, rd: Node) -> bool:
	if gm == null or not bool(gm.get_meta("is_minigame_battle", false)):
		return false
	gm.lives -= 1
	FeedbackFX.shake_node(gm, 6.0, 0.24)
	if gm.hud and gm.hud.has_method("update_lives"):
		gm.hud.update_lives(maxi(0, gm.lives))
		gm.hud.show_toast("挑战剩余容错 ♥ × %d" % maxi(0, gm.lives), Color(1.0, 0.44, 0.36))
	if gm.lives <= 0:
		_finish_and_return(gm, rd, false)
	return true


static func handle_victory(gm: GameManager, rd: Node) -> void :
	if gm == null or rd == null:
		return
	_finish_and_return(gm, rd, true)


static func _finish_and_return(gm: GameManager, rd: Node, won: bool) -> void :
	if FrozenLakeDirector.is_event_battle_active(rd):
		FrozenLakeDirector.finish_event_battle(gm, rd, won)
		return
	if gm.game_state == GameManager.GameState.GAME_OVER:
		return
	gm.game_state = GameManager.GameState.GAME_OVER
	GameSpeedHelper.clear_active_scale()
	if gm.tactical_controller:
		gm.tactical_controller.reset_time_scale()
	var mg: = MinigameCatalog.get_active_minigame(rd)
	var def: = MinigameCatalog.get_def(str(mg.get("id", "conveyor")))
	var mg_title: = str(def.get("title", "小游戏"))
	if won:
		rd.call("add_gold", WIN_GOLD)
		var rng: = RunRngService.next_for_run(rd, "minigame_reward")
		var bonus_txt: = ""
		if rng.randf() < 0.5:
			bonus_txt = MapEventService.grant_random_relic(rd, rng)
		else:
			rd.call("add_brain_cells", WIN_CELLS)
			bonus_txt = "+%d 脑细胞" % WIN_CELLS
		var detail: = "+%dG · %s" % [WIN_GOLD, bonus_txt]
		MinigameCatalog.set_result_banner(rd, mg_title + " 通关", detail, true)
		rd.call("record_buff_acquired", mg_title, detail, "event")
	else:
		rd.call("add_gold", CONSOLATION_GOLD)
		MinigameCatalog.set_result_banner(rd, mg_title + " 结束", "+%dG" % CONSOLATION_GOLD, false)
		rd.call("record_buff_acquired", mg_title, "+%dG" % CONSOLATION_GOLD, "event")
	MinigameCatalog.clear_active_minigame(rd)
	gm.remove_meta("is_minigame_battle")
	rd.call("complete_pending_node")
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
	if gm.is_inside_tree():
		gm.get_tree().change_scene_to_file("res://scenes/level_select.tscn")
