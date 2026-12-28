extends RefCounted
class_name DebugLevelActions

## 调试面板关卡跳转助手（自定义关卡构建 / 幕间地图 / 商店直达）


static func _rd(tree: SceneTree) -> Node:
	return tree.root.get_node_or_null("RunData") if tree != null else null


static func _dr(tree: SceneTree) -> Node:
	return tree.root.get_node_or_null("DataRegistry") if tree != null else null


static func build_custom_battle_node(tree: SceneTree, opts: Dictionary) -> MapNode:
	var rd := _rd(tree)
	var dr := _dr(tree)
	var act := clampi(int(opts.get("act", 1)), 1, 3)
	var is_ice := str(opts.get("terrain_preset", "")) in ["ice_lanes", "frost_basin", "frozen_lake"]
	var theme_id := "frostbite_cave" if is_ice else ("mist_night" if act == 3 else "day_frontyard")
	var theme := dr.call("get_theme", theme_id) as ThemeData if dr != null else null
	var nt_key := str(opts.get("node_type", "battle"))
	var node := MapNode.new()
	node.act_index = act
	node.col = 7 if nt_key == "boss" else (4 if nt_key == "elite" else 2)
	node.row = 1
	node.node_id = "debug_%d_%s" % [act, nt_key]
	node.node_type = MapNode.NodeType.BOSS if nt_key == "boss" else (MapNode.NodeType.ELITE if nt_key == "elite" else MapNode.NodeType.BATTLE)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var diff_id := str(rd.get("difficulty_id")) if rd != null else "normal"
	MapEncounterBuilder.populate_node_blueprint(node, theme, rng, diff_id, act)
	if nt_key == "conveyor":
		node.wave_mod = {"id": "conveyor", "name": "传送带", "desc": "调试传送带模式", "count_mult": 1.0, "exp_mult": 1.0, "speed_mult": 1.0}
	var terrain := str(opts.get("terrain_preset", ""))
	if terrain != "":
		node.terrain_preset = terrain
	var tod := str(opts.get("time_of_day", ""))
	if tod != "":
		node.time_of_day = tod
	var weather := str(opts.get("weather", ""))
	if weather != "":
		node.env_hazard = WeatherCatalog.normalize_hazard({"id": weather, "primary": weather, "overlay": "none", "intensity": 1.0}, node.time_of_day, act == 2 or node.terrain_preset in ["ice_lanes", "frost_basin", "frozen_lake"])
	node.env_hazard = WaterWeatherPolicy.sanitize(node.env_hazard, WaterWeatherPolicy.has_liquid_preset(node.terrain_preset) or WaterWeatherPolicy.has_water_plan(node.env_hazard), node.time_of_day)
	node.node_name = "[调试] 第%d幕 · %s" % [act, node.get_type_name()]
	return node


static func jump_to_custom_battle(tree: SceneTree, opts: Dictionary) -> bool:
	var rd := _rd(tree)
	if rd == null:
		return false
	if (rd.get("deck") as Array).is_empty():
		rd.call("reset_run")
	var act := clampi(int(opts.get("act", 1)), 1, 3)
	rd.set("current_act", act)
	var is_ice := str(opts.get("terrain_preset", "")) in ["ice_lanes", "frost_basin", "frozen_lake"]
	rd.set("selected_theme_id", "frostbite_cave" if is_ice else ("mist_night" if act == 3 else "day_frontyard"))
	rd.call("ensure_map_initialized")
	var node := build_custom_battle_node(tree, opts)
	rd.call("select_pending_node", node)
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(tree)
	tree.change_scene_to_file("res://scenes/game.tscn")
	return true


static func jump_to_act_map(tree: SceneTree, act_index: int) -> bool:
	var rd := _rd(tree)
	if rd == null:
		return false
	if (rd.get("deck") as Array).is_empty():
		rd.call("reset_run")
	var act := clampi(act_index, 1, 3)
	rd.set("current_act", act)
	rd.set("selected_theme_id", "mist_night" if act == 3 else "day_frontyard")
	rd.set("act_boss_pending_advance", false)
	rd.set("last_wave_settlement", {})
	(rd.get("current_map") as Dictionary).clear()
	rd.call("ensure_map_initialized")
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(tree)
	tree.change_scene_to_file("res://scenes/level_select.tscn")
	return true


static func open_shop(tree: SceneTree) -> bool:
	var rd := _rd(tree)
	if rd == null:
		return false
	if (rd.get("deck") as Array).is_empty():
		rd.call("reset_run")
	rd.set("last_wave_settlement", {})
	rd.set("shop_offer_count", 5)
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(tree)
	tree.change_scene_to_file("res://scenes/ui/shop_ui.tscn")
	return true


static func jump_to_zomboss_battle(tree: SceneTree) -> bool:
	var rd := _rd(tree)
	if rd == null:
		return false
	if (rd.get("deck") as Array).is_empty():
		rd.call("reset_run")
	rd.set("current_act", 3)
	rd.set("selected_theme_id", "mist_night")
	rd.call("ensure_map_initialized")
	var node := MapNode.new()
	node.act_index = 4
	node.col = 5
	node.row = 0
	node.node_id = "debug_zomboss_roof"
	node.node_type = MapNode.NodeType.BOSS
	node.node_name = "[调试] 僵王博士 · 屋顶决战"
	node.terrain_preset = "roof"
	node.time_of_day = "night"
	node.spawn_entries.append({"id": "dr_zomboss", "boss": true, "golden": false, "affix": ""})
	node.wave_mod = {
		"id": "boss", "name": "僵王博士决战", "desc": "原版僵王博士屋顶终战",
		"boss_id": "dr_zomboss", "boss_variant_id": "a4_dr_zomboss", "boss_name": "僵王博士 · 终顶机甲",
		"boss_skill_config_path": "res://resources/boss/a4_dr_zomboss.tres",
		"boss_portrait_path": "res://assets/ui/bosses/a4_dr_zomboss.png",
		"boss_hp_mult": 2.0, "boss_speed_mult": 1.0, "boss_bgm_id": "boss",
		"count_mult": 1.0, "exp_mult": 1.0, "speed_mult": 1.0,
	}
	node.env_hazard = WeatherCatalog.normalize_hazard({"id": "clear", "primary": "clear", "overlay": "none", "intensity": 1.0}, "night", false)
	rd.call("select_pending_node", node)
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(tree)
	tree.change_scene_to_file("res://scenes/game.tscn")
	return true
