extends RefCounted
class_name DebugEnvActions

## 调试面板实时天气、雾霾、时辰、局内时钟与季节控制助手

const OVERLAY_OPTIONS := [
	["none", "无雾"],
	["haze_fog", "轻雾"],
	["dense_fog", "浓雾"],
]

const TOD_OPTIONS := [
	["dawn", "黎明", 6],
	["day", "白昼", 12],
	["dusk", "黄昏", 18],
	["night", "黑夜", 22],
]

const SEASON_OPTIONS := [
	[0, "春"],
	[1, "夏"],
	[2, "秋"],
	[3, "冬"],
]


static func _rd(tree: SceneTree) -> Node:
	return tree.root.get_node_or_null("RunData") if tree != null else null


static func _compat_hazard_id(primary: String, overlay: String) -> String:
	if primary == "rain":
		return "rainstorm"
	if primary == "thunderstorm":
		return "fog_lightning" if overlay != "none" else "lightning_blackout"
	if overlay == "dense_fog":
		return "fog"
	if overlay == "haze_fog":
		return "light_fog"
	return primary


static func apply_weather(tree: SceneTree, primary: String, overlay: String = "none") -> bool:
	var gm := DebugActions.get_game_manager(tree)
	if gm == null or gm.environment_controller == null:
		return false
	var env := gm.environment_controller
	var eff_ov := WeatherCatalog.resolve_overlay_for_primary(primary, overlay, env.time_of_day)
	env.set("_phase_timer", 9999.0)
	env.force_transition_to(primary, eff_ov, true)
	var title := WeatherCatalog.format_weather_title(primary, eff_ov)
	env.active_hazard["primary"] = primary
	env.active_hazard["overlay"] = eff_ov
	env.active_hazard["id"] = _compat_hazard_id(primary, eff_ov)
	env.active_hazard["name"] = title
	env.active_hazard["forecast_short"] = title
	env.active_hazard["desc"] = str(WeatherCatalog.get_primary_def(primary).get("desc", ""))
	return true


static func apply_time_of_day(tree: SceneTree, tod: String, sync_clock_hour: bool = true) -> bool:
	var rd := _rd(tree)
	if sync_clock_hour and rd != null:
		var target_h := 12
		for entry in TOD_OPTIONS:
			if str(entry[0]) == tod:
				target_h = int(entry[2])
				break
		var state := RunTimeService.ensure_state(rd)
		var cur_h := int(state.get("total_hours", RunTimeService.START_HOUR))
		var day_base := (RunTimeService.get_day_index(cur_h) - 1) * RunTimeService.DAY_HOURS
		state["total_hours"] = day_base + target_h
	var gm := DebugActions.get_game_manager(tree)
	if gm != null:
		if gm.environment_controller != null:
			var env := gm.environment_controller
			env.time_of_day = tod
			env.active_hazard["time_of_day"] = tod
			env.set("_phase_timer", 9999.0)
			env.force_transition_to(env.current_primary, env.current_overlay, true)
		var node: MapNode = rd.call("get_pending_map_node") as MapNode if (rd != null and rd.has_method("get_pending_map_node")) else null
		if gm.background != null:
			var act := node.act_index if node != null else (int(rd.get("current_act")) if rd != null else 1)
			var act_cfg := TowerActConfig.get_act(act)
			var terrain := node.terrain_preset if node != null else "standard"
			var travel_bg := str(node.wave_mod.get("travel_bg_path", "")) if node != null else ""
			var bg_path := travel_bg if travel_bg != "" else str(act_cfg.get("bg_path", "res://assets/backgrounds/lawn_day.jpg"))
			var base_tint: Color = act_cfg.get("ambient_tint", Color.WHITE) as Color
			if node != null and node.wave_mod.has("travel_tint"):
				base_tint = SceneBackgroundCatalog.parse_tint(node.wave_mod.get("travel_tint"), base_tint)
			var resolved := SceneBackgroundCatalog.resolve_background(bg_path, tod, terrain, base_tint)
			gm.background.texture = VisualAssets.get_texture(str(resolved["path"]))
			MobileBattleFraming.refresh_background_texture(gm.background)
			gm.background.modulate = resolved["tint"] as Color
		if not (node != null and str(node.wave_mod.get("id", "")) in ["conveyor", "wallnut_bowling"]):
			gm.sky_sun_interval = RunTimeService.get_sun_interval(tod)
	if rd != null:
		_refresh_map_clock_pill(tree, rd)
	return true


static func shift_hours(tree: SceneTree, delta_h: int) -> int:
	var rd := _rd(tree)
	if rd == null:
		return RunTimeService.START_HOUR
	var state := RunTimeService.ensure_state(rd)
	var cur_h := int(state.get("total_hours", RunTimeService.START_HOUR))
	var next_h := maxi(0, cur_h + delta_h)
	state["total_hours"] = next_h
	apply_time_of_day(tree, RunTimeService.resolve_time_of_day(next_h), false)
	return next_h


static func set_season(tree: SceneTree, season_idx: int) -> int:
	var s := posmod(season_idx, 4)
	var rd := _rd(tree)
	if rd != null:
		var state := RunTimeService.ensure_state(rd)
		state["season_index"] = s
	var gm := DebugActions.get_game_manager(tree)
	if gm != null and gm.environment_controller != null:
		var env := gm.environment_controller
		env.active_hazard["season_index"] = s
		env.soil.season_index = s
		env.soil.refresh_temperature(gm.grid_manager, env.current_primary, env.time_of_day, s)
	if rd != null:
		_refresh_map_clock_pill(tree, rd)
	return s


static func get_env_summary(tree: SceneTree) -> String:
	var rd := _rd(tree)
	if rd == null:
		return ""
	var state := RunTimeService.get_state(rd)
	var total_h := int(state.get("total_hours", RunTimeService.START_HOUR))
	var s_name := SeasonMapDirector.get_season_name(int(state.get("season_index", 0)))
	var gm := DebugActions.get_game_manager(tree)
	var tod := gm.environment_controller.time_of_day if (gm != null and gm.environment_controller != null) else RunTimeService.resolve_time_of_day(total_h)
	return "%s %s(%s)" % [s_name, RunTimeService.format_hour(total_h), RunTimeService.get_time_label(tod)]


static func _refresh_map_clock_pill(tree: SceneTree, rd: Node) -> void:
	if tree == null or tree.current_scene == null:
		return
	var pill := tree.current_scene.find_child("ClockPill", true, false) as Panel
	if pill == null:
		return
	var state := RunTimeService.get_state(rd)
	var total_h := int(state.get("total_hours", RunTimeService.START_HOUR))
	var s_idx := int(state.get("season_index", 0))
	var s_name := SeasonMapDirector.get_season_name(s_idx)
	var s_col := SeasonMapDirector.get_season_color(s_idx)
	var tod := RunTimeService.resolve_time_of_day(total_h)
	var tod_lbl := RunTimeService.get_time_label(tod)
	var bonus_txt := " · 脑细胞+15%" if tod == "night" else ""
	pill.tooltip_text = "%s季 · %s %s\n天阳间隔 %.1fs%s" % [s_name, RunTimeService.format_hour(total_h), tod_lbl, RunTimeService.get_sun_interval(tod), bonus_txt]
	var sb := pill.get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		var dup := (sb as StyleBoxFlat).duplicate() as StyleBoxFlat
		dup.border_color = s_col * Color(0.85, 0.85, 0.85, 0.72)
		pill.add_theme_stylebox_override("panel", dup)
	for ch in pill.get_children():
		if ch is Label:
			var lbl := ch as Label
			lbl.text = "%s %s" % [s_name, RunTimeService.format_hour(total_h)]
			lbl.add_theme_color_override("font_color", s_col.lightened(0.14))
			break
