extends RefCounted
class_name CurseUiHelper


static func open_purify_modal(host: Node, pay_gold: bool, on_done: Callable) -> Control:
	if host == null:
		return null
	var curses := BossCurseService.get_owned_curses(RunData)
	if curses.is_empty():
		return null
	var old := host.get_node_or_null("PurifyCurseModal")
	if old != null:
		old.queue_free()
	var ov := Control.new()
	ov.name = "PurifyCurseModal"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 90

	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.04, 0.78)
	ov.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(360, 160); panel.size = Vector2(560, 400)
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Pvz1UiStyle.WOOD_BG, Color(0.76, 0.36, 0.92, 1.0)))
	ov.add_child(panel)

	var title := Pvz1UiStyle.make_wood_label("净化诅咒", 22, 24, Color(0.95, 0.80, 1.0), true, false, HORIZONTAL_ALIGNMENT_LEFT)
	title.position = Vector2(22, 14); title.size = Vector2(440, 38)
	panel.add_child(title)

	Pvz1UiStyle.make_close_button(panel, Vector2(504, 10), func() -> void: ov.queue_free(), 44.0)

	var paper := Panel.new()
	paper.position = Vector2(18, 64); paper.size = Vector2(524, 318)
	paper.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel())
	panel.add_child(paper)

	var sc := ScrollContainer.new()
	sc.position = Vector2(12, 12); sc.size = Vector2(500, 294)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(sc)
	TouchScrollGestureController.attach(sc)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)

	for cid: String in curses:
		var it := DataRegistry.get_item(cid)
		if it == null:
			continue
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = ("%s  （%dG）" % [it.item_name, BossCurseService.SHOP_PURIFY_COST]) if pay_gold else it.item_name
		b.tooltip_text = ""
		b.icon = VisualAssets.get_texture(it.icon_path)
		b.expand_icon = true
		b.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 22))
		VisualAssets.apply_stone_button_style(b)
		b.disabled = pay_gold and not RunData.can_afford_gold(BossCurseService.SHOP_PURIFY_COST)
		b.pressed.connect(func() -> void:
			if pay_gold:
				if not BossCurseService.can_shop_purify(RunData) or not RunData.spend_gold(BossCurseService.SHOP_PURIFY_COST):
					Sfx.play("ui_error", 0.03)
					return
			if BossCurseService.purify_curse(RunData, cid).is_empty():
				if pay_gold:
					RunData.add_gold(BossCurseService.SHOP_PURIFY_COST)
				return
			if cid == "curse_tax_collector" and host.has_method("_refresh_all"):
				BossCurseShopPanel._reprice(host, RunData)
			FeedbackFX.spawn_buff_banner(host, "净化诅咒", it.item_name, Color(0.76, 0.96, 0.78), VisualAssets.get_texture(it.icon_path))
			Sfx.play("shop_buy", 0.04)
			ov.queue_free()
			if on_done.is_valid():
				on_done.call()
		)
		vb.add_child(b)
	host.add_child(ov)
	Pvz1UiStyle.mark_dismissible_modal(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return ov


static func apply_black_market_pact(rd: Node, rng: RandomNumberGenerator) -> String:
	return BossCurseService.apply_black_market_pact(rd, rng)


static func attach_boss_curse_strip(card: Panel, rd: Node) -> void:
	var info := BossCurseService.get_last_boss_curse_banner(rd)
	if info.is_empty():
		return
	BossCurseService.clear_last_boss_curse_banner(rd)
	var cid := str(info.get("curse_id", ""))
	var is_ov := bool(info.get("overflow_hp", false))
	if cid == "" and not is_ov:
		return
	var row := Panel.new()
	row.position = Vector2(110, 230); row.size = Vector2(500, 42)
	row.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Color(0.28, 0.14, 0.30, 0.96), Color(0.82, 0.42, 0.96, 1.0), 8))
	var bvid := str(info.get("boss_variant_id", ""))
	var bp := BossRosterCatalog.get_boss_portrait_path(bvid)
	if bp != "":
		var bi := TextureRect.new(); bi.position = Vector2(8, 5); bi.size = Vector2(32, 32)
		bi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bi.texture = VisualAssets.get_texture(bp); row.add_child(bi)
	var lbl := Pvz1UiStyle.make_wood_label("", 14, 18, Color(0.96, 0.80, 1.0), true, false, HORIZONTAL_ALIGNMENT_LEFT)
	lbl.position = Vector2(48, 8); lbl.size = Vector2(396, 26)
	if is_ov:
		lbl.text = "临终诅咒 · 敌血+10%"
		row.tooltip_text = "全部诅咒已持有，转化为下一幕敌人生命 +10%"
	else:
		var it := DataRegistry.get_item(cid)
		if it != null:
			lbl.text = "临终诅咒 · %s" % it.item_name
			row.tooltip_text = it.description
			var ci := TextureRect.new(); ci.position = Vector2(456, 5); ci.size = Vector2(32, 32)
			ci.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ci.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ci.texture = VisualAssets.get_texture(it.icon_path); row.add_child(ci)
	row.add_child(lbl)
	card.add_child(row)
