extends RefCounted
class_name MapLayoutAndChromeHelper

## 远征路线图宽屏安全区布局、侧栏展开动画与顶部胶囊点击浮卡助手

const POPOVER_NAME: String = "HeaderInfoPopover"
const INSPECTOR_W: float = 384.0
const SPLIT_GAP: float = 12.0


static func compute_stage_metrics(vp: Viewport) -> Dictionary:
	var vsz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp)
	var sl: float = float(sm["left"])
	var sr: float = float(sm["right"])
	var off_y: float = MobileViewportHelper.compute_centered_stage_offset(vp, 1280.0, 720.0).y
	var stage_left: float = 20.0
	var stage_w: float = 1240.0
	if vsz.x > 1281.0:
		var pad_x: float = 16.0 if PlatformProfile.is_mobile() else 20.0
		stage_left = maxf(pad_x, sl + 12.0)
		var stage_right: float = vsz.x - maxf(pad_x, sr + 12.0)
		stage_w = clampf(stage_right - stage_left, 1240.0, maxf(1240.0, vsz.x - sl - sr - 24.0))
	var split_w: float = stage_w - INSPECTOR_W - SPLIT_GAP
	var insp_x: float = stage_left + stage_w - INSPECTOR_W
	return {
		"left": roundf(stage_left),
		"top": roundf(off_y),
		"full_w": roundf(stage_w),
		"split_w": roundf(split_w),
		"insp_x": roundf(insp_x),
		"vsz": vsz,
		"safe": sm,
	}


static func apply_stage_layout(lsel: LevelSelectUI, show_insp: bool) -> Dictionary:
	var m: Dictionary = compute_stage_metrics(lsel.get_viewport())
	var left: float = float(m["left"])
	var top: float = float(m["top"])
	var full_w: float = float(m["full_w"])
	var fw: float = float(m["split_w"]) if show_insp else full_w

	lsel.header_panel.position = Vector2(left, top + 10.0)
	lsel.header_panel.size = Vector2(full_w, 56.0)
	var back_x: float = left + full_w - 70.0
	lsel.back_button.position = Vector2(back_x, top + 18.0)
	lsel.back_button.size = Vector2(64.0, 40.0)
	lsel.keybind_button.position = Vector2(back_x - 68.0, top + 18.0)
	lsel.keybind_button.size = Vector2(64.0, 40.0)

	var exp_x: float = full_w - 346.0
	var exp_pill: Control = lsel.header_panel.get_node_or_null("LevelExpPill") as Control
	if exp_pill != null:
		exp_pill.position.x = exp_x
	lsel.layer_label.offset_left = 540.0
	lsel.layer_label.offset_right = exp_x - 6.0

	lsel.inspector_panel.position = Vector2(float(m["insp_x"]), top + 76.0)
	lsel.inspector_panel.size = Vector2(INSPECTOR_W, 628.0)

	lsel.map_frame.position = Vector2(left, top + 76.0)
	lsel.map_frame.size = Vector2(fw, 628.0)
	lsel.map_container.size = Vector2(fw - 16.0, lsel.map_container.size.y)
	lsel.run_dock.size = Vector2(fw - 16.0, lsel.run_dock.size.y)

	MapChromeHelper.build_ending_seal_strip(lsel.map_frame)
	bind_header_pill_taps(lsel)
	return m


static func animate_inspector_open(insp: Control, target_x: float) -> void:
	if insp == null or not is_instance_valid(insp):
		return
	if insp.has_meta("_open_tw"):
		var old: Variant = insp.get_meta("_open_tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		insp.remove_meta("_open_tw")
	if not insp.is_inside_tree():
		insp.position.x = target_x
		insp.modulate.a = 1.0
		return
	insp.position.x = target_x + 14.0
	insp.modulate.a = 0.0
	var tw: Tween = insp.create_tween()
	tw.set_parallel(true)
	tw.tween_property(insp, "position:x", target_x, 0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(insp, "modulate:a", 1.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(insp) and insp.has_meta("_open_tw") and insp.get_meta("_open_tw") == tw:
			insp.remove_meta("_open_tw")
	)
	insp.set_meta("_open_tw", tw)


static func bind_header_pill_taps(lsel: LevelSelectUI) -> void:
	if lsel == null or lsel.header_panel == null:
		return
	for pill_name: String in ["ActDotsPill", "ClockPill", "LevelExpPill"]:
		var pill: Control = lsel.header_panel.get_node_or_null(pill_name) as Control
		if pill != null:
			_bind_tap(lsel, pill)
	var strip: Control = lsel.map_frame.get_node_or_null("EndingSealStrip") as Control
	if strip != null:
		for ch: Node in strip.get_children():
			if ch is Control:
				_bind_tap(lsel, ch as Control)


static func _bind_tap(lsel: LevelSelectUI, ctrl: Control) -> void:
	if bool(ctrl.get_meta("_tap_bound", false)):
		return
	ctrl.set_meta("_tap_bound", true)
	ctrl.gui_input.connect(func(ev: InputEvent) -> void:
		if not is_instance_valid(lsel) or not is_instance_valid(ctrl):
			return
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.device != -1:
				if ctrl.tooltip_text != "":
					Sfx.play("ui_click", 0.04)
					toggle_header_popover(lsel, ctrl, ctrl.tooltip_text)
					ctrl.accept_event()
		elif ev is InputEventScreenTouch:
			var st: InputEventScreenTouch = ev as InputEventScreenTouch
			if st.pressed:
				ctrl.set_meta("_tp_start", st.position)
			elif ctrl.has_meta("_tp_start"):
				var start_p: Vector2 = ctrl.get_meta("_tp_start") as Vector2
				ctrl.remove_meta("_tp_start")
				if st.position.distance_to(start_p) < 12.0 and ctrl.tooltip_text != "":
					Sfx.play("ui_click", 0.04)
					toggle_header_popover(lsel, ctrl, ctrl.tooltip_text)
					ctrl.accept_event()
	)


static func toggle_header_popover(lsel: LevelSelectUI, anchor: Control, text: String) -> void:
	if lsel == null or anchor == null or text.strip_edges() == "":
		return
	var existing: Control = lsel.get_node_or_null(POPOVER_NAME) as Control
	if existing != null:
		var same_anchor: bool = (existing.get_meta("_anchor_name", "") == String(anchor.name))
		close_header_popover(lsel)
		if same_anchor:
			return
	var pop: PanelContainer = PanelContainer.new()
	pop.name = POPOVER_NAME
	pop.z_index = 45
	pop.mouse_filter = Control.MOUSE_FILTER_STOP
	pop.set_meta("_anchor_name", String(anchor.name))
	var sb: StyleBoxFlat = Pvz1UiStyle.make_wood_well(Color(0.16, 0.11, 0.06, 0.98), Color(0.84, 0.66, 0.28, 0.96), 8)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	pop.add_theme_stylebox_override("panel", sb)

	var lbl: Label = Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(260.0, 0.0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.86))
	if PlatformProfile.is_mobile():
		var bf: Font = FontStyles.get_body_font()
		if bf != null: lbl.add_theme_font_override("font", bf)
	pop.add_child(lbl)

	pop.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			close_header_popover(lsel)
			pop.accept_event()
	)
	lsel.add_child(pop)
	var vp: Viewport = lsel.get_viewport()
	var vsz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp)
	var ar: Rect2 = anchor.get_global_rect()
	var est_w: float = maxf(290.0, pop.get_combined_minimum_size().x)
	var px: float = clampf(ar.position.x, float(sm["left"]) + 8.0, vsz.x - float(sm["right"]) - est_w - 8.0)
	var py: float = ar.end.y + 6.0
	pop.position = Vector2(px, py)


static func close_header_popover(lsel: LevelSelectUI) -> bool:
	if lsel == null or not is_instance_valid(lsel):
		return false
	var existing: Node = lsel.get_node_or_null(POPOVER_NAME)
	if existing == null:
		return false
	lsel.remove_child(existing)
	existing.queue_free()
	return true
