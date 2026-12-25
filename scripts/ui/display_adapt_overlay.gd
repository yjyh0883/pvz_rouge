extends CanvasLayer
class_name DisplayAdaptOverlay



class _SafeGuideRect extends Control:
	func _ready() -> void :
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void :
		var vp: = get_viewport()
		if vp == null:
			return
		var vsz: = vp.get_visible_rect().size
		var sm: = PlatformProfile.get_safe_margins_viewport(vp)
		var l: = float(sm["left"])
		var t: = float(sm["top"])
		var r: = maxf(l + 40.0, vsz.x - float(sm["right"]))
		var b: = maxf(t + 40.0, vsz.y - float(sm["bottom"]))
		var rect: = Rect2(l, t, r - l, b - t)
		var col: = Color(1.0, 0.86, 0.28, 0.9)
		draw_rect(rect, Color(1.0, 0.86, 0.28, 0.34), false, 1.5)
		var arm: = 26.0
		var w: = 4.0
		draw_line(Vector2(l, t), Vector2(l + arm, t), col, w)
		draw_line(Vector2(l, t), Vector2(l, t + arm), col, w)
		draw_line(Vector2(r, t), Vector2(r - arm, t), col, w)
		draw_line(Vector2(r, t), Vector2(r, t + arm), col, w)
		draw_line(Vector2(l, b), Vector2(l + arm, b), col, w)
		draw_line(Vector2(l, b), Vector2(l, b - arm), col, w)
		draw_line(Vector2(r, b), Vector2(r - arm, b), col, w)
		draw_line(Vector2(r, b), Vector2(r, b - arm), col, w)


var _guide: _SafeGuideRect = null
var _info_lbl: Label = null
var _mode_btns: Dictionary = {}
var _sliders: Dictionary = {}
var _val_lbls: Dictionary = {}
var _font_btns: Dictionary = {}
var _syncing: bool = false


static func open(parent: Node) -> DisplayAdaptOverlay:
	if parent == null:
		return null
	var existing: = parent.get_node_or_null("DisplayAdaptOverlay") as DisplayAdaptOverlay
	if existing != null and is_instance_valid(existing):
		existing.sync_from_service()
		return existing
	var ov: = DisplayAdaptOverlay.new()
	parent.add_child(ov)
	return ov


func _init() -> void :
	name = "DisplayAdaptOverlay"
	layer = 106
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void :
	add_to_group("display_adapt_overlay")
	_build_ui()
	sync_from_service()
	MobileViewportHelper.attach_centered_layout(self)


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		queue_free()


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if MobileViewportHelper.is_back_consumed_this_frame():
			return
		MobileViewportHelper.mark_back_consumed()
		queue_free()


func _build_ui() -> void :
	var dim: = ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.28)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_guide = _SafeGuideRect.new()
	_guide.name = "SafeGuideDraw"
	add_child(_guide)

	var panel: = Panel.new()
	panel.name = "AdaptPanel"
	panel.position = Vector2(350.0, 84.0)
	panel.size = Vector2(580.0, 552.0)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.94), Color(0.86, 0.68, 0.26, 1.0)))
	add_child(panel)

	var title: = Label.new()
	title.text = "画面与 UI 适配"
	title.position = Vector2(20.0, 14.0)
	title.size = Vector2(540.0, 34.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.4))
	FontStyles.apply_title(title)
	panel.add_child(title)

	_info_lbl = Label.new()
	_info_lbl.position = Vector2(20.0, 50.0)
	_info_lbl.size = Vector2(540.0, 24.0)
	_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 15))
	_info_lbl.add_theme_color_override("font_color", Color(0.8, 0.95, 0.78))
	panel.add_child(_info_lbl)

	var mode_row: = HBoxContainer.new()
	mode_row.position = Vector2(22.0, 82.0)
	mode_row.size = Vector2(536.0, 42.0)
	mode_row.add_theme_constant_override("separation", 8)
	panel.add_child(mode_row)
	for m_id in DisplayAdaptService.VALID_MODES:
		var btn: = Button.new()
		btn.name = "ModeBtn_" + m_id
		btn.text = str(DisplayAdaptService.MODE_LABELS[m_id])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		btn.add_theme_font_size_override("font_size", 14)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_mode_picked.bind(m_id))
		mode_row.add_child(btn)
		_mode_btns[m_id] = btn

	var vbox: = VBoxContainer.new()
	vbox.position = Vector2(24.0, 134.0)
	vbox.size = Vector2(532.0, 326.0)
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	_add_slider_row(vbox, "stretch_x", "StretchXSlider", "横向拉伸", 0.75, 1.25, 0.01, true)
	_add_slider_row(vbox, "stretch_y", "StretchYSlider", "纵向拉伸", 0.75, 1.25, 0.01, true)
	_add_slider_row(vbox, "safe_margin_x", "SafeXSlider", "左右边距", 0.0, 120.0, 4.0, false)
	_add_slider_row(vbox, "safe_margin_y", "SafeYSlider", "上下边距", 0.0, 60.0, 4.0, false)
	_add_slider_row(vbox, "hud_scale", "HudScaleSlider", "战斗UI缩放", 0.85, 1.15, 0.05, true)
	_font_btns = FontStyles.build_font_preset_row(vbox, _on_font_preset_picked)

	var foot: = HBoxContainer.new()
	foot.position = Vector2(24.0, 482.0)
	foot.size = Vector2(532.0, 50.0)
	foot.add_theme_constant_override("separation", 18)
	panel.add_child(foot)

	var reset_btn: = Button.new()
	reset_btn.name = "ResetButton"
	reset_btn.text = "恢复默认"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.add_theme_font_size_override("font_size", 17)
	reset_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(reset_btn)
	reset_btn.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.03)
		DisplayAdaptService.reset_to_defaults(get_tree(), true)
		sync_from_service()
	)
	foot.add_child(reset_btn)

	var close_btn: = Button.new()
	close_btn.name = "CloseButton"
	close_btn.text = "完成保存"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.add_theme_font_size_override("font_size", 18)
	close_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_cta_button_style(close_btn)
	close_btn.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.03)
		queue_free()
	)
	foot.add_child(close_btn)


func _add_slider_row(vbox: VBoxContainer, key: String, s_name: String, label_txt: String, min_v: float, max_v: float, step_v: float, is_pct: bool) -> void :
	var row: = HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, 40.0)
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	var lbl: = Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(96.0, 0.0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.8))
	row.add_child(lbl)

	var minus: = Button.new()
	minus.text = "−"
	minus.custom_minimum_size = Vector2(36.0, 36.0)
	minus.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_small_button_style(minus)
	row.add_child(minus)

	var sl: = HSlider.new()
	sl.name = s_name
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	PvzOptionsStyleHelper.apply_pvz_slider(sl)
	row.add_child(sl)

	var plus: = Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(36.0, 36.0)
	plus.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_small_button_style(plus)
	row.add_child(plus)

	var val_l: = Label.new()
	val_l.custom_minimum_size = Vector2(68.0, 0.0)
	val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_l.add_theme_font_size_override("font_size", 14)
	val_l.add_theme_color_override("font_color", Color(1.0, 0.9, 0.36))
	row.add_child(val_l)

	var nudge: = 0.05 if is_pct else step_v
	minus.pressed.connect( func() -> void : sl.value = clampf(sl.value - nudge, min_v, max_v))
	plus.pressed.connect( func() -> void : sl.value = clampf(sl.value + nudge, min_v, max_v))
	sl.value_changed.connect( func(v: float) -> void : _on_slider_changed(key, v, is_pct))
	_sliders[key] = sl
	_val_lbls[key] = {"lbl": val_l, "pct": is_pct}


func _on_mode_picked(mode_id: String) -> void:
	if _syncing: return
	Sfx.play("ui_click", 0.03); DisplayAdaptService.save_and_apply({"fit_mode": mode_id}, get_tree(), true); sync_from_service()
func _on_font_preset_picked(pid: String) -> void:
	if _syncing: return
	Sfx.play("ui_click", 0.03); DisplayAdaptService.save_and_apply({"font_preset": pid}, get_tree(), true); sync_from_service()


func _on_slider_changed(key: String, val: float, is_pct: bool) -> void :
	if _syncing:
		return
	var patch: = {key: val}
	if key == "stretch_x" or key == "stretch_y":
		patch["fit_mode"] = "custom"
	DisplayAdaptService.save_and_apply(patch, get_tree(), true)
	_update_val_label(key, val, is_pct)
	_refresh_mode_styles(DisplayAdaptService.get_fit_mode())
	sync_guide_and_info()


func sync_from_service() -> void :
	_syncing = true
	var cfg: = DisplayAdaptService.get_settings()
	var mode: = str(cfg["fit_mode"])
	for k in _sliders.keys():
		var sl: = _sliders[k] as HSlider
		var v: = float(cfg[k])
		sl.value = v
		var meta: Dictionary = _val_lbls[k]
		_update_val_label(str(k), v, bool(meta["pct"]))
	_refresh_mode_styles(mode)
	FontStyles.refresh_font_preset_buttons(_font_btns, DisplayAdaptService.get_font_preset())
	_syncing = false
	sync_guide_and_info()


func _update_val_label(key: String, val: float, is_pct: bool) -> void :
	var lbl: = (_val_lbls[key] as Dictionary)["lbl"] as Label
	lbl.text = ("%d%%" % int(round(val * 100.0))) if is_pct else ("%d px" % int(round(val)))


func _refresh_mode_styles(active_mode: String) -> void :
	for m_id in _mode_btns.keys():
		var btn: = _mode_btns[m_id] as Button
		var active: bool = (str(m_id) == active_mode)
		if active:
			VisualAssets.apply_cta_button_style(btn)
		else:
			VisualAssets.apply_stone_button_style(btn)


func sync_guide_and_info() -> void :
	if _guide != null and is_instance_valid(_guide):
		_guide.queue_redraw()
	if _info_lbl != null and is_instance_valid(_info_lbl):
		var vp: = get_viewport()
		var vsz: = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
		var win_sz: = DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1280, 720)
		var mode: = DisplayAdaptService.get_fit_mode()
		var mlabel: = str(DisplayAdaptService.MODE_LABELS.get(mode, mode))
		_info_lbl.text = "模式:%s  |  逻辑视口:%d×%d  |  窗口:%d×%d" % [mlabel, int(round(vsz.x)), int(round(vsz.y)), win_sz.x, win_sz.y]
