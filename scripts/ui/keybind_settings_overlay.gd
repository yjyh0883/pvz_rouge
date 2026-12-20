extends CanvasLayer
class_name KeybindSettingsOverlay

## 专用快捷键与操作配置界面（支持主菜单、路线图与暂停菜单三大入口调用）

signal keybinds_changed()
signal closed()

var _listening_action: String = ""
var _action_buttons: Dictionary = {}
var _status_lbl: Label
var _panel: Panel


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh_buttons()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.03, 0.74)
	add_child(bg)

	_panel = Panel.new()
	_panel.position = Vector2(240, 40); _panel.size = Vector2(800, 640)
	_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.98), Color(0.84, 0.64, 0.24, 1.0)))
	add_child(_panel)

	var title_ico := VisualAssets.make_icon("res://assets/ui/ui_controls.png", 30.0)
	title_ico.position = Vector2(210, 22); _panel.add_child(title_ico)
	var title := _make_lbl("按键与音频", 28, Color(1.0, 0.92, 0.36), HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(40, 18); title.size = Vector2(720, 38)
	title.add_theme_constant_override("outline_size", 5)
	_panel.add_child(title)

	var sub := _make_lbl("点选重绑 · 冲突互换 · Esc 取消", 13, Color(0.82, 0.92, 0.80), HORIZONTAL_ALIGNMENT_CENTER, true)
	sub.position = Vector2(36, 58); sub.size = Vector2(728, 28)
	_panel.add_child(sub)

	var left_h := _make_lbl("战术与核心操控", 16, Color(0.50, 0.90, 1.0))
	left_h.position = Vector2(34, 96); left_h.size = Vector2(350, 24); _panel.add_child(left_h)
	var right_h := _make_lbl("植物卡槽选卡", 16, Color(0.68, 0.96, 0.56))
	right_h.position = Vector2(416, 96); right_h.size = Vector2(350, 24); _panel.add_child(right_h)

	var left_vb := _make_col_box(Vector2(34, 126), Vector2(350, 310))
	var right_scroll := ScrollContainer.new()
	right_scroll.position = Vector2(416, 126); right_scroll.size = Vector2(358, 330)
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var right_vb := _make_col_box(Vector2.ZERO, Vector2(344, 330))
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.add_child(right_vb)
	_panel.add_child(left_vb); _panel.add_child(right_scroll)

	for entry in SaveService.KEYBIND_ACTIONS:
		var aid := str(entry["id"])
		var row := _make_bind_row(aid, str(entry["label"]))
		if str(entry["group"]) == "tactical":
			left_vb.add_child(row)
		else:
			right_vb.add_child(row)

	_build_audio_bar()

	_status_lbl = _make_lbl("", 14, Color(0.95, 0.88, 0.55), HORIZONTAL_ALIGNMENT_CENTER, true)
	_status_lbl.position = Vector2(36, 520); _status_lbl.size = Vector2(728, 28)
	_panel.add_child(_status_lbl)

	var reset_btn := Button.new()
	reset_btn.position = Vector2(166, 560); reset_btn.size = Vector2(210, 44)
	reset_btn.text = "恢复默认按键"; reset_btn.add_theme_font_size_override("font_size", 18)
	VisualAssets.apply_stone_button_style(reset_btn)
	VisualAssets.add_hover_pop(reset_btn, 1.04)
	reset_btn.pressed.connect(func() -> void:
		_listening_action = ""
		SaveService.reset_all_keybinds()
		_refresh_buttons()
		_status_lbl.text = "已恢复所有默认快捷键！"
		keybinds_changed.emit()
	)
	_panel.add_child(reset_btn)

	var done_btn := Button.new()
	done_btn.position = Vector2(424, 560); done_btn.size = Vector2(210, 44)
	done_btn.text = "完成并关闭"; done_btn.add_theme_font_size_override("font_size", 18)
	VisualAssets.apply_cta_button_style(done_btn)
	VisualAssets.add_hover_pop(done_btn, 1.04)
	done_btn.pressed.connect(_close_overlay)
	_panel.add_child(done_btn)


func _build_audio_bar() -> void:
	var bar := Panel.new()
	bar.position = Vector2(34, 460); bar.size = Vector2(732, 50)
	bar.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.92), Color(0.54, 0.40, 0.18, 0.92)))
	_panel.add_child(bar)

	var bgm_v := SaveService.get_audio_bgm_volume()
	var sfx_v := SaveService.get_audio_sfx_volume()
	var muted := SaveService.is_audio_muted()

	var bgm_lbl := _make_lbl("音乐 %d%%" % int(round(bgm_v * 100.0)), 14, Color(0.95, 0.90, 0.65))
	bgm_lbl.position = Vector2(14, 13); bgm_lbl.size = Vector2(88, 24); bar.add_child(bgm_lbl)
	var bgm_sl := HSlider.new()
	bgm_sl.position = Vector2(104, 15); bgm_sl.size = Vector2(160, 20); bgm_sl.min_value = 0.0; bgm_sl.max_value = 1.0; bgm_sl.step = 0.05; bgm_sl.value = bgm_v
	bar.add_child(bgm_sl)

	var sfx_lbl := _make_lbl("音效 %d%%" % int(round(sfx_v * 100.0)), 14, Color(0.78, 0.96, 0.72))
	sfx_lbl.position = Vector2(288, 13); sfx_lbl.size = Vector2(88, 24); bar.add_child(sfx_lbl)
	var sfx_sl := HSlider.new()
	sfx_sl.position = Vector2(378, 15); sfx_sl.size = Vector2(160, 20); sfx_sl.min_value = 0.0; sfx_sl.max_value = 1.0; sfx_sl.step = 0.05; sfx_sl.value = sfx_v
	bar.add_child(sfx_sl)

	var mute_btn := Button.new()
	mute_btn.position = Vector2(566, 8); mute_btn.size = Vector2(150, 34); mute_btn.toggle_mode = true; mute_btn.button_pressed = muted
	mute_btn.text = "静音：开" if muted else "静音：关"
	mute_btn.add_theme_font_size_override("font_size", 14)
	VisualAssets.apply_small_button_style(mute_btn)
	bar.add_child(mute_btn)

	var sync_audio := func() -> void:
		bgm_lbl.text = "音乐 %d%%" % int(round(bgm_sl.value * 100.0))
		sfx_lbl.text = "音效 %d%%" % int(round(sfx_sl.value * 100.0))
		mute_btn.text = "静音：开" if mute_btn.button_pressed else "静音：关"
		Sfx.set_volumes(bgm_sl.value, sfx_sl.value, mute_btn.button_pressed)
	bgm_sl.value_changed.connect(func(_v: float) -> void: sync_audio.call())
	sfx_sl.value_changed.connect(func(_v: float) -> void: sync_audio.call())
	sfx_sl.drag_ended.connect(func(_changed: bool) -> void: Sfx.play("ui_click", 0.03, -2.0))
	mute_btn.toggled.connect(func(_on: bool) -> void:
		sync_audio.call()
		Sfx.play("ui_click", 0.03, -2.0)
	)


func _make_col_box(pos: Vector2, sz: Vector2) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.position = pos; vb.size = sz
	vb.add_theme_constant_override("separation", 10)
	return vb


func _make_bind_row(aid: String, label_txt: String) -> Panel:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(350, 46)
	row.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.90), Color(0.42, 0.30, 0.16, 0.88)))
	var lbl := _make_lbl(label_txt, 14, Color(0.95, 0.94, 0.86))
	lbl.position = Vector2(12, 8); lbl.size = Vector2(210, 30); lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)

	var btn := Button.new()
	btn.position = Vector2(226, 6); btn.size = Vector2(114, 34); btn.flat = false
	btn.add_theme_font_size_override("font_size", 14)
	btn.pressed.connect(func() -> void:
		_listening_action = aid
		_status_lbl.text = "按下新键绑定「%s」（Esc 取消）" % label_txt
		_refresh_buttons()
	)
	row.add_child(btn)
	_action_buttons[aid] = btn
	return row


func _refresh_buttons() -> void:
	for aid_v in _action_buttons:
		var aid := str(aid_v)
		var btn: Button = _action_buttons[aid]
		var waiting: bool = (_listening_action == aid)
		btn.text = "按下新键..." if waiting else "[ %s ]" % SaveService.get_key_label(SaveService.get_action_keycode(aid))
		var sb := VisualAssets.make_wood_panel_style(
			Color(0.32, 0.24, 0.08, 0.98) if waiting else Color(0.20, 0.16, 0.10, 0.95),
			Color(1.0, 0.90, 0.22, 1.0) if waiting else Color(0.64, 0.48, 0.24, 0.95)
		)
		sb.set_border_width_all(2 if waiting else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var kc: int = (event as InputEventKey).keycode
	if _listening_action == "":
		if kc == KEY_ESCAPE:
			_close_overlay()
			get_viewport().set_input_as_handled()
		return

	get_viewport().set_input_as_handled()
	if kc == KEY_ESCAPE:
		_listening_action = ""
		_status_lbl.text = "已取消当前按键修改。"
		_refresh_buttons()
		return
	if kc in [KEY_ENTER, KEY_KP_ENTER] and SaveService.get_key_label(kc) == "Enter":
		return
	var target := _listening_action
	var res := SaveService.set_action_keycode(target, kc)
	_listening_action = ""
	_refresh_buttons()
	var kname := SaveService.get_key_label(kc)
	var swapped := str(res.get("swapped_with", ""))
	_status_lbl.text = "已设 [ %s ]（与「%s」互换）" % [kname, swapped] if swapped != "" else "已设 [ %s ]" % kname
	keybinds_changed.emit()


func _close_overlay() -> void:
	closed.emit()
	queue_free()


func _make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt; l.horizontal_alignment = align; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
