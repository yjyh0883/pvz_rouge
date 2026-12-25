extends RefCounted
class_name Tier4BranchModal




static func open(parent: Control, rd: Node, on_changed: Callable) -> Control:
	if parent == null or rd == null:
		return null
	var old: = parent.get_node_or_null("Tier4BranchOverlay")
	if old != null:
		old.queue_free()
	var ov: = Control.new()
	ov.name = "Tier4BranchOverlay"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 86
	var dim: = ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.8);ov.add_child(dim)

	var panel: = Panel.new();panel.position = Vector2(180, 108);panel.size = Vector2(920, 504)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.07, 0.98), Color(1.0, 0.82, 0.24, 1.0)))
	ov.add_child(panel)

	var hdr: = _lbl("4 阶改造", 20, Color(1.0, 0.92, 0.4))
	hdr.position = Vector2(20, 14);hdr.size = Vector2(760, 36);hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(hdr)
	var close: = Button.new();close.position = Vector2(792, 12);close.size = Vector2(110, 36);close.text = "关闭"
	VisualAssets.apply_stone_button_style(close);close.pressed.connect( func() -> void : ov.queue_free())
	panel.add_child(close)

	var vb: = VBoxContainer.new();vb.position = Vector2(20, 62);vb.size = Vector2(880, 424)
	vb.add_theme_constant_override("separation", 10);panel.add_child(vb)

	var deck: Array = rd.get("deck") as Array if rd.get("deck") is Array else []
	var owned_t4: Dictionary = {}
	for sv in deck:
		var ns: = PlantGrowthService.normalize_slot(sv as Dictionary)
		if int(ns["star"]) >= 4:
			owned_t4[str(ns["plant_id"])] = true

	for pid in Tier4BranchService.get_supported_ids():
		var pd: = DataRegistry.get_plant(pid)
		var pname: = pd.plant_name if pd else pid
		var unlocked: = owned_t4.has(pid)
		var cur_b: = Tier4BranchService.get_branch(rd, pid)
		var a_info: = Tier4BranchService.get_branch_info(pid, "a")
		var b_info: = Tier4BranchService.get_branch_info(pid, "b")

		var row_p: = Panel.new();row_p.custom_minimum_size = Vector2(880, 96)
		row_p.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.2, 0.14, 0.09, 0.95), Color(0.75, 0.6, 0.25) if unlocked else Color(0.35, 0.28, 0.2, 0.7)))
		var title: = _lbl(pname, 16, Color(1.0, 0.9, 0.36) if unlocked else Color(0.65, 0.62, 0.56))
		title.position = Vector2(14, 8);title.size = Vector2(140, 80);title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_p.add_child(title)
		if not unlocked:
			row_p.tooltip_text = "需 4 阶解锁"
			UiLockIconHelper.set_node_lock_icon(row_p, true, Vector2(130, 39), 18.0)

		var btn_a: = _make_branch_btn(a_info, cur_b == "a", unlocked, Vector2(166, 10))
		btn_a.pressed.connect( func() -> void :
			Tier4BranchService.set_branch(rd, pid, "a");Sfx.play("ui_click", 0.04)
			ov.queue_free();open(parent, rd, on_changed)
			if on_changed.is_valid(): on_changed.call()
		)
		row_p.add_child(btn_a)

		var btn_b: = _make_branch_btn(b_info, cur_b == "b", unlocked, Vector2(522, 10))
		btn_b.pressed.connect( func() -> void :
			Tier4BranchService.set_branch(rd, pid, "b");Sfx.play("ui_click", 0.04)
			ov.queue_free();open(parent, rd, on_changed)
			if on_changed.is_valid(): on_changed.call()
		)
		row_p.add_child(btn_b)
		vb.add_child(row_p)

	parent.add_child(ov)
	return ov


static func _make_branch_btn(info: Dictionary, active: bool, unlocked: bool, pos: Vector2) -> Button:
	var b: = Button.new();b.position = pos;b.size = Vector2(342, 76);b.disabled = not unlocked
	b.text = "%s%s\n%s" % ["✓ " if active else "", str(info.get("title", "")), str(info.get("desc", ""))]
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;b.add_theme_font_size_override("font_size", FontStyles.sz(12, 14, 17))
	if active and unlocked: VisualAssets.apply_cta_button_style(b)
	else: VisualAssets.apply_stone_button_style(b)
	return b


static func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l: = Label.new();l.text = txt;l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz);l.add_theme_color_override("font_color", col)
	return l
