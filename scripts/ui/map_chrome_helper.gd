extends RefCounted
class_name MapChromeHelper



const GOLD_SEL: = Color(1.0, 0.86, 0.28, 1.0)
const SUBTLE_BORDER: = Color(0.42, 0.3, 0.16, 0.72)


static func build_header_badges(header: Panel, opts: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	if header == null:
		return out
	for old_n in ["ActDotsPill", "ClockPill", "BrainHoverBadge", "LevelExpPill", "EndingSealStrip"]:
		var old: = header.get_node_or_null(old_n)
		if old != null:
			header.remove_child(old);old.queue_free()

	var g_floor: = int(opts.get("global_floor", 0))
	var t_floors: = maxi(1, int(opts.get("total_floors", TowerActConfig.TOTAL_ACTS * TowerActConfig.LAYERS_PER_ACT)))
	var act_count: = 4 if (t_floors > 3 * TowerActConfig.LAYERS_PER_ACT or int(opts.get("current_act", 1)) >= 4) else 3
	var cur_act: = clampi(int(opts.get("current_act", 1)), 1, act_count)
	var cur_layer: = maxi(0, int(opts.get("current_layer", 0)))
	var max_layers: = maxi(1, int(opts.get("act_layers", EndingRouteCatalog.get_layers_for_act(cur_act))))
	var cleared_acts: Array = opts.get("cleared_acts", []) as Array
	var boss_name: = str(opts.get("boss_name", ""))

	var dots_pill: = Panel.new()
	dots_pill.name = "ActDotsPill"
	dots_pill.position = Vector2(254.0, 12.0);dots_pill.size = Vector2(146.0 if act_count >= 4 else 134.0, 32.0)
	dots_pill.mouse_filter = Control.MOUSE_FILTER_PASS
	var act_col: = TowerActConfig.get_act(cur_act).get("accent_color", GOLD_SEL) as Color
	dots_pill.add_theme_stylebox_override("panel", _pill_style(Color(0.11, 0.09, 0.06, 0.88), SUBTLE_BORDER, 14))
	var d_lines: Array[String] = []
	var d_syms: Array[String] = []
	for a in range(1, act_count + 1):
		var done: = a in cleared_acts
		var is_cur: = (a == cur_act)
		d_syms.append("✓" if done else ("●" if is_cur else "○"))
		var acfg: = TowerActConfig.get_act(a)
		var st_txt: = "已通关" if done else (("第 %d/%d 层" % [cur_layer, max_layers]) if is_cur else "🔒")
		d_lines.append("%s %s · %s" % [d_syms[a - 1], str(acfg.get("name", "第%d幕" % a)), st_txt])
	d_lines.append("总进度：%d/%d 层 | 本幕首领：%s" % [g_floor, t_floors, boss_name if boss_name != "" else "未知"])
	dots_pill.tooltip_text = "\n".join(d_lines)

	var d_lbl: = Label.new()
	d_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;d_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	d_lbl.text = "%s  %d/%d" % [" ".join(d_syms), cur_layer, max_layers]
	d_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 16, 18))
	d_lbl.add_theme_color_override("font_color", act_col)
	dots_pill.add_child(d_lbl)
	header.add_child(dots_pill)
	out.append(dots_pill)

	if opts.has("time_state") and opts["time_state"] is Dictionary:
		var clock_pill: = _build_clock_pill(opts["time_state"] as Dictionary)
		header.add_child(clock_pill)
		out.append(clock_pill)

	var exp_pill: Panel = build_level_exp_pill(
		header,
		int(opts.get("player_level", 1)),
		int(opts.get("brain_cells", 0)),
		int(opts.get("xp_needed", 145)),
		int(opts.get("pending_level_ups", 0))
	)
	out.append(exp_pill)
	if SecretSeedService.is_active():
		var ss_id := SecretSeedService.get_id()
		var ss_pill := Panel.new(); ss_pill.name = "SecretSeedBadge"
		ss_pill.position = Vector2(398.0 if act_count < 4 else 410.0, 12.0); ss_pill.size = Vector2(118.0, 32.0)
		ss_pill.add_theme_stylebox_override("panel", _pill_style(Color(0.18, 0.11, 0.22, 0.94), SecretSeedCatalog.get_color(ss_id), 12))
		var ss_l := Label.new(); ss_l.set_anchors_preset(Control.PRESET_FULL_RECT); ss_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ss_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ss_l.text = "★ " + SecretSeedCatalog.get_display_name(ss_id).left(4); ss_l.add_theme_font_size_override("font_size", 12); ss_l.add_theme_color_override("font_color", SecretSeedCatalog.get_color(ss_id))
		ss_pill.tooltip_text = "彩蛋种子：" + SecretSeedService.get_display_seed(); ss_pill.add_child(ss_l); header.add_child(ss_pill); out.append(ss_pill)
	return out


static func build_ending_seal_strip(map_frame: Control) -> Control:
	if map_frame == null:
		return null
	var old: = map_frame.get_node_or_null("EndingSealStrip")
	if old != null:
		map_frame.remove_child(old);old.queue_free()
	var owned: = EndingRouteCatalog.get_owned_routes()
	if owned.is_empty():
		return null
	var row: = HBoxContainer.new()
	row.name = "EndingSealStrip"
	row.position = Vector2(14.0, 14.0)
	row.size = Vector2(float(owned.size()) * 34.0, 32.0)
	row.add_theme_constant_override("separation", 4)
	var dual_act3: = EndingRouteCatalog.get_owned_routes(null, "act3_replace").size() >= 2
	for rid in owned:
		var def: = EndingRouteCatalog.get_route_def(rid)
		var ac: Color = def.get("accent_color", GOLD_SEL) as Color
		var chip: = Panel.new()
		chip.custom_minimum_size = Vector2(30.0, 30.0)
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chip.add_theme_stylebox_override("panel", _pill_style(Color(0.14, 0.1, 0.08, 0.94), ac, 15))
		var tip: = "结局印记 · %s\n→ %s\n%s" % [str(def.get("name", rid)), str(def.get("act_name", "")), str(def.get("effect_summary", ""))]
		if dual_act3 and str(def.get("slot", "")) == "act3_replace":
			tip += "\n★ 第 II 幕结束开启【异界罗盘抉择】（双印记通关达成真结局）"
		elif owned.size() >= 2:
			tip += "\n★ 已持有多枚印记：通关将达成【真结局 · 裂界征服者】"
		chip.tooltip_text = tip
		var ico: = TextureRect.new()
		ico.position = Vector2(3.0, 3.0);ico.size = Vector2(24.0, 24.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture = VisualAssets.get_texture(str(def.get("icon_path", "")))
		chip.add_child(ico)
		row.add_child(chip)
	map_frame.add_child(row)
	return row


static func _build_clock_pill(ts: Dictionary) -> Panel:
	var total_h: = int(ts.get("total_hours", RunTimeService.START_HOUR))
	var s_idx: = int(ts.get("season_index", 0))
	var s_name: = SeasonMapDirector.get_season_name(s_idx)
	var s_col: = SeasonMapDirector.get_season_color(s_idx)
	var tod: = RunTimeService.resolve_time_of_day(total_h)
	var tod_lbl: = RunTimeService.get_time_label(tod)
	var pill: = Panel.new()
	pill.name = "ClockPill"
	pill.position = Vector2(406.0, 12.0);pill.size = Vector2(124.0, 32.0)
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	pill.add_theme_stylebox_override("panel", _pill_style(Color(0.11, 0.09, 0.06, 0.88), s_col * Color(0.85, 0.85, 0.85, 0.72), 14))
	var bonus_txt: = " · 脑细胞+15%" if tod == "night" else ""
	pill.tooltip_text = "%s季 · %s %s\n天阳间隔 %.1fs%s" % [s_name, RunTimeService.format_hour(total_h), tod_lbl, RunTimeService.get_sun_interval(tod), bonus_txt]
	var lbl: = Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = "%s %s" % [s_name, RunTimeService.format_hour(total_h)]
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(12, 16, 18))
	lbl.add_theme_color_override("font_color", s_col.lightened(0.14))
	pill.add_child(lbl)
	return pill


static func build_level_exp_pill(header: Panel, level: int, cur_xp: int, need_xp: int, pending_ups: int = 0) -> Panel:
	var old: Node = header.get_node_or_null("LevelExpPill")
	if old != null:
		header.remove_child(old); old.queue_free()
	var safe_lv: int = maxi(1, level)
	var safe_cur: int = maxi(0, cur_xp)
	var safe_need: int = maxi(1, need_xp)
	var ratio: float = clampf(float(safe_cur) / float(safe_need), 0.0, 1.0)

	var pill: Panel = Panel.new()
	pill.name = "LevelExpPill"
	pill.position = Vector2(900.0, 10.0)
	pill.size = Vector2(210.0, 36.0)
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	pill.add_theme_stylebox_override("panel", _pill_style(Color(0.11, 0.09, 0.06, 0.90), Color(0.54, 0.42, 0.22, 0.80), 10))

	var lv_badge: Panel = Panel.new()
	lv_badge.position = Vector2(6.0, 4.0)
	lv_badge.size = Vector2(50.0, 28.0)
	lv_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_badge.add_theme_stylebox_override("panel", _pill_style(Color(0.20, 0.15, 0.07, 0.96), GOLD_SEL, 7))
	var lv_lbl: Label = Label.new()
	lv_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv_lbl.text = "Lv.%d" % safe_lv
	lv_lbl.add_theme_font_size_override("font_size", 14)
	lv_lbl.add_theme_color_override("font_color", GOLD_SEL)
	lv_badge.add_child(lv_lbl)
	pill.add_child(lv_badge)

	var cap_l: Label = Label.new()
	cap_l.position = Vector2(62.0, 3.0); cap_l.size = Vector2(44.0, 14.0)
	cap_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_l.text = "经验"
	cap_l.add_theme_font_size_override("font_size", 10)
	cap_l.add_theme_color_override("font_color", Color(0.84, 0.78, 0.64))
	pill.add_child(cap_l)

	var num_l: Label = Label.new()
	num_l.position = Vector2(106.0, 2.0); num_l.size = Vector2(96.0, 15.0)
	num_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num_l.text = "%d/%d" % [safe_cur, safe_need]
	num_l.add_theme_font_size_override("font_size", 11)
	num_l.add_theme_color_override("font_color", Color(0.92, 0.97, 0.86))
	pill.add_child(num_l)

	var track: Panel = Panel.new()
	track.name = "ExpBarTrack"
	track.position = Vector2(62.0, 20.0); track.size = Vector2(140.0, 9.0)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override("panel", _pill_style(Color(0.18, 0.15, 0.11, 0.95), Color(0.42, 0.34, 0.20, 0.75), 4))
	pill.add_child(track)

	var fill: Panel = Panel.new()
	fill.name = "ExpBarFill"
	fill.position = Vector2(1.0, 1.0)
	fill.size = Vector2(roundf(138.0 * ratio), 7.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f_sb: StyleBoxFlat = StyleBoxFlat.new()
	f_sb.bg_color = Color(0.44, 0.92, 0.48, 0.96)
	f_sb.set_corner_radius_all(3)
	fill.add_theme_stylebox_override("panel", f_sb)
	fill.visible = ratio > 0.0
	track.add_child(fill)

	var b: Dictionary = BrainExpService.get_level_stat_bonuses(safe_lv)
	var tip: String = "大脑等级 Lv.%d（经验 %d/%d）\n伤害 +%d%% · 生命 +%d%% · 产阳 +%d%%" % [
		safe_lv, safe_cur, safe_need,
		int(round(float(b.get("damage_pct", 0.0)) * 100.0)),
		int(round(float(b.get("plant_hp_pct", 0.0)) * 100.0)),
		int(round(float(b.get("sun_efficiency", 0.0)) * 100.0)),
	]
	if pending_ups > 0:
		tip += "\n★ 有 %d 次待选升级强化" % pending_ups
	pill.tooltip_text = tip
	header.add_child(pill)
	return pill


static func _pill_style(bg: Color, border: Color, rad: int) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg;sb.border_color = border
	sb.set_border_width_all(1);sb.set_corner_radius_all(rad)
	return sb
