extends RefCounted
class_name Pvz1ChoiceModal

## 通用 PvZ1 暖橡木/羊皮纸轻选择弹窗（替代原生 PopupMenu，零 Autoload 静态引用）


static func open(host: Node, title: String, options: Array[Dictionary], on_pick: Callable, modal_name: String = "Pvz1ChoiceModal") -> Control:
	if host == null or options.is_empty():
		return null
	var mount: Node = _resolve_mount(host)
	if mount == null:
		return null
	var old := mount.get_node_or_null(modal_name)
	if old != null:
		old.queue_free()

	var ov := Control.new()
	ov.name = modal_name
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 94

	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("ui_click", 0.04)
			ov.queue_free()
	)
	ov.add_child(dim)

	var mobile := PlatformProfile.is_mobile()
	var row_h := 58.0 if mobile else 50.0
	var win_w := 620.0 if mobile else 580.0
	var win_h := clampf(96.0 + float(options.size()) * (row_h + 10.0) + 28.0, 220.0, 560.0)

	var panel := Panel.new()
	panel.name = "ChoicePanel"
	panel.position = Vector2((1280.0 - win_w) * 0.5, (720.0 - win_h) * 0.5)
	panel.size = Vector2(win_w, win_h)
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	ov.add_child(panel)

	var hdr := Pvz1UiStyle.make_wood_label(title, 20, 22, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	hdr.position = Vector2(20.0, 12.0)
	hdr.size = Vector2(win_w - 84.0, 38.0)
	panel.add_child(hdr)

	Pvz1UiStyle.make_close_button(panel, Vector2(win_w - 56.0, 10.0), func() -> void: ov.queue_free(), 44.0)

	var paper := Panel.new()
	paper.position = Vector2(16.0, 62.0)
	paper.size = Vector2(win_w - 32.0, win_h - 78.0)
	paper.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel())
	panel.add_child(paper)

	var sc := ScrollContainer.new()
	sc.position = Vector2(12.0, 12.0)
	sc.size = Vector2(paper.size.x - 24.0, paper.size.y - 24.0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(sc)
	TouchScrollGestureController.attach(sc)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)

	for i: int in range(options.size()):
		var opt: Dictionary = options[i]
		var lbl_txt := str(opt.get("label", ""))
		var sub_txt := str(opt.get("sub", ""))
		var pick_id: Variant = opt.get("id", i)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0.0, row_h if sub_txt == "" else maxf(row_h + 12.0, 62.0))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = lbl_txt if sub_txt == "" else ("%s\n%s" % [lbl_txt, sub_txt])
		btn.disabled = bool(opt.get("disabled", false))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect(func() -> void:
			Sfx.play("ui_click", 0.04)
			ov.queue_free()
			if on_pick.is_valid():
				on_pick.call(pick_id)
		)
		vb.add_child(btn)

	mount.add_child(ov)
	Pvz1UiStyle.mark_dismissible_modal(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return ov


static func _resolve_mount(host: Node) -> Node:
	if host is Control and (host as Control).size.x >= 1000.0 and (host as Control).size.y >= 600.0:
		return host
	var tree := host.get_tree()
	if tree != null and tree.current_scene != null and is_instance_valid(tree.current_scene):
		return tree.current_scene
	return host
