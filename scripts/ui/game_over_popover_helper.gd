extends RefCounted
class_name GameOverPopoverHelper

## 终局结算详情轻气泡与「放弃旅行机会」确认弹窗（零 Autoload 静态引用，兼容暂停态）


static func show_popover(host: Control, anchor_global: Vector2, title: String, subtitle: String, body: String, accent: Color = Color(1.0, 0.86, 0.36)) -> Control:
	if host == null or not is_instance_valid(host):
		return null
	var old: Node = host.get_node_or_null("GameOverPopover")
	if old != null and is_instance_valid(old):
		old.queue_free()

	var root := Control.new()
	root.name = "GameOverPopover"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 40
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	Pvz1UiStyle.mark_dismissible_modal(root)

	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			catcher.accept_event()
			root.queue_free()
	)
	root.add_child(catcher)

	var card := PanelContainer.new()
	card.name = "PopoverCard"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.10, 0.06, 0.96)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14; sb.content_margin_right = 14
	sb.content_margin_top = 10; sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.55); sb.shadow_size = 10
	card.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(260, 0)
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.custom_minimum_size = Vector2(280, 0)
	FontStyles.apply_title(t_lbl)
	t_lbl.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 22))
	t_lbl.add_theme_color_override("font_color", accent.lightened(0.18))
	t_lbl.add_theme_constant_override("outline_size", 2)
	vb.add_child(t_lbl)

	if subtitle != "":
		var s_lbl := Label.new()
		s_lbl.text = subtitle
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s_lbl.custom_minimum_size = Vector2(280, 0)
		FontStyles.apply_body(s_lbl)
		s_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
		s_lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
		vb.add_child(s_lbl)

	if body != "":
		var b_lbl := Label.new()
		b_lbl.text = body
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b_lbl.custom_minimum_size = Vector2(300, 0)
		FontStyles.apply_body(b_lbl)
		b_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
		b_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
		vb.add_child(b_lbl)

	root.add_child(card)
	host.add_child(root)

	card.reset_size()
	var vp: Viewport = host.get_viewport()
	var vsz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp)
	var min_x: float = float(sm["left"]) + 12.0
	var max_x: float = vsz.x - float(sm["right"]) - 12.0
	var min_y: float = float(sm["top"]) + 12.0
	var max_y: float = vsz.y - float(sm["bottom"]) - 12.0
	var csz: Vector2 = card.get_combined_minimum_size()
	csz.x = maxf(csz.x, 308.0); csz.y = maxf(csz.y, 76.0)
	card.size = csz
	var local_a: Vector2 = anchor_global - host.global_position
	var px: float = clampf(local_a.x - csz.x * 0.5, min_x, maxf(min_x, max_x - csz.x))
	var py: float = local_a.y - csz.y - 16.0
	if py < min_y:
		py = clampf(local_a.y + 24.0, min_y, maxf(min_y, max_y - csz.y))
	card.position = Vector2(px, py)
	return root


static func open_leave_travel_confirm(host: Control, on_confirm: Callable) -> Control:
	if host == null or not is_instance_valid(host):
		return null
	var old: Node = host.get_node_or_null("LeaveTravelConfirmModal")
	if old != null and is_instance_valid(old):
		old.queue_free()

	var ov := Control.new()
	ov.name = "LeaveTravelConfirmModal"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 80
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	Pvz1UiStyle.mark_dismissible_modal(ov)

	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.01, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			dim.accept_event()
			ov.queue_free()
	)
	ov.add_child(dim)

	var win_w: float = 520.0
	var win_h: float = 258.0
	var board := Panel.new()
	board.name = "ConfirmBoard"
	board.position = Vector2((1280.0 - win_w) * 0.5, (720.0 - win_h) * 0.5)
	board.size = Vector2(win_w, win_h)
	board.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Pvz1UiStyle.WOOD_BG, Color(0.95, 0.72, 0.24), 10))
	ov.add_child(board)

	var title := Pvz1UiStyle.make_wood_label("放弃本次旅行机会？", 22, 24, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	title.position = Vector2(20, 16); title.size = Vector2(win_w - 40, 38)
	board.add_child(title)

	var paper := Panel.new()
	paper.position = Vector2(22, 66); paper.size = Vector2(win_w - 44, 96)
	paper.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel())
	board.add_child(paper)

	var body := Pvz1UiStyle.make_ink_label("离开后将无法使用当前阵容继续旅行。", 16, 19, Pvz1UiStyle.INK_DARK, false, true, HORIZONTAL_ALIGNMENT_CENTER)
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.offset_left = 14; body.offset_right = -14
	paper.add_child(body)

	var cancel_btn := Button.new()
	cancel_btn.name = "CancelLeaveBtn"
	cancel_btn.text = "取消"
	cancel_btn.position = Vector2(54, 180); cancel_btn.size = Vector2(190, 56)
	cancel_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19, 22))
	VisualAssets.apply_stone_button_style(cancel_btn)
	cancel_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		ov.queue_free()
	)
	board.add_child(cancel_btn)

	var ok_btn := Button.new()
	ok_btn.name = "ConfirmLeaveBtn"
	ok_btn.text = "确认离开"
	ok_btn.position = Vector2(276, 180); ok_btn.size = Vector2(190, 56)
	ok_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	ok_btn.focus_mode = Control.FOCUS_NONE
	ok_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19, 22))
	AlmanacBookHelper.apply_danger_button_style(ok_btn)
	ok_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		ov.queue_free()
		if on_confirm.is_valid():
			on_confirm.call()
	)
	board.add_child(ok_btn)

	host.add_child(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return ov


static func collect_relic_entries(snap: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = loop.root.get_node_or_null("DataRegistry") if loop != null else null
	for rv: Variant in (snap.get("boss_relics", []) as Array):
		var r: Dictionary = TowerActConfig.get_boss_relic(str(rv))
		if not r.is_empty():
			out.append({"title": str(r.get("name", rv)), "tag": "首领圣物", "desc": str(r.get("desc", "")), "icon": str(r.get("icon_path", "")), "col": r.get("accent", Color(1.0, 0.84, 0.28)) as Color, "qty": 1})
	var counts: Dictionary = {}; var order: Array[String] = []
	for iv: Variant in (snap.get("owned_items", []) as Array):
		var iid: String = str(iv)
		if not counts.has(iid): order.append(iid)
		counts[iid] = int(counts.get(iid, 0)) + 1
	var end_list: Array[Dictionary] = []; var item_list: Array[Dictionary] = []; var curse_list: Array[Dictionary] = []
	for iid: String in order:
		var it: ItemData = dr.call("get_item", iid) as ItemData if dr != null else null
		if it == null: continue
		var qty: int = int(counts[iid]); var is_c: bool = PowerCurseItemEffects.is_curse_item(it); var is_e: bool = EndingRouteService.is_ending_item(it)
		var col: Color = Color(0.76, 0.30, 0.96) if is_c else (Color(1.0, 0.84, 0.28) if it.rarity == "legend" else (Color(0.95, 0.72, 0.25) if it.rarity == "epic" else (Color(0.45, 0.82, 1.0) if it.rarity == "rare" else Color(0.55, 0.90, 0.55))))
		var d := {"title": it.item_name, "tag": "诅咒" if is_c else ("结局印记" if is_e else "饰品"), "desc": it.description, "icon": it.icon_path if it.icon_path != "" else "res://assets/ui/icon_gift.png", "col": col, "qty": qty}
		if is_e: end_list.append(d)
		elif is_c: curse_list.append(d)
		else: item_list.append(d)
	out.append_array(end_list); out.append_array(item_list); out.append_array(curse_list)
	return out


static func make_relic_icon_btn(root: Control, e: Dictionary) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(48.0, 48.0)
	btn.focus_mode = Control.FOCUS_NONE; btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var col: Color = e["col"] as Color
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.09, 0.06, 0.84); sb.border_color = Color(col.r, col.g, col.b, 0.88)
	sb.set_border_width_all(2); sb.set_corner_radius_all(8)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate() as StyleBoxFlat; sb_h.bg_color = Color(0.24, 0.18, 0.10, 0.96)
	btn.add_theme_stylebox_override("hover", sb_h); btn.add_theme_stylebox_override("pressed", sb_h)
	var ico := TextureRect.new()
	ico.position = Vector2(3.0, 3.0); ico.size = Vector2(42.0, 42.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_texture(str(e["icon"]))
	btn.add_child(ico)
	var qty: int = int(e.get("qty", 1))
	if qty > 1:
		var q := Label.new(); q.text = "×%d" % qty
		q.position = Vector2(18.0, 28.0); q.size = Vector2(28.0, 18.0)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		q.add_theme_font_size_override("font_size", 12); q.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
		q.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02)); q.add_theme_constant_override("outline_size", 2)
		btn.add_child(q)
	btn.pressed.connect(func() -> void:
		var ttl: String = str(e["title"]) + ((" ×%d" % qty) if qty > 1 else "")
		show_popover(root, btn.global_position + Vector2(24.0, 0.0), ttl, str(e["tag"]), str(e["desc"]), col)
	)
	return btn
