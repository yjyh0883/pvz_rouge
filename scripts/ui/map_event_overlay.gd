extends Control
class_name MapEventOverlay

## 奇遇与休整营地交互弹窗（支持多选一策略抉择及就地触发大脑进化升级 4 选 1）

signal event_resolved()

var _current_event: Dictionary = {}
var _panel: Panel
var _title_lbl: Label
var _icon_rect: TextureRect
var _gold_lbl: Label
var _desc_lbl: Label
var _choices_box: VBoxContainer
var _result_lbl: Label
var _lv_title: Label
var _lv_grid: HBoxContainer
var _done_btn: Button
var _custom_host: Control
var active_interactive_view: Control = null
var _ui_built: bool = false


func _ready() -> void:
	visible = false
	_ensure_ui()


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.03, 0.78)
	add_child(dim)

	_panel = Panel.new()
	_panel.position = Vector2(240, 84); _panel.size = Vector2(800, 552)
	_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.18, 0.12, 0.07, 0.98), Color(0.84, 0.64, 0.24, 1.0)))
	add_child(_panel)

	_icon_rect = TextureRect.new()
	_icon_rect.position = Vector2(28, 22); _icon_rect.size = Vector2(68, 68)
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_panel.add_child(_icon_rect)

	_title_lbl = _make_lbl("", 26, Color(1.0, 0.92, 0.36))
	_title_lbl.position = Vector2(110, 20); _title_lbl.size = Vector2(490, 36)
	_title_lbl.add_theme_constant_override("outline_size", 4)
	_panel.add_child(_title_lbl)

	_gold_lbl = _make_lbl("💰 0G", 18, Color(1.0, 0.90, 0.32))
	_gold_lbl.position = Vector2(610, 22); _gold_lbl.size = Vector2(160, 32)
	_gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_panel.add_child(_gold_lbl)

	_desc_lbl = _make_lbl("", 15, Color(0.94, 0.93, 0.85), true)
	_desc_lbl.position = Vector2(110, 58); _desc_lbl.size = Vector2(660, 68)
	_panel.add_child(_desc_lbl)

	_choices_box = VBoxContainer.new()
	_choices_box.position = Vector2(30, 140); _choices_box.size = Vector2(740, 370)
	_choices_box.add_theme_constant_override("separation", 14)
	_panel.add_child(_choices_box)

	_custom_host = Control.new()
	_custom_host.position = Vector2(30, 126); _custom_host.size = Vector2(740, 404)
	_custom_host.visible = false
	_panel.add_child(_custom_host)

	_result_lbl = _make_lbl("", 18, Color(0.75, 1.0, 0.68), true)
	_result_lbl.position = Vector2(36, 148); _result_lbl.size = Vector2(728, 92)
	_result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_result_lbl)

	_lv_title = _make_lbl("", 18, Color(1.0, 0.88, 0.30))
	_lv_title.position = Vector2(36, 240); _lv_title.size = Vector2(728, 30)
	_lv_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_lv_title)

	_lv_grid = HBoxContainer.new()
	_lv_grid.position = Vector2(30, 276); _lv_grid.size = Vector2(740, 194)
	_lv_grid.alignment = BoxContainer.ALIGNMENT_CENTER
	_lv_grid.add_theme_constant_override("separation", 12)
	_panel.add_child(_lv_grid)

	_done_btn = Button.new()
	_done_btn.position = Vector2(270, 482); _done_btn.size = Vector2(260, 48)
	_done_btn.text = "继续规划路线"
	_done_btn.add_theme_font_size_override("font_size", 20)
	VisualAssets.apply_cta_button_style(_done_btn)
	VisualAssets.add_hover_pop(_done_btn, 1.04)
	_done_btn.pressed.connect(func() -> void:
		visible = false
		event_resolved.emit()
	)
	_panel.add_child(_done_btn)


func open_event(event_data: Dictionary) -> void:
	_ensure_ui()
	_current_event = event_data
	visible = true
	_title_lbl.text = str(event_data.get("title", "神秘奇遇"))
	_desc_lbl.text = str(event_data.get("desc", ""))
	if _gold_lbl: _gold_lbl.text = "💰 %d 金币" % RunData.gold
	_icon_rect.texture = VisualAssets.get_texture(str(event_data.get("icon_path", "res://assets/ui/icon_gift.png")))

	_choices_box.visible = false
	_custom_host.visible = false
	active_interactive_view = null
	for cc in _custom_host.get_children():
		cc.queue_free()
	_result_lbl.visible = false
	_lv_title.visible = false
	_lv_grid.visible = false
	_done_btn.visible = false
	for c in _choices_box.get_children():
		c.queue_free()

	var ikind := str(event_data.get("interactive_kind", ""))
	if ikind in ["slot_machine", "vase_breaker"]:
		_custom_host.visible = true
		var view: Control = SlotMachineEventView.new() if ikind == "slot_machine" else VaseBreakerEventView.new()
		view.size = _custom_host.size
		_custom_host.add_child(view)
		active_interactive_view = view
		view.connect("gold_updated", func() -> void:
			if _gold_lbl: _gold_lbl.text = "💰 %d 金币" % RunData.gold
		)
		view.connect("finished", _on_interactive_finished)
		return
	_choices_box.visible = true

	var choices: Array = event_data.get("choices", [])
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var g_cost := int(ch.get("gold_cost", 0))
		var can_pay := g_cost <= 0 or RunData.can_afford_gold(g_cost)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(740, 96)
		btn.flat = false
		btn.disabled = not can_pay
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.22, 0.16, 0.08, 0.96), Color(0.68, 0.50, 0.22, 0.95)))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.30, 0.22, 0.10, 0.98), Color(1.0, 0.88, 0.28, 1.0)))
		VisualAssets.add_hover_pop(btn, 1.02)

		var tag_t := "【%s】%s%s" % [str(ch.get("risk_tag", "选择")), str(ch.get("label", "")), "" if can_pay else " (金币不足)"]
		var t := _make_lbl(tag_t, 18, Color(1.0, 0.92, 0.38) if can_pay else Color(0.75, 0.45, 0.45))
		t.position = Vector2(18, 12); t.size = Vector2(704, 28)
		btn.add_child(t)

		var d := _make_lbl(str(ch.get("effect_desc", "")), 14, Color(0.92, 0.94, 0.86), true)
		d.position = Vector2(18, 44); d.size = Vector2(704, 42)
		btn.add_child(d)

		btn.pressed.connect(_on_choice_picked.bind(i))
		_choices_box.add_child(btn)


func _on_choice_picked(idx: int) -> void:
	var res := MapEventService.apply_choice(RunData, _current_event, idx)
	_show_outcome_summary(str(res.get("summary", "探索完成。")))


func _on_interactive_finished(sum_txt: String) -> void:
	_custom_host.visible = false
	active_interactive_view = null
	_show_outcome_summary(sum_txt)


func _show_outcome_summary(sum_txt: String) -> void:
	if _gold_lbl: _gold_lbl.text = "💰 %d 金币" % RunData.gold
	_choices_box.visible = false
	_result_lbl.visible = true
	_result_lbl.text = sum_txt
	RunData.record_buff_acquired(str(_current_event.get("title", "事件")), sum_txt.split("\n")[0], "event")
	FeedbackFX.spawn_buff_banner(self, str(_current_event.get("title", "探索收获")), sum_txt.split("\n")[0], Color(0.86, 0.72, 1.0), VisualAssets.get_texture(str(_current_event.get("icon_path", "res://assets/ui/icon_gift.png"))))
	_render_pending_level_ups()


func _render_pending_level_ups() -> void:
	for c in _lv_grid.get_children():
		c.queue_free()
	if RunData.pending_level_ups <= 0:
		_lv_title.visible = false
		_lv_grid.visible = false
		_done_btn.visible = true
		return

	_done_btn.visible = false
	_lv_title.visible = true
	_lv_grid.visible = true
	_lv_title.text = "★ 大脑进化至 Lv.%d！选 1 项强化芯片（剩 %d 次）★" % [RunData.player_level, RunData.pending_level_ups]

	for ch in ShopService.roll_level_up_choices(4):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(174, 184)
		btn.flat = false
		var r := str(ch.get("rarity", "common"))
		var is_epic := r == "epic"; var is_rare := r == "rare"
		var bg_c := Color(0.24, 0.12, 0.32, 0.98) if is_epic else (Color(0.16, 0.22, 0.34, 0.96) if is_rare else Color(0.20, 0.14, 0.08, 0.96))
		var bd_c := Color(1.0, 0.78, 0.20, 1.0) if is_epic else (Color(0.38, 0.78, 1.0, 1.0) if is_rare else Color(0.75, 0.56, 0.22, 1.0))
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg_c, bd_c))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.12, 0.98), Color(1.0, 0.90, 0.25, 1.0)))
		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 10; vb.offset_top = 14; vb.offset_right = -10; vb.offset_bottom = -12
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 10)
		btn.add_child(vb)
		var tag_txt := "【★ 史诗】" if is_epic else ("【稀有】" if is_rare else "【芯片】")
		var tag_col := Color(1.0, 0.80, 0.24) if is_epic else (Color(0.45, 0.85, 1.0) if is_rare else Color(0.65, 0.95, 0.55))
		vb.add_child(_make_lbl(tag_txt, 13, tag_col))
		vb.add_child(_make_lbl(str(ch["title"]), 18, Color(1.0, 0.92, 0.38), true))
		vb.add_child(_make_lbl(str(ch["stat_label"]), 15, Color(0.98, 0.96, 0.88), true))
		btn.pressed.connect(func() -> void:
			RunData.apply_stat_deltas({str(ch["stat"]): float(ch["val"])})
			RunData.pending_level_ups -= 1
			RunData.record_buff_acquired(str(ch["title"]), str(ch["stat_label"]), "chip")
			FeedbackFX.spawn_buff_banner(self, "大脑芯片：%s" % str(ch["title"]), str(ch["stat_label"]), bd_c, VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
			_render_pending_level_ups()
		)
		_lv_grid.add_child(btn)


func _make_lbl(txt: String, sz: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
