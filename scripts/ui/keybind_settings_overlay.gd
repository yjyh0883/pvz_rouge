extends CanvasLayer
class_name KeybindSettingsOverlay

## 三段式一屏免滚动按键与音频弹窗：置顶凹槽音频条 + 扁平斑马双栏按键（右栏 2 列卡槽）+ 底栏隔离操作

signal keybinds_changed()
signal closed()

const WIDE_KEYS: Array[int] = [KEY_SPACE, KEY_TAB, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_ENTER, KEY_KP_ENTER]

var _listening_action: String = ""
var _pulse_time: float = 0.0
var _swap_flash_action: String = ""
var _swap_flash_left: float = 0.0
var _status_fade_left: float = 0.0
var _reset_confirm_left: float = 0.0
var _action_buttons: Dictionary = {}
var _action_labels: Dictionary = {}
var _status_lbl: Label
var _reset_btn: Button
var _modal: PanelContainer
var _scroll: ScrollContainer


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_build_ui()
	_refresh_buttons()
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if MobileViewportHelper.is_back_consumed_this_frame():
			return
		MobileViewportHelper.mark_back_consumed()
		_close_overlay()


func _process(delta: float) -> void:
	var need_tick: bool = false
	if _listening_action != "":
		_pulse_time += delta
		need_tick = true
		var lbtn := _action_buttons.get(_listening_action) as Button
		if lbtn != null:
			var sb := lbtn.get_theme_stylebox("normal") as StyleBoxFlat
			if sb != null:
				var p := 0.5 + 0.5 * sin(_pulse_time * 7.0)
				sb.border_color = Color(1.0, 0.78 + 0.16 * p, 0.14 + 0.22 * p, 0.75 + 0.25 * p)
				sb.shadow_color = Color(1.0, 0.80, 0.18, 0.18 + 0.30 * p)
	if _swap_flash_left > 0.0:
		_swap_flash_left = maxf(0.0, _swap_flash_left - delta)
		need_tick = true
		if _swap_flash_left <= 0.0:
			_swap_flash_action = ""
			_refresh_buttons()
	if _status_fade_left > 0.0:
		_status_fade_left = maxf(0.0, _status_fade_left - delta)
		need_tick = true
		if _status_lbl != null:
			_status_lbl.modulate.a = clampf(_status_fade_left / 0.45, 0.0, 1.0)
			if _status_fade_left <= 0.0:
				_status_lbl.text = ""
				_status_lbl.modulate.a = 1.0
	if _reset_confirm_left > 0.0:
		_reset_confirm_left = maxf(0.0, _reset_confirm_left - delta)
		need_tick = true
		if _reset_confirm_left <= 0.0 and _reset_btn != null:
			_reset_btn.text = "恢复默认"
			KeybindStyleHelper.style_secondary_reset(_reset_btn, false)
	if not need_tick:
		set_process(false)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.name = "DimOverlay"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.025, 0.025, 0.74)
	add_child(bg)

	var center := CenterContainer.new()
	center.position = Vector2.ZERO
	center.size = Vector2(1280.0, 720.0)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_modal = PanelContainer.new()
	_modal.name = "SettingsModal"
	_modal.custom_minimum_size = Vector2(880, 608)
	_modal.add_theme_stylebox_override("panel", KeybindStyleHelper.make_panel_box())
	center.add_child(_modal)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_modal.add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	margin.add_child(root_vb)

	root_vb.add_child(_build_header())
	root_vb.add_child(KeybindAudioBar.build(self))

	_scroll = KeybindAudioBar.build_keybind_area(_on_keycap_picked, _action_buttons, _action_labels)
	root_vb.add_child(_scroll)
	root_vb.add_child(KeybindStyleHelper.make_separator(false, 0.38))
	root_vb.add_child(_build_footer())


func _build_header() -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.custom_minimum_size = Vector2(0, 36)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(40, 36)
	hb.add_child(spacer)

	var title_box := HBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 8)
	title_box.add_child(VisualAssets.make_icon("res://assets/ui/ui_controls.png", 26.0))
	var title := _make_lbl("按键与音频", 24, Color(1.0, 0.90, 0.38), HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_constant_override("outline_size", 4)
	title_box.add_child(title)
	hb.add_child(title_box)

	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.custom_minimum_size = Vector2(40, 36)
	close_btn.add_theme_font_size_override("font_size", 22)
	KeybindStyleHelper.style_close_button(close_btn)
	close_btn.pressed.connect(_close_overlay)
	hb.add_child(close_btn)
	return hb


func _build_footer() -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.name = "FooterBox"
	hb.custom_minimum_size = Vector2(0, 42)
	hb.add_theme_constant_override("separation", 14)

	_reset_btn = Button.new()
	_reset_btn.text = "恢复默认"
	_reset_btn.custom_minimum_size = Vector2(132, 38)
	_reset_btn.add_theme_font_size_override("font_size", 14)
	KeybindStyleHelper.style_secondary_reset(_reset_btn, false)
	_reset_btn.pressed.connect(_on_reset_pressed)
	hb.add_child(_reset_btn)

	if bool(ProjectSettings.get_setting("application/config/enable_debug_panel", true)) or OS.is_debug_build():
		var dbg_btn := Button.new()
		dbg_btn.name = "DebugPanelButton"
		dbg_btn.text = "调试面板"
		dbg_btn.custom_minimum_size = Vector2(118, 38)
		dbg_btn.add_theme_font_size_override("font_size", 14)
		KeybindStyleHelper.style_secondary_reset(dbg_btn, false)
		dbg_btn.pressed.connect(func() -> void:
			var cp := get_tree().root.get_node_or_null("CheatPanel") if (get_tree() != null and get_tree().root != null) else null
			_close_overlay()
			if cp != null and cp.has_method("open_panel"):
				cp.call("open_panel")
		)
		hb.add_child(dbg_btn)

	_status_lbl = _make_lbl("", 13, Color(0.98, 0.82, 0.42), HORIZONTAL_ALIGNMENT_CENTER)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_status_lbl)

	var done_btn := Button.new()
	done_btn.text = "完成"
	done_btn.custom_minimum_size = Vector2(168, 40)
	done_btn.add_theme_font_size_override("font_size", 17)
	VisualAssets.apply_cta_button_style(done_btn)
	VisualAssets.add_hover_pop(done_btn, 1.04)
	done_btn.pressed.connect(_close_overlay)
	hb.add_child(done_btn)
	return hb


func _on_keycap_picked(aid: String, fallback_label: String) -> void:
	_listening_action = aid
	_pulse_time = 0.0
	_show_status("请按下新键绑定「%s」（Backspace 解绑）" % str(_action_labels.get(aid, fallback_label)), 0.0)
	_refresh_buttons()
	set_process(true)


func _refresh_buttons() -> void:
	for aid_v in _action_buttons:
		var aid := str(aid_v)
		var btn: Button = _action_buttons[aid]
		var waiting := (_listening_action == aid)
		var kc := SaveService.get_action_keycode(aid)
		var ktxt := SaveService.get_key_label(kc)
		var is_wide := waiting or (kc in WIDE_KEYS) or ktxt.length() >= 3
		btn.custom_minimum_size = Vector2(86 if is_wide else 56, 26)
		btn.text = "请按键..." if waiting else ktxt
		var st := "listening" if waiting else ("swapped" if aid == _swap_flash_action else ("unbound" if kc == KEY_NONE else "normal"))
		KeybindStyleHelper.apply_keycap_state(btn, st)


func _on_reset_pressed() -> void:
	if _reset_confirm_left <= 0.0:
		_reset_confirm_left = 3.0
		_reset_btn.text = "确认恢复？"
		KeybindStyleHelper.style_secondary_reset(_reset_btn, true)
		_show_status("再次点击「确认恢复？」还原默认键位", 3.0)
		set_process(true)
		return
	_reset_confirm_left = 0.0
	_listening_action = ""
	_swap_flash_action = ""
	_reset_btn.text = "恢复默认"
	KeybindStyleHelper.style_secondary_reset(_reset_btn, false)
	SaveService.reset_all_keybinds()
	_refresh_buttons()
	_show_status("已恢复全部默认快捷键", 2.2)
	keybinds_changed.emit()


func _show_status(msg: String, fade_after: float) -> void:
	if _status_lbl == null:
		return
	_status_lbl.text = msg
	_status_lbl.modulate.a = 1.0
	_status_fade_left = fade_after
	if fade_after > 0.0:
		set_process(true)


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
		_show_status("已取消按键修改", 1.8)
		_refresh_buttons()
		return
	if kc == KEY_BACKSPACE:
		var ub_target := _listening_action
		SaveService.set_action_keycode(ub_target, KEY_NONE)
		_listening_action = ""
		_refresh_buttons()
		_show_status("已解绑「%s」" % str(_action_labels.get(ub_target, ub_target)), 2.2)
		keybinds_changed.emit()
		return
	if kc == KEY_NONE or (kc in [KEY_ENTER, KEY_KP_ENTER] and SaveService.get_key_label(kc) == "Enter"):
		return
	var target := _listening_action
	var res := SaveService.set_action_keycode(target, kc)
	_listening_action = ""
	var kname := SaveService.get_key_label(kc)
	var swapped := str(res.get("swapped_with", ""))
	var swapped_id := str(res.get("swapped_id", ""))
	if swapped != "" and swapped_id != "":
		_swap_flash_action = swapped_id
		_swap_flash_left = 1.2
		_show_status("已将 [%s] 与「%s」互换" % [kname, swapped], 2.4)
		set_process(true)
	else:
		_show_status("已设「%s」→ [%s]" % [str(_action_labels.get(target, target)), kname], 2.0)
	_refresh_buttons()
	keybinds_changed.emit()


func _make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _close_overlay() -> void:
	closed.emit()
	queue_free()
