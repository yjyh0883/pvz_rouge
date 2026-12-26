extends RefCounted
class_name MapChromeHelper



const GOLD_SEL: = Color(1.0, 0.86, 0.28, 1.0)
const SUBTLE_BORDER: = Color(0.42, 0.3, 0.16, 0.72)


static func build_header_badges(header: Panel, opts: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	if header == null:
		return out
	for old_n in ["ActDotsPill", "ClockPill", "BrainHoverBadge", "EndingSealStrip"]:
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
	if cur_act<=2 and max_layers==12:
		var checkpoints: Array[String]=[]
		for gate in [4,8,12]: checkpoints.append("●" if cur_layer>=gate else ("◉" if cur_layer>=gate-4 else "○"))
		d_lbl.text="%s  %d/%d" % [" ".join(checkpoints),cur_layer,max_layers]
		dots_pill.tooltip_text+="\n本幕关底：第4关 / 第8关 / 第12关"
	else: d_lbl.text = "%s  %d/%d" % [" ".join(d_syms), cur_layer, max_layers]
	d_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 16, 18))
	d_lbl.add_theme_color_override("font_color", act_col)
	dots_pill.add_child(d_lbl)
	header.add_child(dots_pill)
	out.append(dots_pill)

	if opts.has("time_state") and opts["time_state"] is Dictionary:
		var clock_pill: = _build_clock_pill(opts["time_state"] as Dictionary)
		header.add_child(clock_pill)
		out.append(clock_pill)

	var brain_btn: = _build_brain_badge(opts, boss_name)
	header.add_child(brain_btn)
	out.append(brain_btn)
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
	row.position = Vector2(14.0, 585.0)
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


static func _build_brain_badge(opts: Dictionary, boss_name: String) -> Button:
	var brain_id: = str(opts.get("brain_id", ""))
	var hero_id: = str(opts.get("hero_id", ""))
	var diff_name: = str(opts.get("diff_name", "标准"))
	var asc: = int(opts.get("ascension", 0))
	var run_seed: = int(opts.get("run_seed", 0))
	var bs: Dictionary = opts.get("brain_state", {}) as Dictionary
	var dr: Node = opts.get("data_registry", null) as Node
	var t: = BrainTraitCatalog.get_trait(brain_id)
	var accent: Color = t.get("accent", Color(0.84, 0.56, 0.88)) as Color
	var short_n: = BrainTraitCatalog.resolve_display_name(brain_id, hero_id, dr).replace("大脑", "")

	var btn: = Button.new()
	btn.name = "BrainHoverBadge"
	btn.position = Vector2(920.0, 12.0);btn.size = Vector2(186.0, 32.0)
	btn.flat = false
	var asc_s: = ("·A%d" % asc) if asc > 0 else ""
	btn.text = "  %s %s%s" % [short_n, diff_name, asc_s]
	btn.clip_text = true;btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 17, 18))
	btn.add_theme_color_override("font_color", accent.lightened(0.18))
	var sb: = _pill_style(Color(0.13, 0.1, 0.06, 0.9), accent * Color(0.82, 0.82, 0.82, 0.72), 14)
	var sb_h: = _pill_style(Color(0.2, 0.15, 0.08, 0.96), GOLD_SEL, 14)
	btn.add_theme_stylebox_override("normal", sb)
	for st in ["hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, sb_h)

	var ico: = TextureRect.new()
	ico.position = Vector2(8.0, 7.0);ico.size = Vector2(18.0, 18.0);ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = VisualAssets.get_texture("res://assets/ui/icon_brain.png")
	btn.add_child(ico)

	var tips: Array[String] = []
	if not t.is_empty():
		tips.append("%s · [%s]" % [str(t["name"]), str(t["tag"])])
		tips.append("优势: %s" % str(t["pros"]))
		tips.append("代价: %s" % str(t["cons"]))
		var stacks: = MapBrainBanner._format_persistent_stacks(brain_id, bs)
		if stacks != "": tips.append("局内累积：%s" % stacks.strip_edges())
	else:
		tips.append(BrainTraitCatalog.resolve_display_name(brain_id, hero_id, dr))
	if boss_name != "": tips.append("本幕首领：%s" % boss_name)
	var seed_str: = RunRngService.format_seed(run_seed) if run_seed > 0 else ""
	if seed_str != "":
		tips.append("本局种子：%s" % seed_str)
		btn.pressed.connect( func() -> void :
			Sfx.play("ui_click", 0.04)
			DisplayServer.clipboard_set(seed_str)
			btn.text = "  已复制种子 %s" % seed_str
		)
	btn.tooltip_text = "\n".join(tips)
	return btn


static func build_filter_capsule(legend_bar: HBoxContainer, map_data: Array, reachable: Dictionary, current_filter: int, on_pick_filter: Callable) -> void :
	for c in legend_bar.get_children():
		legend_bar.remove_child(c);c.queue_free()

	var counts: Dictionary = {}
	var rem_total: = 0
	for layer in range(map_data.size()):
		for nv in map_data[layer]:
			var n: = nv as MapNode
			if n != null and not n.is_visited and reachable.has(n):
				var t_k: = int(n.node_type)
				counts[t_k] = int(counts.get(t_k, 0)) + 1
				rem_total += 1

	var capsule: = PanelContainer.new()
	capsule.name = "FilterCapsule"
	var cap_sb: = _pill_style(Color(0.09, 0.07, 0.05, 0.86), Color(0.46, 0.34, 0.18, 0.68), 18)
	cap_sb.content_margin_left = 10.0;cap_sb.content_margin_right = 10.0
	cap_sb.content_margin_top = 4.0;cap_sb.content_margin_bottom = 4.0
	capsule.add_theme_stylebox_override("panel", cap_sb)
	legend_bar.add_child(capsule)

	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	capsule.add_child(row)

	var specs: = [
		[-1, "全部路线", Color(0.92, 0.86, 0.58)], 
		[MapNode.NodeType.BATTLE, "普通战", Color(0.28, 0.72, 0.3)], 
		[MapNode.NodeType.ELITE, "精英战", Color(0.92, 0.48, 0.14)], 
		[MapNode.NodeType.EVENT, "奇遇", Color(0.62, 0.36, 0.88)], 
		[MapNode.NodeType.SHOP, "商店", Color(0.9, 0.74, 0.16)], 
		[MapNode.NodeType.TREASURE, "宝箱", Color(0.68, 0.84, 0.94)], 
		[MapNode.NodeType.REST, "休整", Color(0.24, 0.64, 0.88)], 
		[MapNode.NodeType.BOSS, "BOSS", Color(0.86, 0.16, 0.18)], 
	]
	for sp in specs:
		var t_val: = int(sp[0]); var t_name: = str(sp[1]); var col: Color = sp[2] as Color
		var active: = (current_filter == t_val)
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(36, 28);btn.flat = false
		if t_val == -1:
			btn.text = "";btn.add_theme_font_size_override("font_size", 14)
			btn.add_theme_color_override("font_color", GOLD_SEL if active else Color(0.86, 0.82, 0.68))
			btn.tooltip_text = "全部 · 剩余 %d" % rem_total
		else:
			btn.icon = MapPathRenderer.get_type_icon(t_val)
			btn.expand_icon = true;btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.tooltip_text = "%s · 剩余 %d" % [t_name, int(counts.get(t_val, 0))]
		var sb: = _pill_style(col.darkened(0.56) if active else Color(0.14, 0.11, 0.08, 0.75), GOLD_SEL if active else Color(0.36, 0.28, 0.16, 0.4), 12)
		sb.set_border_width_all(2 if active else 1)
		for st in ["normal", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)
		btn.add_theme_stylebox_override("hover", _pill_style(col.darkened(0.42), GOLD_SEL, 12))
		btn.pressed.connect(on_pick_filter.bind(t_val))
		row.add_child(btn)

	var sep: = ColorRect.new()
	sep.custom_minimum_size = Vector2(1, 20);sep.color = Color(0.46, 0.34, 0.18, 0.55)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE;row.add_child(sep)

	var help_btn: = Button.new()
	help_btn.custom_minimum_size = Vector2(26, 26);help_btn.text = ""
	help_btn.add_theme_font_size_override("font_size", 12)
	VisualAssets.apply_button_icon(help_btn, "res://assets/ui/ui_guide.png", 18)
	help_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_btn.tooltip_text = "绿线 已走 · 金线 可选 · 点线 前方"
	help_btn.add_theme_stylebox_override("normal", _pill_style(Color(0.16, 0.12, 0.08, 0.85), SUBTLE_BORDER, 13))
	help_btn.add_theme_stylebox_override("hover", _pill_style(Color(0.24, 0.18, 0.1, 0.95), GOLD_SEL, 13))
	row.add_child(help_btn)


static func _pill_style(bg: Color, border: Color, rad: int) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg;sb.border_color = border
	sb.set_border_width_all(1);sb.set_corner_radius_all(rad)
	return sb
