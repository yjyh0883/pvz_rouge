extends CanvasLayer
class_name RunHistoryOverlay

## 对局记录全屏浮层（生涯总览、筛选搜索、左侧记录列表、右侧详情面板与种子复刻）

const MODE_TABS: Array = [["all", "全部"], ["main", "爬塔"], ["travel", "旅行"], ["challenge", "挑战"], ["secret_seed", "彩蛋"], ["izombie", "我是僵尸"]]
const OUTCOME_TABS: Array = [["all", "全结果"], ["victory", "仅胜"], ["defeat", "仅负"]]

var _mode_filter: String = "all"; var _outcome_filter: String = "all"; var _query: String = ""; var _selected_id: String = ""
var _records: Array[Dictionary] = []; var _filtered: Array[Dictionary] = []
var _career_box: HBoxContainer = null; var _mode_btns: Dictionary = {}; var _outcome_btns: Dictionary = {}
var _search_input: LineEdit = null; var _list_box: VBoxContainer = null; var _detail_box: VBoxContainer = null
var _open_dir_btn: Button = null; var _clear_btn: Button = null; var _clear_armed: bool = false


static func open(parent: Node) -> RunHistoryOverlay:
	var ov: RunHistoryOverlay = RunHistoryOverlay.new()
	parent.add_child(ov); return ov


func _ready() -> void:
	layer = 100; process_mode = Node.PROCESS_MODE_ALWAYS; name = "RunHistoryOverlay"
	_build_ui(); refresh(); MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled(); queue_free()


func _build_ui() -> void:
	var mobile: bool = PlatformProfile.is_mobile()
	var dim: ColorRect = ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.02, 0.82); add_child(dim)
	var panel: Panel = Panel.new(); panel.name = "RunHistoryPanel"
	panel.position = Vector2(56, 32); panel.size = Vector2(1168, 656)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.98), Color(0.86, 0.66, 0.24, 1.0)))
	add_child(panel)

	var head_ico: TextureRect = VisualAssets.make_icon("res://assets/ui/ui_log.png", 38.0 if mobile else 28.0)
	head_ico.position = Vector2(20, 10 if mobile else 14); panel.add_child(head_ico)
	var title: Label = _lbl("对局记录", 22, Color(1.0, 0.92, 0.36))
	title.position = Vector2(66 if mobile else 56, 12); title.size = Vector2(360, 38 if mobile else 32); panel.add_child(title)

	_open_dir_btn = _top_btn(panel, "OpenDirButton", "日志目录", Vector2(822, 12), Vector2(106, 32))
	_open_dir_btn.visible = not PlatformProfile.is_mobile()
	_open_dir_btn.pressed.connect(func() -> void: RunTelemetryService.open_directory())
	_clear_btn = _top_btn(panel, "ClearAllButton", "清空记录", Vector2(896 if mobile else 938, 10 if mobile else 12), Vector2(130, 42) if mobile else Vector2(106, 32))
	_clear_btn.pressed.connect(_on_clear_all_pressed)
	var close_btn: Button = _top_btn(panel, "CloseButton", "关闭" if mobile else "ESC", Vector2(1038 if mobile else 1054, 10 if mobile else 12), Vector2(110, 42) if mobile else Vector2(94, 32))
	close_btn.pressed.connect(queue_free)

	_career_box = HBoxContainer.new(); _career_box.position = Vector2(20, 58 if mobile else 52); _career_box.size = Vector2(1128, 84 if mobile else 56)
	_career_box.add_theme_constant_override("separation", 10); panel.add_child(_career_box)

	var fbar: HBoxContainer = HBoxContainer.new(); fbar.position = Vector2(20, 150 if mobile else 118); fbar.size = Vector2(1128, 44 if mobile else 34)
	fbar.add_theme_constant_override("separation", 6); panel.add_child(fbar)
	for td: Array in MODE_TABS:
		var mid: String = str(td[0]); var mb: Button = Button.new()
		mb.name = "ModeFilter_" + mid; mb.text = str(td[1]); mb.custom_minimum_size = Vector2(92, 42) if mobile else Vector2(82, 32)
		mb.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20) if mobile else 13)
		mb.pressed.connect(func() -> void: _mode_filter = mid; _apply_filters())
		fbar.add_child(mb); _mode_btns[mid] = mb
	var sep: Control = Control.new(); sep.custom_minimum_size = Vector2(10, 1); fbar.add_child(sep)
	for od: Array in OUTCOME_TABS:
		var oid: String = str(od[0]); var ob: Button = Button.new()
		ob.name = "OutcomeFilter_" + oid; ob.text = str(od[1]); ob.custom_minimum_size = Vector2(84, 42) if mobile else Vector2(72, 32)
		ob.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20) if mobile else 13)
		ob.pressed.connect(func() -> void: _outcome_filter = oid; _apply_filters())
		fbar.add_child(ob); _outcome_btns[oid] = ob
	var flex: Control = Control.new(); flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fbar.add_child(flex)
	_search_input = LineEdit.new(); _search_input.name = "SearchInput"; _search_input.custom_minimum_size = Vector2(236, 42) if mobile else Vector2(280, 32)
	_search_input.placeholder_text = "搜索大脑/流派/种子..."; _search_input.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20) if mobile else 13)
	_search_input.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86))
	_search_input.add_theme_color_override("font_placeholder_color", Color(0.68, 0.64, 0.56))
	_search_input.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.09, 0.07, 0.04, 0.95), Color(0.56, 0.42, 0.22)))
	_search_input.text_changed.connect(func(t: String) -> void: _query = t; _apply_filters()); fbar.add_child(_search_input)

	_list_box = _make_scroll_pane(panel, Vector2(20, 204 if mobile else 162), Vector2(416, 432 if mobile else 474), 8)
	_detail_box = _make_scroll_pane(panel, Vector2(448, 204 if mobile else 162), Vector2(700, 432 if mobile else 474), 12)


func _top_btn(parent: Control, btn_name: String, txt: String, pos: Vector2, sz: Vector2) -> Button:
	var b: Button = Button.new(); b.name = btn_name; b.position = pos; b.size = sz; b.text = txt
	VisualAssets.apply_stone_button_style(b); b.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20) if PlatformProfile.is_mobile() else 13)
	parent.add_child(b); return b


func _make_scroll_pane(parent: Control, pos: Vector2, sz: Vector2, sep: int) -> VBoxContainer:
	var bg: Panel = Panel.new(); bg.position = pos; bg.size = sz
	bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.08, 0.05, 0.94), Color(0.54, 0.40, 0.20)))
	parent.add_child(bg)
	var scr: ScrollContainer = ScrollContainer.new(); scr.position = Vector2(8, 8); scr.size = sz - Vector2(16, 16)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; bg.add_child(scr)
	var vb: VBoxContainer = VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", sep); scr.add_child(vb); return vb


func refresh() -> void:
	_clear_armed = false
	if _clear_btn != null: _clear_btn.text = "清空记录"; _clear_btn.remove_theme_color_override("font_color")
	if _open_dir_btn != null: _open_dir_btn.visible = not PlatformProfile.is_mobile()
	_records = RunHistoryService.load_records()
	_render_career_bar(); _apply_filters()


func set_filters(mode_f: String, outcome_f: String = "all", query: String = "") -> void:
	_mode_filter = mode_f; _outcome_filter = outcome_f; _query = query
	if _search_input != null: _search_input.text = query
	_apply_filters()


func select_record_by_id(rec_id: String) -> void:
	_selected_id = rec_id; _render_list(); _render_selected_detail()


func _render_career_bar() -> void:
	for c: Node in _career_box.get_children():
		_career_box.remove_child(c); c.queue_free()
	var st: Dictionary = RunHistoryService.compute_career_stats(_records)
	var total: int = int(st["total"]); var fav: String = str(st["favorite_brain_name"])
	var kpis: Array[Dictionary] = [
		{"t": "总对局 / 胜负", "v": "%d (%d胜/%d负)" % [total, int(st["victories"]), int(st["defeats"])], "c": Color(1.0, 0.90, 0.38)},
		{"t": "胜率", "v": "%.0f%%" % (float(st["win_rate"]) * 100.0) if total > 0 else "—", "c": Color(0.58, 0.96, 0.62)},
		{"t": "最高层 / 旅行轮", "v": "%d 层 / R%d" % [int(st["best_floor"]), int(st["best_travel_round"])], "c": Color(0.48, 0.88, 1.0)},
		{"t": "累计击杀 / 总战时", "v": "%d · %s" % [int(st["total_kills"]), RunHistoryService.format_duration(float(st["total_duration_sec"]))], "c": Color(1.0, 0.60, 0.46)},
		{"t": "最常用大脑", "v": ("%s (%d)" % [fav, int(st["favorite_brain_count"])]) if fav != "" else "—", "c": Color(0.96, 0.68, 0.90)},
	]
	for kd: Dictionary in kpis:
		var box: PanelContainer = RunHistoryDetailHelper.make_box(Color(0.10, 0.08, 0.05, 0.94), Color(0.48, 0.36, 0.18))
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if PlatformProfile.is_mobile(): box.custom_minimum_size.x = 208
		var vb: VBoxContainer = VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 1)
		var k_title := _lbl(str(kd["t"]), 10, Color(0.88, 0.83, 0.73) if PlatformProfile.is_mobile() else Color(0.76, 0.72, 0.64), HORIZONTAL_ALIGNMENT_CENTER)
		var k_value := _lbl(str(kd["v"]), 14, kd["c"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
		if PlatformProfile.is_mobile():
			k_title.custom_minimum_size.y = 24.0
			k_value.custom_minimum_size.y = 40.0
			k_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			k_value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			k_value.max_lines_visible = 2; k_value.clip_text = true; k_value.tooltip_text = k_value.text
		vb.add_child(k_title); vb.add_child(k_value)
		box.add_child(vb); _career_box.add_child(box)


func _apply_filters() -> void:
	_style_tab_group(_mode_btns, _mode_filter); _style_tab_group(_outcome_btns, _outcome_filter)
	_filtered = RunHistoryService.filter_records(_records, _mode_filter, _outcome_filter, _query)
	var still_exists: bool = false
	for r: Dictionary in _filtered:
		if str(r.get("id", "")) == _selected_id: still_exists = true; break
	if not still_exists: _selected_id = str(_filtered[0].get("id", "")) if not _filtered.is_empty() else ""
	_render_list(); _render_selected_detail()


func _style_tab_group(btns: Dictionary, active_key: String) -> void:
	for k_v: Variant in btns:
		var k: String = str(k_v); var b: Button = btns[k] as Button; var active: bool = (k == active_key)
		var sb: StyleBoxFlat = VisualAssets.make_wood_panel_style(Color(0.30, 0.22, 0.09, 0.98) if active else Color(0.13, 0.09, 0.05, 0.92), Color(1.0, 0.88, 0.28) if active else Color(0.48, 0.36, 0.18))
		sb.set_border_width_all(2 if active else 1)
		for st_n: String in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st_n, sb)
		b.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56) if active else Color(0.86, 0.82, 0.72))


func _render_list() -> void:
	var mobile: bool = PlatformProfile.is_mobile()
	for c: Node in _list_box.get_children():
		_list_box.remove_child(c); c.queue_free()
	if _filtered.is_empty():
		var empty_l: Label = _lbl("暂无符合条件的对局记录" if not _records.is_empty() else "还没有对局记录\n完成一局后将自动保存战报", 13, Color(0.76, 0.72, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
		empty_l.custom_minimum_size = Vector2(380, 140); empty_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list_box.add_child(empty_l); return
	for rec: Dictionary in _filtered:
		var rid: String = str(rec.get("id", "")); var selected: bool = (rid == _selected_id)
		var won: bool = bool(rec.get("victory", false)); var mode: String = str(rec.get("mode", "main"))
		var accent: Color = Color(0.56, 0.96, 0.48) if won else (Color(0.86, 0.48, 1.0) if mode == "secret_seed" else (Color(0.46, 0.84, 1.0) if mode == "travel" else Color(0.92, 0.46, 0.36)))
		var btn: Button = Button.new(); btn.name = "RecordCard_" + rid; btn.custom_minimum_size = Vector2(388, 104 if mobile else 72)
		var sb: StyleBoxFlat = VisualAssets.make_wood_panel_style(Color(0.24, 0.18, 0.09, 0.98) if selected else Color(0.14, 0.11, 0.07, 0.94), Color(1.0, 0.86, 0.28) if selected else accent.darkened(0.28))
		sb.set_border_width_all(2 if selected else 1)
		for st_n: String in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(st_n, sb)
		btn.pressed.connect(func() -> void: select_record_by_id(rid))
		var ico: TextureRect = TextureRect.new(); ico.position = Vector2(10, 24 if mobile else 14); ico.size = Vector2(56, 56) if mobile else Vector2(44, 44)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = RunHistoryDetailHelper.get_brain_icon(str(rec.get("brain_id", "")), mode); btn.add_child(ico)
		var l1: Label = _lbl("%s  ·  %s" % [str(rec.get("brain_name", "")), str(rec.get("grade", ""))], 14, Color(1.0, 0.92, 0.42) if won else Color(0.96, 0.92, 0.84))
		l1.position = Vector2(74 if mobile else 62, 8); l1.size = Vector2(250, 26) if mobile else Vector2(266, 20); l1.clip_text = true; l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; btn.add_child(l1)
		var tag: Label = _lbl("胜" if won else ("终" if mode == "travel" else "败"), 12, accent, HORIZONTAL_ALIGNMENT_RIGHT)
		tag.position = Vector2(332, 8); tag.size = Vector2(44, 26 if mobile else 20); btn.add_child(tag)
		var prog: String = ("R%d" % int(rec.get("travel_round", 1))) if mode == "travel" else (("第%d关" % int(rec.get("izombie_stage", 1))) if mode == "izombie" else ("%d/%d层" % [int(rec.get("global_floor", 1)), int(rec.get("total_floors", 36))]))
		var l2: Label = _lbl("%s · %s · %s" % [str(rec.get("mode_label", "")), str(rec.get("difficulty_name", "")), prog], 12, Color(0.84, 0.88, 0.78))
		l2.position = Vector2(74, 36) if mobile else Vector2(62, 30); l2.size = Vector2(302, 26) if mobile else Vector2(314, 18); btn.add_child(l2)
		var arch_s: String = str(rec.get("archetype_short", ""))
		var l3: Label = _lbl("%s%s" % [str(rec.get("date_str", "")), (" · " + arch_s) if arch_s != "" else ""], 11, Color(0.70, 0.66, 0.58))
		l3.position = Vector2(74, 66) if mobile else Vector2(62, 49); l3.size = Vector2(302, 26) if mobile else Vector2(314, 16); btn.add_child(l3)
		if mobile:
			for info_lbl: Label in [l2, l3]:
				info_lbl.clip_text = true; info_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_list_box.add_child(btn)


func _render_selected_detail() -> void:
	var found: Dictionary = {}
	for rec: Dictionary in _filtered:
		if str(rec.get("id", "")) == _selected_id: found = rec; break
	RunHistoryDetailHelper.render_detail(_detail_box, found, {"on_replay_seed": _on_replay_seed, "on_delete": _on_delete_record})


func _on_replay_seed(rec: Dictionary) -> void:
	Sfx.play("ui_click", 0.04)
	RunHistoryService.queue_replay(str(rec.get("seed_str", "")), str(rec.get("brain_id", "")), str(rec.get("difficulty_id", "normal")))
	RunData.reset_run(); get_tree().change_scene_to_file("res://scenes/hero_select.tscn"); queue_free()


func _on_delete_record(rec_id: String) -> void:
	RunHistoryService.delete_record(rec_id); refresh()


func _on_clear_all_pressed() -> void:
	if not _clear_armed:
		_clear_armed = true; _clear_btn.text = "确认清空?"; _clear_btn.add_theme_color_override("font_color", Color(1.0, 0.56, 0.44)); return
	RunHistoryService.clear_records(); refresh()


func _lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = Label.new(); l.text = txt; l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if PlatformProfile.is_mobile():
		sz = FontStyles.sz(sz, 26 if sz >= 20 else (21 if sz >= 14 else 18), 28 if sz >= 20 else 22)
		var bf := FontStyles.get_body_font()
		if bf != null: l.add_theme_font_override("font", bf)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col); return l
