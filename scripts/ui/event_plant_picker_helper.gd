extends RefCounted
class_name EventPlantPickerHelper




static func has_non_max_plant(deck: Array) -> bool:
	for s_v in deck:
		if int((s_v as Dictionary).get("star", 1)) < PlantGrowthService.MAX_TIER:
			return true
	return false


static func get_min_pod_upgrade_cost(deck: Array) -> int:
	var best: = 99999
	for s_v in deck:
		var t: = int((s_v as Dictionary).get("star", 1))
		if t < PlantGrowthService.MAX_TIER:
			best = mini(best, PlantGrowthService.get_pod_upgrade_cost(t, str((s_v as Dictionary).get("plant_id", ""))))
	return best if best < 99999 else 40


static func show_plant_picker(host: Control, title_txt: String, mode: String, amount: int, on_pick_slot: Callable, on_cancel: Callable, tiered_cost: bool = false, rarity_exp_bonus: bool = false) -> void :
	for c in host.get_children():
		c.queue_free()
	var hdr: = Label.new()
	hdr.position = Vector2(10, 6);hdr.size = Vector2(580, 32)
	hdr.text = title_txt
	hdr.add_theme_font_size_override("font_size", FontStyles.sz(18, 19, 21))
	hdr.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	host.add_child(hdr)

	var back: = Button.new()
	back.position = Vector2(616, 4);back.size = Vector2(114, 34)
	back.text = "← 返回"
	back.add_theme_font_size_override("font_size", FontStyles.sz(14, 15, 17))
	VisualAssets.apply_stone_button_style(back)
	back.pressed.connect( func() -> void : RunTelemetryService.choose(RunData, "event_plant", "cancel");on_cancel.call())
	host.add_child(back)

	var sc: = ScrollContainer.new()
	sc.position = Vector2(6, 44);sc.size = Vector2(728, 354)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	host.add_child(sc)

	var grid: = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)

	var telemetry_options: Array[Dictionary] = []
	var need_non_max: = mode in ["grant_plant_exp_pick", "upgrade_plant_tier_pick"]
	var pod_cap: = ProgressionGateService.get_pod_tier_cap(RunData) if mode == "upgrade_plant_tier_pick" else PlantGrowthService.MAX_TIER
	for i in range(RunData.deck.size()):
		var slot: = PlantGrowthService.normalize_slot(RunData.deck[i] as Dictionary)
		var pid: = str(slot["plant_id"])
		var tier: = int(slot["star"])
		var exp: = int(slot["exp"])
		var pd: = DataRegistry.get_plant(pid)
		var pname: = pd.plant_name if pd else pid
		var is_max: = tier >= PlantGrowthService.MAX_TIER
		var is_capped: = ( not is_max) and mode == "upgrade_plant_tier_pick" and tier >= pod_cap
		var tier_cost: = PlantGrowthService.get_pod_upgrade_cost(tier, pid) if (tiered_cost and mode == "upgrade_plant_tier_pick" and not is_max and not is_capped) else 0
		var cant_afford: = tier_cost > 0 and not RunData.can_afford_gold(tier_cost)

		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(232, 104 if PlatformProfile.is_mobile() else 86);btn.flat = false
		btn.disabled = (need_non_max and (is_max or is_capped)) or cant_afford
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.2, 0.16, 0.08, 0.96), Color(0.55, 0.88, 0.45) if not btn.disabled else Color(0.45, 0.38, 0.3, 0.6)))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.28, 0.24, 0.12, 0.98), Color(1.0, 0.9, 0.28)))

		var ico: = TextureRect.new()
		ico.position = Vector2(8, 16);ico.size = Vector2(52, 52)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture = VisualAssets.get_plant_portrait(pid)
		btn.add_child(ico)

		var nl: = Label.new()
		nl.position = Vector2(66, 8);nl.size = Vector2(160, 26);nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.text = "%s %s" % [pname, StatPipeline.get_star_text(tier)]
		nl.clip_text = true;nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
		nl.add_theme_color_override("font_color", StatPipeline.get_star_color(tier))
		nl.add_theme_constant_override("outline_size", 2)
		btn.add_child(nl)

		var sub_txt: = ""
		if mode == "grant_plant_exp_pick":
			sub_txt = "已满阶" if is_max else PlantGrowthService.format_upgrade_preview(pid, tier, exp, amount + (1 if rarity_exp_bonus and pd != null and StarterShopService.get_plant_rarity(pd) in ["common", "rare"] else 0))
		elif mode == "upgrade_plant_tier_pick":
			if is_max: sub_txt = "已满阶"
			elif is_capped: sub_txt = "已达本幕上限(%d阶)" % pod_cap
			elif tier_cost > 0: sub_txt = "→ 晋升至 %d阶 (%dG)%s" % [mini(PlantGrowthService.MAX_TIER, tier + 1), tier_cost, "\n(金币不足)" if cant_afford else ""]
			else: sub_txt = "→ 晋升至 %d阶" % mini(PlantGrowthService.MAX_TIER, tier + 1)
		else:
			var ins: = str(slot.get("inscription", ""))
			sub_txt = ("当前铭文：【%s】" % ins) if ins != "" else "可刻录 1 条铭文"
		var sl: = Label.new()
		sl.position = Vector2(66, 36);sl.size = Vector2(160, 64 if PlatformProfile.is_mobile() else 44);sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.text = sub_txt
		sl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19))
		sl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.84))
		sl.add_theme_constant_override("outline_size", 1)
		btn.add_child(sl)

		telemetry_options.append({"plant_id": pid, "star": tier, "price": tier_cost, "disabled": btn.disabled})
		btn.pressed.connect( func() -> void : RunTelemetryService.choose(RunData, "event_plant", "pick", {"plant_id": pid});on_pick_slot.call(i))
		grid.add_child(btn)
	RunTelemetryService.present(RunData, "event_plant", telemetry_options, {"mode": mode})


static func show_inscription_picker(host: Control, title_txt: String, gold_cost: int, on_done: Callable, on_cancel: Callable, consume_free: bool = false) -> void :
	for c in host.get_children():
		c.queue_free()
	var hdr: = Label.new()
	hdr.position = Vector2(10, 8);hdr.size = Vector2(580, 32);hdr.text = title_txt
	hdr.add_theme_font_size_override("font_size", FontStyles.sz(18, 19, 21));hdr.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	host.add_child(hdr)

	var back: = Button.new()
	back.position = Vector2(616, 6);back.size = Vector2(114, 34);back.text = "← 返回"
	back.add_theme_font_size_override("font_size", FontStyles.sz(14, 15, 17));VisualAssets.apply_stone_button_style(back)
	back.pressed.connect(on_cancel);host.add_child(back)

	var row: = HBoxContainer.new()
	row.position = Vector2(12, 62);row.size = Vector2(716, 260)
	row.alignment = BoxContainer.ALIGNMENT_CENTER;row.add_theme_constant_override("separation", 16)
	host.add_child(row)

	var telemetry_inscriptions: Array[Dictionary] = []
	for telemetry_id: String in CardInscriptionService.get_all_ids():
		telemetry_inscriptions.append({"id": telemetry_id, "price": gold_cost})
	RunTelemetryService.present(RunData, "inscription", telemetry_inscriptions)
	for ins_id in CardInscriptionService.get_all_ids():
		var def: = CardInscriptionService.get_def(ins_id)
		var col: Color = def["color"] as Color
		var btn: = Button.new();btn.custom_minimum_size = Vector2(224, 240);btn.flat = false
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.16, 0.14, 0.22, 0.98), col))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.24, 0.2, 0.14, 0.99), Color(1.0, 0.9, 0.3)))
		var vb: = VBoxContainer.new();vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 14;vb.offset_top = 18;vb.offset_right = -14;vb.offset_bottom = -16
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE;vb.add_theme_constant_override("separation", 10);btn.add_child(vb)
		for pair in [[13, col, "【单卡铭文】"], [22, Color(1.0, 0.94, 0.42), str(def["name"])]]:
			var l: = Label.new();l.text = str(pair[2]);l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_theme_font_size_override("font_size", FontStyles.sz(int(pair[0]), 18, maxi(22, int(pair[0]) + 4)))
			l.add_theme_color_override("font_color", pair[1] as Color)
			l.add_theme_constant_override("outline_size", 2)
			vb.add_child(l)
		var dsc: = ScrollContainer.new();dsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED;dsc.mouse_filter = Control.MOUSE_FILTER_PASS
		var dl: = Label.new();dl.text = str(def["desc"]);dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
		dl.add_theme_color_override("font_color", Color(0.95, 0.94, 0.88))
		dl.add_theme_constant_override("outline_size", 2)
		dsc.add_child(dl);vb.add_child(dsc)
		btn.pressed.connect( func() -> void :
			show_plant_picker(host, "选择要刻录【%s】的植物：" % str(def["name"]), "inscribe_plant_pick", 0, func(slot_idx: int) -> void :
				RunTelemetryService.choose(RunData, "inscription", "pick", {"id": ins_id})
				var res: = CardInscriptionService.apply_to_slot(RunData, slot_idx, ins_id, gold_cost, consume_free)
				on_done.call(str(res.get("summary", "刻录完成。")))
			, func() -> void :
				show_inscription_picker(host, title_txt, gold_cost, on_done, on_cancel, consume_free)
			)
		)
		row.add_child(btn)


static func open_shop_inscription_modal(shop_ui: ShopUI) -> void :
	if shop_ui == null or shop_ui.inscription_used or RunData.deck.is_empty():
		return
	var is_free: = ItemRelicBonusHelper.get_free_inscriptions(RunData) > 0
	var cost: = CardInscriptionService.get_workshop_cost(RunData)
	if cost > 0 and not RunData.can_afford_gold(cost):
		Sfx.play("ui_error", 0.03);return
	var ov: = Control.new()
	ov.name = "ShopInscriptionModal";ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP;ov.z_index = 70
	var dim: = ColorRect.new();dim.name = "DimOverlay";dim.set_anchors_preset(Control.PRESET_FULL_RECT);dim.color = Color(0.02, 0.03, 0.04, 0.82);ov.add_child(dim)
	var panel: = Panel.new();panel.position = Vector2(240, 120);panel.size = Vector2(800, 470)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.12, 0.07, 0.98), Color(0.86, 0.64, 0.24)))
	ov.add_child(panel)
	var host: = Control.new();host.position = Vector2(30, 26);host.size = Vector2(740, 418);panel.add_child(host)
	var title_s: = "基因铭文工坊 · 免费" if is_free else ("基因铭文工坊 · %dG" % cost)
	show_inscription_picker(host, title_s, cost, func(sum_txt: String) -> void :
		shop_ui.inscription_used = true
		FeedbackFX.spawn_buff_banner(shop_ui, "铭文工坊", sum_txt, Color(1.0, 0.78, 0.32), VisualAssets.get_texture("res://assets/ui/icon_upgrade.png"))
		Sfx.play("shop_buy", 0.04);ov.queue_free();shop_ui._refresh_all()
	, func() -> void : ov.queue_free(), is_free)
	shop_ui.add_child(ov)
	MobileViewportHelper.attach_centered_layout(ov)
