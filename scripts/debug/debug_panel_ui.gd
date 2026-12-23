extends CanvasLayer
class_name DebugPanelUI

## 纯暗色扁平开发控制台 UI（紧凑 364×484 五分页浮窗 + 遥测条 + 32px 迷你悬浮条 + 失焦自动半透明 + 场景感知）

const PANEL_SIZE := Vector2(364.0, 484.0)

var cheat_panel: Node = null
var _panel: PanelContainer = null
var _mini_bar: DebugMiniBar = null
var _drag_bar: PanelContainer = null
var _status_label: Label = null
var _tab_row: HBoxContainer = null
var _body: MarginContainer = null
var _collapse_btn: Button = null
var _brush_bar: PanelContainer = null
var _brush_label: Label = null
var _tab_buttons: Array[Button] = []
var _tab_hosts: Array[VBoxContainer] = []
var _quick_sync: Callable = Callable()
var _item_refresh: Callable = Callable()
var _active_tab: int = 0
var _collapsed: bool = false
var _opened: bool = false
var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _feedback_msg: String = ""
var _feedback_timer: float = 0.0
var _target_alpha: float = 0.96


func setup(cp: Node) -> void:
	cheat_panel = cp
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_main_panel()
	_build_mini_bar()
	_build_brush_bar()
	switch_tab(0)
	set_panel_open(false)
	update_brush_banner("")
	refresh_status()


func _build_main_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "DebugMainPanel"
	_panel.theme = DebugThemeHelper.build_theme()
	_panel.position = Vector2(900.0, 48.0)
	_panel.size = PANEL_SIZE
	_panel.custom_minimum_size = PANEL_SIZE
	_panel.add_theme_stylebox_override("panel", DebugThemeHelper.make_flat_box(DebugThemeHelper.BG_PANEL, DebugThemeHelper.BORDER_ACCENT, 1, 6, 0.0, 0.0))
	add_child(_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
	_panel.add_child(root_v)

	# 紧凑 28px 顶栏
	_drag_bar = PanelContainer.new()
	_drag_bar.custom_minimum_size = Vector2(0.0, 28.0)
	_drag_bar.add_theme_stylebox_override("panel", DebugThemeHelper.make_flat_box(DebugThemeHelper.BG_HEADER, Color(0, 0, 0, 0), 0, 5, 8.0, 2.0))
	_drag_bar.gui_input.connect(_on_drag_input)
	root_v.add_child(_drag_bar)

	var header := HBoxContainer.new(); header.add_theme_constant_override("separation", 4)
	_drag_bar.add_child(header)
	var title := DebugThemeHelper.make_label("🛠 DEV CONSOLE [F9]", Color(0.76, 0.88, 1.0), 11)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_collapse_btn = DebugThemeHelper.make_flat_btn("—", DebugThemeHelper.COL_NEUTRAL, func() -> void: set_collapsed(not _collapsed), 20.0, 11)
	_collapse_btn.name = "CollapseButton"
	_collapse_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_collapse_btn.custom_minimum_size = Vector2(24.0, 20.0)
	_collapse_btn.tooltip_text = "切换顶边迷你条"
	header.add_child(_collapse_btn)
	var close_btn := DebugThemeHelper.make_flat_btn("×", DebugThemeHelper.COL_NEUTRAL, func() -> void: set_panel_open(false), 20.0, 12)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	close_btn.custom_minimum_size = Vector2(24.0, 20.0)
	close_btn.tooltip_text = "关闭面板 [F9]"
	header.add_child(close_btn)

	# 22px 遥测条（节点名保持 LiveStatusLabel 以兼容自动化测试）
	var tele_bg := PanelContainer.new()
	tele_bg.add_theme_stylebox_override("panel", DebugThemeHelper.make_flat_box(Color(0.055, 0.070, 0.098, 0.95), DebugThemeHelper.BORDER_SUBTLE, 0, 0, 8.0, 2.0))
	root_v.add_child(tele_bg)
	_status_label = DebugThemeHelper.make_label("", DebugThemeHelper.COL_AMBER, 10)
	_status_label.name = "LiveStatusLabel"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.clip_text = true
	tele_bg.add_child(_status_label)

	var pad_tabs := MarginContainer.new()
	pad_tabs.add_theme_constant_override("margin_left", 6)
	pad_tabs.add_theme_constant_override("margin_right", 6)
	root_v.add_child(pad_tabs)
	_tab_row = HBoxContainer.new(); _tab_row.add_theme_constant_override("separation", 3)
	pad_tabs.add_child(_tab_row)
	var labels := ["⚡快捷", "🌱种植", "🧟僵尸", "🎁饰品", "🗺关卡"]
	for i in range(labels.size()):
		var tb := Button.new()
		tb.text = labels[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0.0, 24.0)
		tb.add_theme_font_size_override("font_size", 11)
		tb.focus_mode = Control.FOCUS_NONE
		var idx := i
		tb.pressed.connect(func() -> void: switch_tab(idx))
		_tab_row.add_child(tb)
		_tab_buttons.append(tb)

	_body = MarginContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("margin_left", 6)
	_body.add_theme_constant_override("margin_right", 6)
	_body.add_theme_constant_override("margin_bottom", 6)
	root_v.add_child(_body)

	for _i in range(5):
		var hv := VBoxContainer.new()
		hv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hv.add_theme_constant_override("separation", 5)
		hv.visible = false
		_body.add_child(hv)
		_tab_hosts.append(hv)

	if cheat_panel != null:
		_quick_sync = DebugPanelTabs.build_quick_tab(_tab_hosts[0], cheat_panel)
		DebugPanelTabs.build_plant_tab(_tab_hosts[1], cheat_panel)
		DebugPanelTabs.build_zombie_tab(_tab_hosts[2], cheat_panel)
		_item_refresh = DebugPanelItemTab.build(_tab_hosts[3], cheat_panel)
		DebugPanelTabs.build_level_tab(_tab_hosts[4], cheat_panel)


func _build_mini_bar() -> void:
	_mini_bar = DebugMiniBar.new()
	_mini_bar.setup(cheat_panel, self)
	_mini_bar.expand_requested.connect(func() -> void: set_collapsed(false))
	_mini_bar.visible = false
	add_child(_mini_bar)


func _build_brush_bar() -> void:
	_brush_bar = PanelContainer.new()
	_brush_bar.name = "DebugBrushBar"
	_brush_bar.theme = DebugThemeHelper.build_theme()
	_brush_bar.position = Vector2(390.0, 682.0)
	_brush_bar.custom_minimum_size = Vector2(500.0, 28.0)
	_brush_bar.add_theme_stylebox_override("panel", DebugThemeHelper.make_flat_box(DebugThemeHelper.BG_HEADER, DebugThemeHelper.COL_AMBER, 1, 5, 10.0, 3.0))
	_brush_bar.visible = false
	add_child(_brush_bar)

	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
	_brush_bar.add_child(h)
	_brush_label = DebugThemeHelper.make_label("", DebugThemeHelper.COL_AMBER, 11)
	_brush_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_brush_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(_brush_label)
	var cancel_btn := DebugThemeHelper.make_flat_btn("取消", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		if cheat_panel != null: cheat_panel.call("clear_brush")
	, 20.0, 10)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cancel_btn.custom_minimum_size = Vector2(44.0, 20.0)
	h.add_child(cancel_btn)


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer = maxf(0.0, _feedback_timer - delta)
		if _feedback_timer == 0.0:
			_feedback_msg = ""
			refresh_status()
	if not _opened or _panel == null:
		return
	var active_ctrl: Control = _mini_bar if _collapsed else _panel
	if active_ctrl == null or not active_ctrl.visible:
		return
	var want_alpha := 0.96
	if not _dragging and not _has_open_popup(active_ctrl):
		var mp := get_viewport().get_mouse_position() if get_viewport() != null else Vector2(-999, -999)
		if not active_ctrl.get_global_rect().grow(10.0).has_point(mp):
			want_alpha = 0.50
	if not is_equal_approx(_target_alpha, want_alpha):
		_target_alpha = want_alpha
		var tw := create_tween()
		tw.tween_property(active_ctrl, "modulate:a", want_alpha, 0.16)


func _has_open_popup(root: Node) -> bool:
	for ch in root.find_children("*", "PopupMenu", true, false):
		if (ch as PopupMenu).visible:
			return true
	return false


func notify_action(msg: String) -> void:
	_feedback_msg = msg
	_feedback_timer = 1.6
	if _status_label != null:
		_status_label.text = "✓ " + msg
		_status_label.add_theme_color_override("font_color", Color(0.54, 0.94, 0.62))


func switch_tab(idx: int) -> void:
	_active_tab = clampi(idx, 0, _tab_hosts.size() - 1)
	for i in range(_tab_hosts.size()):
		_tab_hosts[i].visible = (i == _active_tab)
		var active := (i == _active_tab)
		DebugThemeHelper.style_button(_tab_buttons[i], DebugThemeHelper.COL_ACTIVE if active else DebugThemeHelper.COL_NEUTRAL, DebugThemeHelper.TXT_ON if active else DebugThemeHelper.TXT_MUTED, DebugThemeHelper.COL_ACTIVE.lightened(0.35) if active else DebugThemeHelper.BORDER_SUBTLE, 1, 4.0)
	if _active_tab == 3 and _item_refresh.is_valid():
		_item_refresh.call()


func set_collapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	if _panel != null: _panel.visible = _opened and (not collapsed)
	if _mini_bar != null:
		_mini_bar.visible = _opened and collapsed
		if _mini_bar.visible:
			_mini_bar.modulate.a = 0.96
			_mini_bar.sync_state(cheat_panel)
	if _collapse_btn != null: _collapse_btn.text = "▢" if collapsed else "—"
	_target_alpha = 0.96


func is_collapsed() -> bool:
	return _collapsed


func sync_quick_toggles() -> void:
	if _quick_sync.is_valid(): _quick_sync.call()
	if _mini_bar != null and is_instance_valid(_mini_bar): _mini_bar.sync_state(cheat_panel)


func refresh_status() -> void:
	if _feedback_timer > 0.0 and _feedback_msg != "": return
	if _status_label != null and cheat_panel != null and cheat_panel.has_method("get_live_status_text"):
		_status_label.text = str(cheat_panel.call("get_live_status_text"))
		_status_label.add_theme_color_override("font_color", DebugThemeHelper.COL_AMBER)
	if _mini_bar != null and _mini_bar.visible: _mini_bar.sync_state(cheat_panel)


func set_panel_open(opened: bool) -> void:
	var was_open := _opened
	_opened = opened
	if _panel != null:
		_panel.visible = opened and (not _collapsed)
		if _panel.visible: _panel.modulate.a = 0.96
	if _mini_bar != null: _mini_bar.visible = opened and _collapsed
	if opened and not was_open and cheat_panel != null:
		var in_combat := DebugActions.get_game_manager(cheat_panel.get_tree()) != null
		switch_tab(0 if in_combat else 4)
		sync_quick_toggles()
		refresh_status()


func is_panel_open() -> bool:
	return _opened


func update_brush_banner(text: String) -> void:
	if _brush_bar == null or _brush_label == null: return
	_brush_bar.visible = (text != "")
	_brush_label.text = text


func is_point_over_ui(pos: Vector2) -> bool:
	if _panel != null and _panel.visible and _panel.get_global_rect().has_point(pos): return true
	if _mini_bar != null and _mini_bar.visible and _mini_bar.get_global_rect().has_point(pos): return true
	if _brush_bar != null and _brush_bar.visible and _brush_bar.get_global_rect().has_point(pos): return true
	return false


func _on_drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_dragging = true
			_drag_offset = _panel.position - mb.global_position
		else:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var np := (event as InputEventMouseMotion).global_position + _drag_offset
		_panel.position = Vector2(clampf(np.x, 0.0, 1280.0 - _panel.size.x), clampf(np.y, 0.0, 720.0 - 60.0))
