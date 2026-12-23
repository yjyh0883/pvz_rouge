extends PanelContainer
class_name DebugMiniBar

## 调试控制台顶边 32px 迷你悬浮条（完全不遮挡 5×9 草坪，保留高频操作与开关计数）

signal expand_requested

var _cp: Node = null
var _ui: Node = null
var _spd_btns: Dictionary = {}
var _pause_btn: Button = null
var _next_btn: Button = null
var _kill_btn: Button = null
var _sun_btn: Button = null
var _count_lbl: Label = null
var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO


func setup(cp: Node, ui: Node) -> void:
	_cp = cp
	_ui = ui
	name = "DebugMiniBar"
	theme = DebugThemeHelper.build_theme()
	position = Vector2(316.0, 6.0)
	custom_minimum_size = Vector2(0.0, 30.0)
	add_theme_stylebox_override("panel", DebugThemeHelper.make_flat_box(DebugThemeHelper.BG_HEADER, DebugThemeHelper.BORDER_ACCENT, 1, 5, 6.0, 3.0))
	gui_input.connect(_on_drag_input)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	add_child(h)

	var exp_btn := DebugThemeHelper.make_flat_btn("▢ F9展开", DebugThemeHelper.COL_NEUTRAL, func() -> void: expand_requested.emit(), 22.0, 10)
	exp_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	exp_btn.tooltip_text = "展开完整调试控制台"
	h.add_child(exp_btn)

	h.add_child(_make_sep())

	for mult in [1.0, 2.0, 4.0]:
		var m_val: float = float(mult)
		var b := DebugThemeHelper.make_flat_btn("%d×" % int(m_val), DebugThemeHelper.COL_NEUTRAL, func() -> void:
			if _cp != null: _cp.call("set_debug_time_scale", m_val)
		, 22.0, 10)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.custom_minimum_size = Vector2(28.0, 22.0)
		h.add_child(b)
		_spd_btns[m_val] = b

	h.add_child(_make_sep())

	_pause_btn = Button.new()
	_pause_btn.set_meta("_base_label", "刷怪")
	_pause_btn.toggle_mode = true
	_pause_btn.custom_minimum_size = Vector2(54.0, 22.0)
	_pause_btn.add_theme_font_size_override("font_size", 10)
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.tooltip_text = "暂停/恢复出僵尸 [F3]"
	_pause_btn.toggled.connect(func(on: bool) -> void:
		if _cp != null and not bool(_pause_btn.get_meta("_syncing", false)):
			_cp.call("set_pause_spawning", on)
	)
	h.add_child(_pause_btn)

	_next_btn = DebugThemeHelper.make_flat_btn("⏭ 下波", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		if _cp != null: _cp.call("skip_sub_wave")
		_notify("已跳过当前小波")
	, 22.0, 10)
	_next_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(_next_btn)

	_kill_btn = DebugThemeHelper.make_flat_btn("💀 秒杀", DebugThemeHelper.COL_DANGER, func() -> void:
		if _cp != null: _cp.call("kill_all_zombies")
		_notify("已清空场上僵尸")
	, 22.0, 10)
	_kill_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(_kill_btn)

	_sun_btn = DebugThemeHelper.make_flat_btn("+1000☀", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		if _cp != null and DebugActions.add_sun(_cp.get_tree(), 1000):
			_notify("+1000☀ 已发放")
	, 22.0, 10)
	_sun_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(_sun_btn)

	h.add_child(_make_sep())

	_count_lbl = DebugThemeHelper.make_label("○0", DebugThemeHelper.TXT_MUTED, 10)
	_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_lbl.tooltip_text = "当前激活的调试开关数量"
	h.add_child(_count_lbl)


func sync_state(cp: Node) -> void:
	if cp == null or not is_instance_valid(self):
		return
	var in_combat := DebugActions.get_game_manager(cp.get_tree()) != null
	var cur_spd := float(cp.get("debug_time_scale"))
	for mk_v in _spd_btns:
		var b := _spd_btns[mk_v] as Button
		DebugThemeHelper.style_button(b, DebugThemeHelper.COL_ACTIVE if is_equal_approx(cur_spd, float(mk_v)) else DebugThemeHelper.COL_NEUTRAL, DebugThemeHelper.TXT_ON if is_equal_approx(cur_spd, float(mk_v)) else DebugThemeHelper.TXT_MAIN, Color(0, 0, 0, 0), 1, 5.0)
	if _pause_btn != null:
		_pause_btn.set_meta("_syncing", true)
		var psp := bool(cp.get("pause_spawning"))
		_pause_btn.button_pressed = psp
		DebugThemeHelper.style_toggle(_pause_btn, psp, DebugThemeHelper.COL_AMBER.darkened(0.28))
		_pause_btn.set_meta("_syncing", false)
	for btn in [_pause_btn, _next_btn, _kill_btn, _sun_btn]:
		if btn != null:
			btn.disabled = not in_combat
	var n := int(cp.call("get_active_toggle_count")) if cp.has_method("get_active_toggle_count") else 0
	if _count_lbl != null:
		_count_lbl.text = ("●%d开关" % n) if n > 0 else "○0"
		_count_lbl.add_theme_color_override("font_color", DebugThemeHelper.COL_ACTIVE.lightened(0.32) if n > 0 else DebugThemeHelper.TXT_MUTED)


func _notify(msg: String) -> void:
	if _ui != null and _ui.has_method("notify_action"):
		_ui.call("notify_action", msg)


func _make_sep() -> VSeparator:
	var sep := VSeparator.new()
	sep.custom_minimum_size = Vector2(2.0, 16.0)
	return sep


func _on_drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_dragging = true
			_drag_offset = position - mb.global_position
		else:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var np := (event as InputEventMouseMotion).global_position + _drag_offset
		position = Vector2(clampf(np.x, 0.0, 1280.0 - size.x), clampf(np.y, 0.0, 720.0 - size.y))
