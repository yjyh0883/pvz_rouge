extends CanvasLayer
class_name ChallengeHubOverlay



var _active_tab: String = "daily"
var _tab_btns: Dictionary = {}
var _body: Control


static func open(parent: Node) -> ChallengeHubOverlay:
	var ov: = ChallengeHubOverlay.new()
	parent.add_child(ov)
	return ov


func _ready() -> void :
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "ChallengeHubOverlay"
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
	dim.color = Color(0.02, 0.03, 0.02, 0.82);add_child(dim)

	var panel: = Panel.new()
	panel.position = Vector2(150, 62);panel.size = Vector2(980, 596)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.98), Color(0.86, 0.66, 0.24, 1.0)))
	add_child(panel)

	var head_ico: = VisualAssets.make_icon("res://assets/ui/ui_challenge.png", 30.0)
	head_ico.position = Vector2(22, 16);panel.add_child(head_ico)
	panel.add_child(_lbl("每日挑战", Vector2(60, 14), Vector2(560, 34), 22, Color(1.0, 0.92, 0.36)))
	var close_btn: = Button.new();close_btn.position = Vector2(860, 14);close_btn.size = Vector2(96, 34);close_btn.text = "ESC"
	close_btn.add_theme_font_size_override("font_size", 13);VisualAssets.apply_stone_button_style(close_btn)
	close_btn.pressed.connect(queue_free);panel.add_child(close_btn)

	var tabs: = HBoxContainer.new();tabs.position = Vector2(24, 58);tabs.size = Vector2(932, 36);tabs.add_theme_constant_override("separation", 12)
	panel.add_child(tabs)
	for tb in [["daily", "每日挑战"], ["challenges", "预设挑战 (5)"]]:
		var tid: = str(tb[0])
		var b: = Button.new();b.custom_minimum_size = Vector2(240, 34);b.text = str(tb[1])
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect( func() -> void : _active_tab = tid;_render_tab())
		tabs.add_child(b);_tab_btns[tid] = b

	_body = Control.new();_body.position = Vector2(24, 106);_body.size = Vector2(932, 470)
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
	if _active_tab == "daily":
		_render_daily()
	else:
		_render_challenges()


func _render_daily() -> void :
	var spec: = ChallengeCatalog.get_daily_spec({}, DataRegistry)
	var date_str: = str(spec["date"])
	var d_mod: = spec["modifier"] as Dictionary
	var rec: = MetaProgressionService.get_daily_record(date_str)
	var tr: = BrainTraitCatalog.get_trait(str(spec["brain_id"]))

	var card: = Panel.new();card.position = Vector2(0, 8);card.size = Vector2(932, 376)
	card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.13, 0.1, 0.06, 0.95), Color(0.92, 0.72, 0.26)))
	_body.add_child(card)

	card.add_child(_lbl("今日日程：%s ｜ 共享种子：%s" % [date_str, str(spec["seed_str"])], Vector2(24, 18), Vector2(884, 30), 19, Color(1.0, 0.92, 0.36)))
	card.add_child(_lbl("指定大脑：%s ｜ 难度：%s" % [str(spec["brain_name"]), DifficultyConfig.get_tier_name(str(spec["difficulty_id"]))], Vector2(24, 56), Vector2(884, 26), 16, tr.get("accent", Color(0.84, 0.96, 0.76)) as Color))
	card.add_child(_lbl("今日规则词条【%s】：%s" % [str(d_mod.get("name", "")), str(d_mod.get("desc", ""))], Vector2(24, 92), Vector2(884, 36), 15, Color(0.68, 0.98, 0.72), true))

	card.add_child(_lbl("开局初始植物阵容：", Vector2(24, 138), Vector2(300, 24), 14, Color(0.95, 0.88, 0.62)))
	var p_row: = HBoxContainer.new();p_row.position = Vector2(24, 170);p_row.size = Vector2(884, 78);p_row.add_theme_constant_override("separation", 12)
	card.add_child(p_row)
	for pid_v in (spec["starters"] as Array):
		var pid: = str(pid_v)
		var pd: = DataRegistry.get_plant(pid)
		var box: = Panel.new();box.custom_minimum_size = Vector2(160, 74)
		box.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.18, 0.14, 0.08, 0.96), Color(0.56, 0.42, 0.2)))
		var ico: = TextureRect.new();ico.position = Vector2(10, 13);ico.size = Vector2(48, 48)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = VisualAssets.get_plant_portrait(pid);box.add_child(ico)
		box.add_child(_lbl(pd.plant_name if pd else pid, Vector2(64, 22), Vector2(90, 28), 14, Color(0.96, 0.95, 0.88)))
		p_row.add_child(box)

	var rec_txt: = "今日战绩：%s · 最高第%d层 · %d分" % ["已通关" if bool(rec.get("cleared", false)) else "未通关", int(rec.get("best_floor", 0)), int(rec.get("best_score", 0))] if not rec.is_empty() else "今日未出战"
	card.add_child(_lbl(rec_txt, Vector2(24, 300), Vector2(884, 28), 15, Color(0.6, 0.98, 0.56) if bool(rec.get("cleared", false)) else Color(1.0, 0.86, 0.42)))

	var go_btn: = Button.new();go_btn.position = Vector2(316, 400);go_btn.size = Vector2(300, 56);go_btn.text = "出战今日挑战"
	go_btn.add_theme_font_size_override("font_size", 19);VisualAssets.apply_cta_button_style(go_btn);VisualAssets.add_hover_pop(go_btn, 1.04)
	go_btn.pressed.connect(_launch_daily)
	_body.add_child(go_btn)


func _render_challenges() -> void :
	var scr: = ScrollContainer.new();scr.set_anchors_preset(Control.PRESET_FULL_RECT);scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scr)
	var list: = VBoxContainer.new();list.add_theme_constant_override("separation", 10);scr.add_child(list)

	for ch in ChallengeCatalog.get_all_challenges():
		var cid: = str(ch["id"])
		var unl: = MetaProgressionService.is_challenge_unlocked(cid)
		var clr: = MetaProgressionService.is_challenge_cleared(cid)
		var req_id: = AchievementCatalog.get_required_achievement_for_challenge(cid)
		var req_name: = str(AchievementCatalog.get_by_id(req_id).get("name", req_id)) if req_id != "" else ""

		var row: = Panel.new();row.custom_minimum_size = Vector2(912, 86)
		row.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(
			Color(0.18, 0.22, 0.12, 0.96) if clr else Color(0.13, 0.1, 0.06, 0.94), 
			Color(0.56, 0.96, 0.44) if clr else (Color(0.74, 0.56, 0.22) if unl else Color(0.42, 0.34, 0.24, 0.7))
		))
		var badge: = " · 已通关" if clr else (" · 需成就「%s」" % req_name if not unl else "")
		row.add_child(_lbl("%s [种子:%s]%s" % [str(ch["name"]), str(ch["seed_text"]), badge], Vector2(16, 6), Vector2(680, 26), 16, Color(1.0, 0.92, 0.36) if unl else Color(0.72, 0.66, 0.58)))
		row.add_child(_lbl("规则：%s" % str(ch["rules_tag"]), Vector2(16, 33), Vector2(680, 20), 13, Color(0.66, 0.96, 0.72) if unl else Color(0.6, 0.56, 0.5)))
		row.add_child(_lbl(str(ch["desc"]), Vector2(16, 55), Vector2(680, 24), 12, Color(0.9, 0.9, 0.82)))

		var btn: = Button.new();btn.position = Vector2(730, 19);btn.size = Vector2(164, 48)
		btn.text = "再次挑战" if clr else ("开始挑战" if unl else "")
		btn.disabled = not unl
		btn.add_theme_font_size_override("font_size", 15)
		VisualAssets.apply_cta_button_style(btn) if unl else VisualAssets.apply_stone_button_style(btn)
		if not unl:
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			VisualAssets.apply_button_icon(btn, "res://assets/ui/store/lock.png", 26)
			btn.tooltip_text = "需成就「%s」" % req_name if req_name != "" else ""
		btn.pressed.connect(_launch_challenge.bind(cid))
		row.add_child(btn)
		list.add_child(row)


func _launch_daily() -> void :
	Sfx.play("ui_click", 0.04)
	ChallengeCatalog.start_daily_run(RunData, {}, DataRegistry)
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")


func _launch_challenge(cid: String) -> void :
	if not MetaProgressionService.is_challenge_unlocked(cid):
		Sfx.play("ui_error", 0.04);return
	Sfx.play("ui_click", 0.04)
	ChallengeCatalog.start_challenge_run(RunData, cid, DataRegistry)
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")


func _lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, wrap: bool = false) -> Label:
	var l: = Label.new();l.text = txt;l.position = pos;l.size = sz
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", fsz);l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
