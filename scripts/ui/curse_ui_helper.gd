extends RefCounted
class_name CurseUiHelper




static func attach_shop_purify_button(shop_ui: ShopUI, bar: HBoxContainer) -> void :
	if shop_ui == null or bar == null:
		return
	var curses: = BossCurseService.get_owned_curses(RunData)
	if curses.is_empty():
		return
	var allow: = BossCurseService.can_shop_purify(RunData)
	var btn: = Button.new()
	btn.name = "PurifyCurseBtn"
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.text = "净化 %dG" % BossCurseService.SHOP_PURIFY_COST
	btn.disabled = ( not allow) or not RunData.can_afford_gold(BossCurseService.SHOP_PURIFY_COST)
	btn.tooltip_text = "噩梦难度仅可在休整营地净化" if not allow else "移除 1 道已持有诅咒"
	btn.add_theme_font_size_override("font_size", FontStyles.sz(11, 14, 16))
	VisualAssets.apply_small_button_style(btn)
	btn.modulate = Color(0.92, 0.72, 1.0)
	btn.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.04)
		open_purify_modal(shop_ui, true, func() -> void : shop_ui.call("_refresh_all"))
	)
	bar.add_child(btn)


static func open_purify_modal(host: Node, pay_gold: bool, on_done: Callable) -> Control:
	if host == null:
		return null
	var curses: = BossCurseService.get_owned_curses(RunData)
	if curses.is_empty():
		return null
	var old: = host.get_node_or_null("PurifyCurseModal")
	if old != null:
		old.queue_free()
	var ov: = Control.new()
	ov.name = "PurifyCurseModal"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 90
	var dim: = ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.04, 0.8)
	ov.add_child(dim)
	var panel: = Panel.new()
	panel.position = Vector2(360, 170);panel.size = Vector2(560, 380)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.09, 0.18, 0.98), Color(0.72, 0.28, 0.96, 1.0)))
	ov.add_child(panel)
	var title: = Label.new()
	title.position = Vector2(20, 14);title.size = Vector2(400, 34)
	title.text = "净化诅咒"
	FontStyles.apply_title(title)
	title.add_theme_font_size_override("font_size", FontStyles.sz(22, 24, 28))
	title.add_theme_color_override("font_color", Color(0.92, 0.72, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.10, 0.95))
	title.add_theme_constant_override("outline_size", 3)
	panel.add_child(title)
	var close: = Button.new()
	close.position = Vector2(444, 12);close.size = Vector2(96, 34);close.text = "取消"
	close.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	VisualAssets.apply_stone_button_style(close)
	close.pressed.connect( func() -> void : ov.queue_free())
	panel.add_child(close)
	var vb: = VBoxContainer.new()
	vb.position = Vector2(20, 62);vb.size = Vector2(520, 298)
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	for cid in curses:
		var it: = DataRegistry.get_item(cid)
		if it == null:
			continue
		var b: = Button.new()
		b.custom_minimum_size = Vector2(520, 48)
		b.text = it.item_name
		b.tooltip_text = it.description
		b.icon = VisualAssets.get_texture(it.icon_path)
		b.expand_icon = true
		b.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 22))
		VisualAssets.apply_stone_button_style(b)
		b.pressed.connect( func() -> void :
			if pay_gold and not RunData.spend_gold(BossCurseService.SHOP_PURIFY_COST):
				Sfx.play("ui_error", 0.03)
				return
			BossCurseService.purify_curse(RunData, cid)
			FeedbackFX.spawn_buff_banner(host, "净化诅咒", it.item_name, Color(0.76, 0.96, 0.78), VisualAssets.get_texture(it.icon_path))
			Sfx.play("shop_buy", 0.04)
			ov.queue_free()
			if on_done.is_valid():
				on_done.call()
		)
		vb.add_child(b)
	host.add_child(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return ov


static func apply_black_market_pact(rd: Node, rng: RandomNumberGenerator) -> String:
	return BossCurseService.apply_black_market_pact(rd, rng)


static func attach_boss_curse_strip(card: Panel, rd: Node) -> void :
	var info: = BossCurseService.get_last_boss_curse_banner(rd)
	if info.is_empty():
		return
	BossCurseService.clear_last_boss_curse_banner(rd)
	var cid: = str(info.get("curse_id", ""))
	var is_ov: = bool(info.get("overflow_hp", false))
	if cid == "" and not is_ov:
		return
	var row: = Panel.new()
	row.position = Vector2(110, 230);row.size = Vector2(500, 42)
	row.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.2, 0.08, 0.24, 0.96), Color(0.76, 0.26, 0.96, 1.0)))
	var bvid: = str(info.get("boss_variant_id", ""))
	var bp: = BossRosterCatalog.get_boss_portrait_path(bvid)
	if bp != "":
		var bi: = TextureRect.new();bi.position = Vector2(8, 5);bi.size = Vector2(32, 32)
		bi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;bi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bi.texture = VisualAssets.get_texture(bp);row.add_child(bi)
	var lbl: = Label.new();lbl.position = Vector2(48, 8);lbl.size = Vector2(396, 26)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	lbl.add_theme_color_override("font_color", Color(0.94, 0.72, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.10, 0.92))
	lbl.add_theme_constant_override("outline_size", 2)
	if is_ov:
		lbl.text = "临终诅咒 · 敌血+10%"
		row.tooltip_text = "全部诅咒已持有，转化为下一幕敌人生命 +10%"
	else:
		var it: = DataRegistry.get_item(cid)
		if it != null:
			lbl.text = "临终诅咒 · %s" % it.item_name
			row.tooltip_text = it.description
			var ci: = TextureRect.new();ci.position = Vector2(456, 5);ci.size = Vector2(32, 32)
			ci.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ci.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ci.texture = VisualAssets.get_texture(it.icon_path);row.add_child(ci)
	row.add_child(lbl)
	card.add_child(row)
