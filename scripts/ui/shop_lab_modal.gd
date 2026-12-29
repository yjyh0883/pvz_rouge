extends RefCounted
class_name ShopLabModal


static func ensure_shop_buttons(_shop_ui: ShopUI) -> void:
	pass


static func open(host: Control, on_done: Callable = Callable(), free_camp_mode: bool = false) -> Control:
	if host == null:
		return null
	var old := host.get_node_or_null("ShopLabOverlay")
	if old != null:
		old.queue_free()
	var ov := Control.new()
	ov.name = "ShopLabOverlay"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 85

	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.78)
	ov.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(180, 96); panel.size = Vector2(920, 528)
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	ov.add_child(panel)

	var lab_used := (not free_camp_mode) and bool(host.get_meta("lab_used", false))
	var hdr := Pvz1UiStyle.make_wood_label("双核共振实验" if free_camp_mode else "植物实验室", 22, 24, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	hdr.position = Vector2(22, 14); hdr.size = Vector2(640, 38)
	panel.add_child(hdr)

	if not free_camp_mode:
		var inherit_btn := Button.new()
		inherit_btn.text = "移栽传功"
		inherit_btn.position = Vector2(704, 12); inherit_btn.size = Vector2(148, 42)
		inherit_btn.disabled = not CardInheritService.has_pair(RunData)
		inherit_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
		VisualAssets.apply_small_button_style(inherit_btn)
		inherit_btn.pressed.connect(func() -> void:
			CardInheritModal.open(host, RunData, func(summary: String) -> void:
				ov.queue_free()
				if host.has_method("_refresh_all"): host.call("_refresh_all")
				FeedbackFX.spawn_floating_text(host, Vector2(640, 120), summary, Color(0.6, 1, 0.7))
			)
		)
		panel.add_child(inherit_btn)

	Pvz1UiStyle.make_close_button(panel, Vector2(864, 10), func() -> void: ov.queue_free(), 44.0)

	var sc := ScrollContainer.new()
	sc.position = Vector2(20, 66); sc.size = Vector2(880, 444)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	TouchScrollGestureController.attach(sc)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14); grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)

	var items: Array[Dictionary] = DuoSynergyService.get_lab_catalog(RunData)
	if free_camp_mode:
		items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return bool(a.get("eligible", false)) and not bool(b.get("eligible", false)))
	if items.is_empty():
		var empty_l := Pvz1UiStyle.make_wood_label("所有 %d 组双核共振均已解锁！" % DuoSynergyService.get_all_duos().size(), 18, 20, Color(0.62, 0.96, 0.62), true, true, HORIZONTAL_ALIGNMENT_CENTER)
		empty_l.custom_minimum_size = Vector2(840, 120)
		grid.add_child(empty_l)
	for d: Dictionary in items:
		var did := str(d["id"]); var price := 0 if free_camp_mode else int(d["price"]); var elig := bool(d["eligible"])
		var card := Panel.new(); card.custom_minimum_size = Vector2(424, 152)
		var bd := Color(0.28, 0.64, 0.24, 1.0) if elig else Pvz1UiStyle.CARD_RIM
		card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(bd, 0, 0, Color(0.96, 0.91, 0.79, 0.99)))

		var t_l := Pvz1UiStyle.make_ink_label("%s · %s" % [str(d["title"]), str(d["arch_name"])], 16, 18, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_LEFT)
		t_l.position = Vector2(14, 10); t_l.size = Vector2(396, 28)
		t_l.clip_text = true; t_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(t_l)

		var desc_l := Pvz1UiStyle.make_ink_label(str(d["stat_label"]), 14, 18, Pvz1UiStyle.INK_MUTED, false, true, HORIZONTAL_ALIGNMENT_LEFT)
		FontStyles.reading_scroll(card, desc_l, Vector2(14, 40), Vector2(396, 54))

		var btn := Button.new()
		btn.position = Vector2(14, 98); btn.size = Vector2(396, 42)
		btn.disabled = lab_used or (not elig) or ((not free_camp_mode) and (not RunData.can_afford_gold(price)))
		btn.text = "已使用" if lab_used else ("条件不足" if not elig else ("免费合成" if free_camp_mode else "解锁 %dG" % price))
		btn.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
		VisualAssets.apply_cta_button_style(btn)
		btn.pressed.connect(func() -> void:
			if not free_camp_mode and not RunData.spend_gold(price): return
			RunModifierHelper.add_duo(RunData, did)
			RunData.record_buff_acquired("实验室·%s" % str(d["title"]), str(d["stat_label"]), "duo")
			if free_camp_mode:
				RunModifierHelper.set_mod(RunData, "camp_duo_act", maxi(1, RunData.current_act))
			else:
				host.set_meta("lab_used", true)
			FeedbackFX.spawn_buff_banner(host, "双核合成：%s" % str(d["title"]), str(d["stat_label"]), Color(1.0, 0.46, 0.88), VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
			Sfx.play("shop_buy", 0.05)
			ov.queue_free()
			if on_done.is_valid(): on_done.call("双核合成：【%s】\n%s" % [str(d["title"]), str(d["stat_label"])])
			elif host.has_method("_refresh_all"): host.call("_refresh_all")
		)
		card.add_child(btn)
		grid.add_child(card)
	host.add_child(ov)
	Pvz1UiStyle.mark_dismissible_modal(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return ov
