extends CanvasLayer
class_name AchievementsOverlay



var _active_tab: String = "achievements"
var _tab_btns: Dictionary = {}
var _body: Control
var _title_lbl: Label


static func open(parent: Node) -> AchievementsOverlay:
	var ov: = AchievementsOverlay.new()
	parent.add_child(ov)
	return ov


func _ready() -> void :
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "AchievementsOverlay"
	_build_ui()
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: queue_free()


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _build_ui() -> void :
	var dim: = ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.02, 0.8);add_child(dim)

	var panel: = Panel.new()
	panel.position = Vector2(130, 52);panel.size = Vector2(1020, 616)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.98), Color(0.84, 0.64, 0.24, 1.0)))
	add_child(panel)

	var unl: = MetaProgressionService.get_unlocked_achievements()
	var total_st: = MetaProgressionService.get_total_stamp_count()
	var head_ico: = VisualAssets.make_icon("res://assets/ui/ui_achievements.png", 28.0)
	head_ico.position = Vector2(24, 15);panel.add_child(head_ico)
	_title_lbl = _lbl("成就与印章  %d/60 · %d/%d" % [total_st, unl.size(), AchievementCatalog.ACHIEVEMENTS.size()], Vector2(60, 14), Vector2(820, 32), 21, Color(1.0, 0.92, 0.36))
	panel.add_child(_title_lbl)

	var close_btn: = Button.new();close_btn.position = Vector2(900, 14);close_btn.size = Vector2(96, 34);close_btn.text = "ESC"
	close_btn.add_theme_font_size_override("font_size", 13);VisualAssets.apply_stone_button_style(close_btn)
	close_btn.pressed.connect(queue_free);panel.add_child(close_btn)

	var tabs: = HBoxContainer.new();tabs.position = Vector2(24, 58);tabs.size = Vector2(972, 36);tabs.add_theme_constant_override("separation", 12)
	panel.add_child(tabs)
	for tb in [["achievements", "成就 (%d/%d)" % [unl.size(), AchievementCatalog.ACHIEVEMENTS.size()]], ["stamps", "大脑便利贴 (%d/60)" % total_st], ["records", "每日与挑战战绩"]]:
		var tid: = str(tb[0])
		var b: = Button.new();b.custom_minimum_size = Vector2(220, 34);b.text = str(tb[1])
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect( func() -> void : _active_tab = tid;_render_tab())
		tabs.add_child(b);_tab_btns[tid] = b

	_body = Control.new();_body.position = Vector2(24, 102);_body.size = Vector2(972, 494)
	panel.add_child(_body)
	_render_tab()


func _render_tab() -> void :
	for k in _tab_btns:
		var b: = _tab_btns[k] as Button
		var active: = (str(k) == _active_tab)
		var sb: = VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.1, 0.98) if active else Color(0.14, 0.1, 0.06, 0.92), Color(1.0, 0.88, 0.28) if active else Color(0.54, 0.4, 0.2))
		sb.set_border_width_all(2 if active else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)

	for c in _body.get_children():
		c.queue_free()

	if _active_tab == "achievements":
		_render_achievements()
	elif _active_tab == "stamps":
		_render_stamps()
	else:
		_render_records()


func _render_achievements() -> void :
	var scr: = ScrollContainer.new();scr.set_anchors_preset(Control.PRESET_FULL_RECT);scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scr)
	var grid: = GridContainer.new();grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12);grid.add_theme_constant_override("v_separation", 10)
	scr.add_child(grid)

	var unl: = MetaProgressionService.get_unlocked_achievements()
	for a in AchievementCatalog.get_all():
		var ok: = str(a["id"]) in unl
		var card: = Panel.new();card.custom_minimum_size = Vector2(474, 78)
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(
			Color(0.18, 0.24, 0.13, 0.96) if ok else Color(0.12, 0.09, 0.06, 0.9), 
			Color(0.52, 0.94, 0.42) if ok else Color(0.42, 0.32, 0.2, 0.7)
		))
		var ico: = TextureRect.new();ico.position = Vector2(10, 13);ico.size = Vector2(52, 52)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = VisualAssets.get_texture(str(a["icon_path"]))
		if not ok: ico.modulate = Color(0.42, 0.42, 0.42, 0.65)
		card.add_child(ico)

		card.add_child(_lbl(str(a["name"]) + (" ✓" if ok else ""), Vector2(70, 6), Vector2(368, 24), 15, Color(1.0, 0.92, 0.38) if ok else Color(0.76, 0.72, 0.64)))
		if not ok:
			UiLockIconHelper.set_node_lock_icon(card, true, Vector2(444, 10), 18.0)
		card.add_child(_lbl(str(a["desc"]), Vector2(70, 30), Vector2(392, 20), 12, Color(0.92, 0.92, 0.84) if ok else Color(0.64, 0.6, 0.54)))
		card.add_child(_lbl("奖励：" + str(a["unlock_label"]), Vector2(70, 50), Vector2(392, 20), 12, Color(0.58, 0.98, 0.54) if ok else Color(0.72, 0.64, 0.48)))
		grid.add_child(card)


func _render_stamps() -> void :
	var grid: = GridContainer.new();grid.columns = 5;grid.position = Vector2(6, 12)
	grid.add_theme_constant_override("h_separation", 14);grid.add_theme_constant_override("v_separation", 14)
	_body.add_child(grid)
	for tr in BrainTraitCatalog.get_all_traits():
		var holder: = Control.new();holder.custom_minimum_size = Vector2(180, 184)
		StampNoteRenderer.build_note(holder, str(tr["id"]), Vector2(6, 10), Vector2(168, 162), true)
		grid.add_child(holder)

	var max_asc: = MetaProgressionService.get_unlocked_ascension()
	_body.add_child(_lbl("最高进阶 A%d/%d · 便利贴：%s" % [max_asc, AscensionConfig.MAX_ASCENSION, str(MetaProgressionService.get_note_frame_style().get("name", ""))], Vector2(0, 434), Vector2(972, 28), 14, Color(1.0, 0.88, 0.38), HORIZONTAL_ALIGNMENT_CENTER))


func _render_records() -> void :
	var left: = Panel.new();left.position = Vector2(0, 8);left.size = Vector2(474, 456)
	left.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.12, 0.09, 0.05, 0.92), Color(0.52, 0.38, 0.18)))
	_body.add_child(left)
	left.add_child(_lbl("每日挑战 · 通关 %d 次" % MetaProgressionService.get_daily_total_clears(), Vector2(14, 10), Vector2(446, 26), 16, Color(1.0, 0.9, 0.36)))
	var recs: = MetaProgressionService.get_recent_daily_records(8)
	if recs.is_empty():
		left.add_child(_lbl("暂无每日挑战游玩记录。", Vector2(14, 52), Vector2(446, 30), 13, Color(0.75, 0.72, 0.64)))
	else:
		for i in range(recs.size()):
			var r: = recs[i]
			var row_t: = "%s · %s · 最高%d层 · %d分" % [str(r["date"]), "通关" if bool(r.get("cleared", false)) else "未通关", int(r.get("best_floor", 0)), int(r.get("best_score", 0))]
			left.add_child(_lbl(row_t, Vector2(14, 48 + i * 44), Vector2(446, 34), 13, Color(0.62, 0.98, 0.56) if bool(r.get("cleared", false)) else Color(0.92, 0.88, 0.78)))

	var right: = Panel.new();right.position = Vector2(494, 8);right.size = Vector2(478, 456)
	right.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.12, 0.09, 0.05, 0.92), Color(0.52, 0.38, 0.18)))
	_body.add_child(right)
	right.add_child(_lbl("预设挑战种子通关记录", Vector2(14, 10), Vector2(450, 26), 16, Color(1.0, 0.9, 0.36)))
	var chs: = ChallengeCatalog.get_all_challenges()
	for i in range(chs.size()):
		var ch: = chs[i]
		var cid: = str(ch["id"])
		var unl: = MetaProgressionService.is_challenge_unlocked(cid)
		var clr: = MetaProgressionService.is_challenge_cleared(cid)
		var bf: = MetaProgressionService.get_challenge_best_floor(cid)
		if unl:
			var st: = "已通关" if clr else ("最佳第%d层" % bf if bf > 0 else "可挑战")
			right.add_child(_lbl("%s [%s] — %s" % [str(ch["name"]), str(ch["seed_text"]), st], Vector2(14, 52 + i * 68), Vector2(450, 24), 14, Color(0.6, 0.98, 0.54) if clr else Color(0.94, 0.9, 0.8)))
		else:
			right.add_child(_lbl("%s [%s]" % [str(ch["name"]), str(ch["seed_text"])], Vector2(14, 52 + i * 68), Vector2(424, 24), FontStyles.sz(14, 15, 18), Color(0.78, 0.74, 0.68)))
			var lic: = UiLockIconHelper.make_lock_icon(16.0)
			lic.position = Vector2(446, 56 + i * 68)
			right.add_child(lic)
		right.add_child(_lbl(str(ch["rules_tag"]), Vector2(14, 78 + i * 68), Vector2(450, 20), FontStyles.sz(12, 14, 16), FontStyles.INK_DARK_SECONDARY))


func _lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: = Label.new();l.text = txt;l.position = pos;l.size = sz
	l.horizontal_alignment = align;l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fsz);l.add_theme_color_override("font_color", col)
	return l
