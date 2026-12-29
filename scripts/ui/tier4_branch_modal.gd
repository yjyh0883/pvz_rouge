extends RefCounted
class_name Tier4BranchModal


static func open(parent: Control, rd: Node, on_changed: Callable) -> Control:
	if parent == null or rd == null:
		return null
	var old := parent.get_node_or_null("Tier4BranchOverlay")
	if old != null:
		old.queue_free()
	var ov := Control.new()
	ov.name = "Tier4BranchOverlay"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 86

	var dim := ColorRect.new(); dim.name = "DimOverlay"; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.78); ov.add_child(dim)

	var panel := Panel.new(); panel.position = Vector2(180, 108); panel.size = Vector2(920, 504)
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	ov.add_child(panel)

	var hdr := Pvz1UiStyle.make_wood_label("4 阶改造", 22, 24, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	hdr.position = Vector2(22, 14); hdr.size = Vector2(760, 38)
	panel.add_child(hdr)
	Pvz1UiStyle.make_close_button(panel, Vector2(864, 10), func() -> void: ov.queue_free(), 44.0)

	var sc := ScrollContainer.new(); sc.position = Vector2(20, 66); sc.size = Vector2(880, 420)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; panel.add_child(sc); TouchScrollGestureController.attach(sc)
	var vb := VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10); sc.add_child(vb)

	var deck: Array = rd.get("deck") as Array if rd.get("deck") is Array else []
	var owned_t4: Dictionary = {}
	for sv in deck:
		var ns := PlantGrowthService.normalize_slot(sv as Dictionary)
		if int(ns["star"]) >= 4:
			owned_t4[str(ns["plant_id"])] = true

	for pid: String in Tier4BranchService.get_supported_ids():
		var pd := DataRegistry.get_plant(pid)
		var pname := pd.plant_name if pd else pid
		var unlocked := owned_t4.has(pid)
		var cur_b := Tier4BranchService.get_branch(rd, pid)
		var a_info := Tier4BranchService.get_branch_info(pid, "a")
		var b_info := Tier4BranchService.get_branch_info(pid, "b")

		var row_p := Panel.new(); row_p.custom_minimum_size = Vector2(868, 104)
		row_p.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(Pvz1UiStyle.WOOD_RIM if unlocked else Pvz1UiStyle.CARD_RIM, 0, 0, Color(0.96, 0.91, 0.79, 0.99) if unlocked else Color(0.89, 0.84, 0.73, 0.96)))
		var title := Pvz1UiStyle.make_ink_label(pname, 16, 18, Pvz1UiStyle.INK_DARK if unlocked else Pvz1UiStyle.INK_MUTED, true, true, HORIZONTAL_ALIGNMENT_CENTER)
		title.position = Vector2(12, 10); title.size = Vector2(142, 84)
		row_p.add_child(title)
		if not unlocked:
			row_p.tooltip_text = "需 4 阶解锁"
			UiLockIconHelper.set_node_lock_icon(row_p, true, Vector2(130, 43), 18.0)

		var btn_a := _make_branch_btn(a_info, cur_b == "a", unlocked, Vector2(166, 10))
		btn_a.pressed.connect(func() -> void:
			Tier4BranchService.set_branch(rd, pid, "a"); Sfx.play("ui_click", 0.04)
			ov.queue_free(); open(parent, rd, on_changed)
			if on_changed.is_valid(): on_changed.call()
		)
		row_p.add_child(btn_a)

		var btn_b := _make_branch_btn(b_info, cur_b == "b", unlocked, Vector2(516, 10))
		btn_b.pressed.connect(func() -> void:
			Tier4BranchService.set_branch(rd, pid, "b"); Sfx.play("ui_click", 0.04)
			ov.queue_free(); open(parent, rd, on_changed)
			if on_changed.is_valid(): on_changed.call()
		)
		row_p.add_child(btn_b)
		vb.add_child(row_p)

	parent.add_child(ov)
	Pvz1UiStyle.mark_dismissible_modal(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return ov


static func _make_branch_btn(info: Dictionary, active: bool, unlocked: bool, pos: Vector2) -> Button:
	var b := Button.new(); b.position = pos; b.size = Vector2(342, 84); b.disabled = not unlocked
	b.text = "%s%s\n%s" % ["✓ " if active else "", str(info.get("title", "")), str(info.get("desc", ""))]
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	if active and unlocked:
		VisualAssets.apply_cta_button_style(b)
	else:
		VisualAssets.apply_stone_button_style(b)
	return b
