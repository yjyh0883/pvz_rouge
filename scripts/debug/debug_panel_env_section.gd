extends RefCounted
class_name DebugPanelEnvSection

## 调试面板「即时气象与时间」紧凑区块（下拉选中即生效，省去多余应用按钮）


static func build(host: Control, cp: Node, syncing: Array, notify: Callable) -> Dictionary:
	var card := DebugThemeHelper.make_card()
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	card.add_child(cv)
	host.add_child(card)

	var env_hdr := HBoxContainer.new()
	env_hdr.add_theme_constant_override("separation", 4)
	env_hdr.add_child(DebugThemeHelper.make_label("气象与时间（选中即生效）", DebugThemeHelper.TXT_MUTED, 10))
	var env_lbl := DebugThemeHelper.make_label("", DebugThemeHelper.COL_AMBER, 10)
	env_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	env_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	env_hdr.add_child(env_lbl)
	cv.add_child(env_hdr)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 4)
	var w_opt := OptionButton.new()
	w_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_opt.custom_minimum_size = Vector2(0.0, 23.0)
	for entry in DebugPanelTabs.WEATHER_OPTIONS:
		w_opt.add_item(str(entry[1]))
	w_row.add_child(w_opt)

	var ov_opt := OptionButton.new()
	ov_opt.custom_minimum_size = Vector2(60.0, 23.0)
	for ov in DebugEnvActions.OVERLAY_OPTIONS:
		ov_opt.add_item(str(ov[1]))
	w_row.add_child(ov_opt)

	var bolt_btn := DebugThemeHelper.make_flat_btn("⚡ 落雷", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		var gm := DebugActions.get_game_manager(cp.get_tree())
		if gm != null and gm.environment_controller != null:
			gm.environment_controller.trigger_lightning_now()
			notify.call("已触发落雷")
	, 23.0, 10)
	bolt_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bolt_btn.custom_minimum_size = Vector2(56.0, 23.0)
	w_row.add_child(bolt_btn)
	cv.add_child(w_row)

	var apply_weather := func() -> void:
		if bool(syncing[0]):
			return
		var w_key := str(DebugPanelTabs.WEATHER_OPTIONS[w_opt.selected][0])
		var o_key := str(DebugEnvActions.OVERLAY_OPTIONS[ov_opt.selected][0])
		if DebugEnvActions.apply_weather(cp.get_tree(), w_key, o_key):
			notify.call("气象 -> %s" % str(DebugPanelTabs.WEATHER_OPTIONS[w_opt.selected][1]))
	w_opt.item_selected.connect(func(_i: int) -> void: apply_weather.call())
	ov_opt.item_selected.connect(func(_i: int) -> void: apply_weather.call())

	var tod_row := HBoxContainer.new()
	tod_row.add_theme_constant_override("separation", 3)
	var tod_btns: Dictionary = {}
	var sync_ref: Array[Callable] = [Callable()]
	for entry in DebugEnvActions.TOD_OPTIONS:
		var t_key := str(entry[0])
		var t_name := str(entry[1])
		var tb := DebugThemeHelper.make_flat_btn(t_name, DebugThemeHelper.COL_NEUTRAL, func() -> void:
			DebugEnvActions.apply_time_of_day(cp.get_tree(), t_key, true)
			notify.call("时辰 -> %s" % t_name)
			if sync_ref[0].is_valid(): sync_ref[0].call()
		, 22.0, 10)
		tod_row.add_child(tb)
		tod_btns[t_key] = tb
	var season_opt := OptionButton.new()
	season_opt.custom_minimum_size = Vector2(54.0, 22.0)
	for se in DebugEnvActions.SEASON_OPTIONS:
		season_opt.add_item(str(se[1]) + "季")
	season_opt.item_selected.connect(func(idx: int) -> void:
		if not bool(syncing[0]):
			DebugEnvActions.set_season(cp.get_tree(), idx)
			notify.call("季节 -> %s季" % str(DebugEnvActions.SEASON_OPTIONS[idx][1]))
			if sync_ref[0].is_valid(): sync_ref[0].call()
	)
	tod_row.add_child(season_opt)
	cv.add_child(tod_row)

	var clk_row := HBoxContainer.new()
	clk_row.add_theme_constant_override("separation", 3)
	var clk_btns: Array[Button] = []
	for dh in [-6, -1, 1, 6]:
		var delta_h: int = int(dh)
		var cb := DebugThemeHelper.make_flat_btn("%+dh" % delta_h, DebugThemeHelper.COL_NEUTRAL, func() -> void:
			DebugEnvActions.shift_hours(cp.get_tree(), delta_h)
			notify.call("时钟 %+dh" % delta_h)
			if sync_ref[0].is_valid(): sync_ref[0].call()
		, 21.0, 10)
		clk_row.add_child(cb)
		clk_btns.append(cb)
	cv.add_child(clk_row)

	var sync_env := func(in_combat: bool) -> void:
		env_lbl.text = DebugEnvActions.get_env_summary(cp.get_tree())
		w_opt.disabled = not in_combat
		ov_opt.disabled = not in_combat
		bolt_btn.disabled = not in_combat
		var gm := DebugActions.get_game_manager(cp.get_tree())
		if gm != null and gm.environment_controller != null:
			var env := gm.environment_controller
			for wi in range(DebugPanelTabs.WEATHER_OPTIONS.size()):
				if str(DebugPanelTabs.WEATHER_OPTIONS[wi][0]) == env.current_primary:
					w_opt.selected = wi; break
			for oi in range(DebugEnvActions.OVERLAY_OPTIONS.size()):
				if str(DebugEnvActions.OVERLAY_OPTIONS[oi][0]) == env.current_overlay:
					ov_opt.selected = oi; break
		var rd := cp.get_tree().root.get_node_or_null("RunData") if cp.get_tree() != null else null
		if rd != null:
			var st := RunTimeService.get_state(rd)
			season_opt.selected = clampi(int(st.get("season_index", 0)), 0, 3)
			var cur_tod := gm.environment_controller.time_of_day if (gm != null and gm.environment_controller != null) else RunTimeService.resolve_time_of_day(int(st.get("total_hours", RunTimeService.START_HOUR)))
			for tk_v in tod_btns:
				var tk := str(tk_v)
				var is_cur := (tk == cur_tod)
				DebugThemeHelper.style_button(tod_btns[tk_v] as Button, DebugThemeHelper.COL_ACTIVE if is_cur else DebugThemeHelper.COL_NEUTRAL, DebugThemeHelper.TXT_ON if is_cur else DebugThemeHelper.TXT_MAIN)

	sync_ref[0] = func() -> void:
		sync_env.call(DebugActions.get_game_manager(cp.get_tree()) != null)
	return {"sync": sync_env, "popups": [w_opt, ov_opt, season_opt]}
