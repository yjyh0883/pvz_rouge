extends CanvasLayer
class_name RunHistoryOverlay

## 对局记录全屏浮层（生涯总览、筛选搜索、左侧记录列表、右侧详情面板与种子复刻）

const MODE_TABS: Array = [["all", "全部"], ["main", "爬塔"], ["travel", "旅行"], ["challenge", "挑战"], [LegacyRunCompatService.LEGACY_MODE, "旧彩蛋"], ["izombie", "我是僵尸"]]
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
	var dim: ColorRect = ColorRect.new(); dim.name = "DimOverlay"; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.02, 0.80); add_child(dim)
	var panel: Panel = Panel.new(); panel.name = "RunHistoryPanel"
	panel.position = Vector2(56, 32); panel.size = Vector2(1168, 656)
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(panel)

	var head_ico: TextureRect = VisualAssets.make_icon("res://assets/ui/ui_log.png", 38.0 if mobile else 28.0)
	head_ico.position = Vector2(20, 10 if mobile else 14); panel.add_child(head_ico)
	var title: Label = _lbl("对局记录", 22, Pvz1UiStyle.GOLD_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.position = Vector2(66 if mobile else 56, 12); title.size = Vector2(360, 38 if mobile else 32); panel.add_child(title)

	_open_dir_btn = _top_btn(panel, "OpenDirButton", "日志目录", Vector2(860, 12), Vector2(112, 38))
	_open_dir_btn.visible = not PlatformProfile.is_mobile()
	_open_dir_btn.pressed.connect(func() -> void: RunTelemetryService.open_directory())
	_clear_btn = _top_btn(panel, "ClearAllButton", "清空记录", Vector2(968 if mobile else 982, 10 if mobile else 12), Vector2(130, 42) if mobile else Vector2(118, 38))
	_clear_btn.pressed.connect(_on_clear_all_pressed)
	var close_btn: Button = Pvz1UiStyle.make_close_button(panel, Vector2(1112.0, 10.0), queue_free, 42.0)
	close_btn.name = "CloseButton"

	_career_box = HBoxContainer.new(); _career_box.position = Vector2(20, 60); _career_box.size = Vector2(1128, 84 if mobile else 62)
	_career_box.add_theme_constant_override("separation", 10); panel.add_child(_career_box)

	var fbar: HBoxContainer = HBoxContainer.new(); fbar.position = Vector2(20, 152 if mobile else 130); fbar.size = Vector2(1128, 44 if mobile else 40)
	fbar.add_theme_constant_override("separation", 6); panel.add_child(fbar)
	for td: Array in MODE_TABS:
		var mid: String = str(td[0]); var mb: Button = Button.new()
		mb.name = "ModeFilter_" + mid; mb.text = str(td[1]); mb.custom_minimum_size = Vector2(92, 42) if mobile else Vector2(84, 40)
		mb.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
		mb.pressed.connect(func() -> void: _mode_filter = mid; _apply_filters())
		fbar.add_child(mb); _mode_btns[mid] = mb
	var sep: Control = Control.new(); sep.custom_minimum_size = Vector2(10, 1); fbar.add_child(sep)
	for od: Array in OUTCOME_TABS:
		var oid: String = str(od[0]); var ob: Button = Button.new()
		ob.name = "OutcomeFilter_" + oid; ob.text = str(od[1]); ob.custom_minimum_size = Vector2(84, 42) if mobile else Vector2(74, 40)
		ob.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
		ob.pressed.connect(func() -> void: _outcome_filter = oid; _apply_filters())
		fbar.add_child(ob); _outcome_btns[oid] = ob
	var flex: Control = Control.new(); flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fbar.add_child(flex)
	_search_input = LineEdit.new(); _search_input.name = "SearchInput"; _search_input.custom_minimum_size = Vector2(236, 42) if mobile else Vector2(260, 40)
	_search_input.placeholder_text = "搜索大脑/流派/种子..."; _search_input.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	_search_input.add_theme_color_override("font_color", Pvz1UiStyle.INK_DARK)
	_search_input.add_theme_color_override("font_placeholder_color", Pvz1UiStyle.INK_MUTED)
	_search_input.add_theme_stylebox_override("normal", Pvz1UiStyle.make_paper_card(Pvz1UiStyle.PAPER_RIM, 8, 4, Pvz1UiStyle.PAPER_BG))
	_search_input.text_changed.connect(func(t: String) -> void: _query = t; _apply_filters()); fbar.add_child(_search_input)

	_list_box = _make_scroll_pane(panel, Vector2(20, 204 if mobile else 178), Vector2(416, 432 if mobile else 458), 8, false)
	_detail_box = _make_scroll_pane(panel, Vector2(448, 204 if mobile else 178), Vector2(700, 432 if mobile else 458), 12, true)


func _top_btn(parent: Control, btn_name: String, txt: String, pos: Vector2, sz: Vector2) -> Button:
	var b: Button = Button.new(); b.name = btn_name; b.position = pos; b.size = sz; b.text = txt
	VisualAssets.apply_stone_button_style(b); b.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	parent.add_child(b); return b


func _make_scroll_pane(parent: Control, pos: Vector2, sz: Vector2, sep: int, is_paper: bool) -> VBoxContainer:
	var bg: Panel = Panel.new(); bg.position = pos; bg.size = sz
	bg.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel() if is_paper else Pvz1UiStyle.make_wood_well())
	parent.add_child(bg)
	var scr: ScrollContainer = ScrollContainer.new(); scr.position = Vector2(8, 8); scr.size = sz - Vector2(16, 16)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; bg.add_child(scr); TouchScrollGestureController.attach(scr)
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
		{"t": "总对局 / 胜负", "v": "%d (%d胜/%d负)" % [total, int(st["victories"]), int(st["defeats"])], "c": Color(0.54, 0.32, 0.04)},
		{"t": "胜率", "v": "%.0f%%" % (float(st["win_rate"]) * 100.0) if total > 0 else "—", "c": Pvz1UiStyle.INK_GREEN},
		{"t": "最高层 / 旅行轮", "v": "%d 层 / R%d" % [int(st["best_floor"]), int(st["best_travel_round"])], "c": Pvz1UiStyle.INK_BLUE},
		{"t": "累计击杀 / 总战时", "v": "%d · %s" % [int(st["total_kills"]), RunHistoryService.format_duration(float(st["total_duration_sec"]))], "c": Pvz1UiStyle.INK_RED},
		{"t": "最常用大脑", "v": ("%s (%d)" % [fav, int(st["favorite_brain_count"])]) if fav != "" else "—", "c": Color(0.46, 0.16, 0.48)},
	]
	for kd: Dictionary in kpis:
		var box: PanelContainer = RunHistoryDetailHelper.make_box(Pvz1UiStyle.PAPER_BG, Pvz1UiStyle.PAPER_RIM)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if PlatformProfile.is_mobile(): box.custom_minimum_size.x = 208
		var vb: VBoxContainer = VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 1)
		var k_title := _lbl(str(kd["t"]), 13, Pvz1UiStyle.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		var k_value := _lbl(str(kd["v"]), 15, kd["c"] as Color, HORIZONTAL_ALIGNMENT_CENTER)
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
		var sb: StyleBoxFlat = Pvz1UiStyle.make_wood_well(Color(0.48, 0.30, 0.12, 0.98) if active else Pvz1UiStyle.WELL_BG, Pvz1UiStyle.GOLD_TEXT if active else Pvz1UiStyle.WELL_RIM, 8)
		sb.set_border_width_all(2 if active else 1)
		for st_n: String in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st_n, sb)
		b.add_theme_color_override("font_color", Pvz1UiStyle.GOLD_TEXT if active else Pvz1UiStyle.WOOD_LIGHT_TEXT)


func _render_list() -> void:
	var mobile: bool = PlatformProfile.is_mobile()
	for c: Node in _list_box.get_children():
		_list_box.remove_child(c); c.queue_free()
	if _filtered.is_empty():
		var empty_l: Label = _lbl("暂无符合条件的对局记录" if not _records.is_empty() else "还没有对局记录\n完成一局后将自动保存战报", 14, Pvz1UiStyle.WOOD_LIGHT_TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
		empty_l.custom_minimum_size = Vector2(380, 140); empty_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list_box.add_child(empty_l); return
	for rec: Dictionary in _filtered:
		var rid: String = str(rec.get("id", "")); var selected: bool = (rid == _selected_id)
		var won: bool = bool(rec.get("victory", false)); var mode: String = str(rec.get("mode", "main"))
		var accent: Color = Pvz1UiStyle.INK_GREEN if won else (Color(0.46, 0.16, 0.48) if mode == LegacyRunCompatService.LEGACY_MODE else (Pvz1UiStyle.INK_BLUE if mode == "travel" else Pvz1UiStyle.INK_RED))
		var btn: Button = Button.new(); btn.name = "RecordCard_" + rid; btn.custom_minimum_size = Vector2(388, 106 if mobile else 82)
		var sb: StyleBoxFlat = Pvz1UiStyle.make_paper_card(Color(0.95, 0.72, 0.14) if selected else accent.darkened(0.08), 4, 4, Pvz1UiStyle.PAPER_BG if selected else Pvz1UiStyle.CARD_BG)
		sb.set_border_width_all(3 if selected else 2)
		for st_n: String in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(st_n, sb)
		btn.pressed.connect(func() -> void: select_record_by_id(rid))
		var ico: TextureRect = TextureRect.new(); ico.position = Vector2(10, 24 if mobile else 18); ico.size = Vector2(56, 56) if mobile else Vector2(44, 44)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = RunHistoryDetailHelper.get_brain_icon(str(rec.get("brain_id", "")), mode); btn.add_child(ico)
		var l1: Label = _lbl("%s  ·  %s" % [str(rec.get("brain_name", "")), str(rec.get("grade", ""))], 14, Pvz1UiStyle.INK_DARK)
		l1.position = Vector2(74 if mobile else 62, 6); l1.size = Vector2(250, 26) if mobile else Vector2(266, 22); l1.clip_text = true; l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; btn.add_child(l1)
		var tag: Label = _lbl("胜" if won else ("终" if mode == "travel" else "败"), 13, accent, HORIZONTAL_ALIGNMENT_RIGHT)
		tag.position = Vector2(332, 6); tag.size = Vector2(44, 26 if mobile else 22); btn.add_child(tag)
		var prog: String = ("R%d" % int(rec.get("travel_round", 1))) if mode == "travel" else (("第%d关" % int(rec.get("izombie_stage", 1))) if mode == "izombie" else ("%d/%d层" % [int(rec.get("global_floor", 1)), int(rec.get("total_floors", 36))]))
		var l2: Label = _lbl("%s · %s · %s" % [LegacyRunCompatService.history_label(rec), str(rec.get("difficulty_name", "")), prog], 13, Pvz1UiStyle.INK_MUTED)
		l2.position = Vector2(74, 36) if mobile else Vector2(62, 30); l2.size = Vector2(302, 26) if mobile else Vector2(314, 22); btn.add_child(l2)
		var arch_s: String = str(rec.get("archetype_short", ""))
		var l3: Label = _lbl("%s%s" % [str(rec.get("date_str", "")), (" · " + arch_s) if arch_s != "" else ""], 13, Pvz1UiStyle.INK_MUTED)
		l3.position = Vector2(74, 66) if mobile else Vector2(62, 54); l3.size = Vector2(302, 26) if mobile else Vector2(314, 22); btn.add_child(l3)
		for info_lbl: Label in [l2, l3]:
			info_lbl.clip_text = true; info_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_list_box.add_child(btn)


func _render_selected_detail() -> void:
	var found: Dictionary = {}
	for rec: Dictionary in _filtered:
		if str(rec.get("id", "")) == _selected_id: found = rec; break
	RunHistoryDetailHelper.render_detail(_detail_box, found, {"on_replay_seed": _on_replay_seed, "on_delete": _on_delete_record})


func _on_replay_seed(rec: Dictionary) -> void:
	if LegacyRunCompatService.is_legacy_record(rec): return
	if LegacyRunNotice.show_if_legacy(self, _on_replay_seed.bind(rec)): return
	Sfx.play("ui_click", 0.04)
	RunHistoryService.queue_replay(str(rec.get("seed_str", "")), str(rec.get("brain_id", "")), str(rec.get("difficulty_id", "normal")))
	RunData.reset_run(); get_tree().change_scene_to_file("res://scenes/hero_select.tscn"); queue_free()


func _on_delete_record(rec_id: String) -> void:
	RunHistoryService.delete_record(rec_id); refresh()


func _on_clear_all_pressed() -> void:
	if not _clear_armed:
		_clear_armed = true; _clear_btn.text = "确认清空?"; _clear_btn.add_theme_color_override("font_color", Color(1.0, 0.56, 0.44)); return
	RunHistoryService.clear_records(); refresh()


func _lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, on_wood: bool = false) -> Label:
	var l: Label = Label.new(); l.text = txt; l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(l)
	if PlatformProfile.is_mobile():
		sz = FontStyles.sz(sz, 26 if sz >= 20 else (21 if sz >= 14 else 18), 28 if sz >= 20 else 22)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if on_wood:
		l.add_theme_color_override("font_outline_color", Pvz1UiStyle.WOOD_OUTLINE)
		l.add_theme_constant_override("outline_size", 2)
	else:
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 0)
	return l
