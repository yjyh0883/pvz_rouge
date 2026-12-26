extends RefCounted
class_name ShopLabModal




static func ensure_shop_buttons(shop_ui: ShopUI) -> void :
	if shop_ui == null or shop_ui.stats_panel == null:
		return
	if shop_ui.items_count_label != null:
		shop_ui.items_count_label.offset_top = 388.0
		shop_ui.items_count_label.offset_bottom = 413.0
		shop_ui.items_count_label.clip_text = true
		shop_ui.items_count_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var bar: = shop_ui.stats_panel.get_node_or_null("ShopLabBar") as HBoxContainer
	if bar == null:
		bar = HBoxContainer.new()
		bar.name = "ShopLabBar"
		bar.position = Vector2(22, 415)
		bar.size = Vector2(272, 35)
		bar.add_theme_constant_override("separation", 8)
		shop_ui.stats_panel.add_child(bar)
	for c in bar.get_children():
		c.queue_free()
	var lab_btn: = Button.new()
	lab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab_btn.text = "双核实验室"
	lab_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 16, 17))
	VisualAssets.apply_small_button_style(lab_btn)
	UiLockIconHelper.tighten_button_margins(lab_btn, 4, 2)
	lab_btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);open(shop_ui))
	bar.add_child(lab_btn)

	var t4_btn: = Button.new()
	t4_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t4_btn.text = "4阶改造"
	t4_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 16, 17))
	VisualAssets.apply_small_button_style(t4_btn)
	UiLockIconHelper.tighten_button_margins(t4_btn, 4, 2)
	t4_btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);Tier4BranchModal.open(shop_ui, RunData, func() -> void : shop_ui.call("_refresh_all")))
	bar.add_child(t4_btn)
	CurseUiHelper.attach_shop_purify_button(shop_ui, bar)


static func open(shop_ui: ShopUI) -> Control:
	if shop_ui == null:
		return null
	var old: = shop_ui.get_node_or_null("ShopLabOverlay")
	if old != null:
		old.queue_free()
	var ov: = Control.new()
	ov.name = "ShopLabOverlay"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 85
	var dim: = ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.8)
	ov.add_child(dim)

	var panel: = Panel.new()
	panel.position = Vector2(180, 96);panel.size = Vector2(920, 528)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.07, 0.98), Color(0.95, 0.5, 0.88, 1.0)))
	ov.add_child(panel)

	var lab_used: = bool(shop_ui.get_meta("lab_used", false))
	var hdr: = _lbl("植物实验室", 20, Color(1.0, 0.88, 0.42))
	hdr.position = Vector2(20, 14);hdr.size = Vector2(760, 36);hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(hdr)

	var close: = Button.new()
	close.position = Vector2(792, 12);close.size = Vector2(110, 36);close.text = "ESC"
	close.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	VisualAssets.apply_stone_button_style(close)
	close.pressed.connect( func() -> void : ov.queue_free())
	panel.add_child(close)
	var inherit_btn := Button.new(); inherit_btn.text = "移栽传功"; inherit_btn.position = Vector2(640, 12); inherit_btn.size = Vector2(140, 36); inherit_btn.disabled = not CardInheritService.has_pair(RunData)
	inherit_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	VisualAssets.apply_small_button_style(inherit_btn)
	panel.add_child(inherit_btn)
	inherit_btn.pressed.connect(func() -> void: CardInheritModal.open(shop_ui, RunData, func(summary: String) -> void: ov.queue_free(); shop_ui.call("_refresh_all"); FeedbackFX.spawn_floating_text(shop_ui, Vector2(640, 120), summary, Color(0.6, 1, 0.7))))

	var sc: = ScrollContainer.new()
	sc.position = Vector2(20, 62);sc.size = Vector2(880, 448)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	var grid: = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14);grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)

	var items: = DuoSynergyService.get_lab_catalog(RunData)
	if items.is_empty():
		var empty_l: = _lbl("所有 %d 组双核共振均已解锁！" % DuoSynergyService.get_all_duos().size(), 18, Color(0.55, 0.96, 0.58))
		empty_l.custom_minimum_size = Vector2(840, 120)
		grid.add_child(empty_l)
	for d in items:
		var did: = str(d["id"]); var price: = int(d["price"]); var elig: = bool(d["eligible"])
		var card: = Panel.new();card.custom_minimum_size = Vector2(424, 148)
		var bd: = Color(1.0, 0.52, 0.88, 1.0) if elig else Color(0.45, 0.36, 0.24, 0.8)
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.2, 0.14, 0.1, 0.96), bd))
		var t_l: = _lbl("%s · [%s]" % [str(d["title"]), str(d["arch_name"])], 16, Color(1.0, 0.92, 0.42))
		t_l.position = Vector2(12, 8);t_l.size = Vector2(400, 26);t_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t_l.clip_text = true;t_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(t_l)
		var desc_l: = _lbl(str(d["stat_label"]), 13, FontStyles.INK_DARK_PRIMARY)
		desc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		FontStyles.reading_scroll(card, desc_l, Vector2(12, 36), Vector2(400, 52))
		var btn: = Button.new()
		btn.position = Vector2(12, 96);btn.size = Vector2(400, 40)
		btn.disabled = lab_used or ( not elig) or ( not RunData.can_afford_gold(price))
		btn.text = "已使用" if lab_used else ("条件不足" if not elig else "解锁 %dG" % price)
		btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
		VisualAssets.apply_cta_button_style(btn)
		btn.pressed.connect( func() -> void :
			if not RunData.spend_gold(price): return
			RunModifierHelper.add_duo(RunData, did)
			RunData.record_buff_acquired("实验室·%s" % str(d["title"]), str(d["stat_label"]), "duo")
			shop_ui.set_meta("lab_used", true)
			FeedbackFX.spawn_buff_banner(shop_ui, "双核合成：%s" % str(d["title"]), str(d["stat_label"]), Color(1.0, 0.46, 0.88), VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
			Sfx.play("shop_buy", 0.05)
			ov.queue_free()
			shop_ui.call("_refresh_all")
		)
		card.add_child(btn)
		grid.add_child(card)
	shop_ui.add_child(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return ov


static func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l: = Label.new();l.text = txt;l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(l)
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, 18, maxi(22, sz + 4)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.92))
	l.add_theme_constant_override("outline_size", 2)
	return l
