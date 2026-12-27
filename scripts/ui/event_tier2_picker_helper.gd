extends RefCounted
class_name EventTier2PickerHelper


static func show_picker(host: Control, plant_ids: Array[String], gold_cost: int, on_done: Callable, on_cancel: Callable) -> void:
	for c in host.get_children():
		c.queue_free()
	var hdr := Pvz1UiStyle.make_ink_label("黑市二阶 · %dG" % gold_cost, 20, 22, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	hdr.position = Vector2(12, 10); hdr.size = Vector2(560, 34)
	host.add_child(hdr)

	var back := Button.new()
	back.text = "← 返回"
	back.position = Vector2(620, 8); back.size = Vector2(108, 40)
	back.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	VisualAssets.apply_stone_button_style(back)
	back.pressed.connect(func() -> void: RunTelemetryService.choose(RunData, "event_card", "cancel"); on_cancel.call())
	host.add_child(back)

	var telemetry_options: Array[Dictionary] = []
	for pid: String in plant_ids:
		telemetry_options.append({"plant_id": pid, "star": 2, "price": gold_cost})
	RunTelemetryService.present(RunData, "event_card", telemetry_options)
	for i in range(plant_ids.size()):
		var pid := plant_ids[i]
		var pd := DataRegistry.get_plant(pid)
		var pname := pd.plant_name if pd != null else pid
		var rar := StarterShopService.get_plant_rarity(pd) if pd != null else "common"
		var ac: Color = StarterShopService.get_rarity_meta(rar)["color"] as Color
		var btn := Button.new()
		btn.name = "Tier2Card_%d" % i
		btn.position = Vector2(12 + i * 244, 68)
		btn.size = Vector2(224, 260)
		btn.text = ""
		btn.flat = false
		btn.add_theme_stylebox_override("normal", Pvz1UiStyle.make_paper_card(ac.darkened(0.08), 0, 0, Color(0.96, 0.91, 0.79, 0.99)))
		btn.add_theme_stylebox_override("hover", Pvz1UiStyle.make_paper_card(Color(0.96, 0.76, 0.16), 0, 0, Color(1.0, 0.97, 0.88, 1.0)))
		VisualAssets.add_hover_pop(btn, 1.03)
		btn.pressed.connect(_confirm_pick.bind(pid, gold_cost, on_done))
		host.add_child(btn)

		var tag := Pvz1UiStyle.make_ink_label("【2 阶幼苗】", 13, 18, ac.darkened(0.28), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		tag.name = "TagLbl"; tag.position = Vector2(10, 10); tag.size = Vector2(204, 26)
		btn.add_child(tag)

		btn.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(22, 40), Vector2(180, 124)))
		var portrait := TextureRect.new()
		portrait.name = "Portrait"
		portrait.texture = VisualAssets.get_plant_portrait(pid)
		portrait.position = Vector2(52, 44); portrait.size = Vector2(120, 116)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(portrait)

		var name_l := Pvz1UiStyle.make_ink_label(pname, 20, 21, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_CENTER)
		name_l.name = "NameLbl"; name_l.position = Vector2(10, 172); name_l.size = Vector2(204, 30)
		name_l.clip_text = true; name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_child(name_l)

		var price_l := Pvz1UiStyle.make_ink_label("%d G" % gold_cost, 18, 19, Color(0.56, 0.30, 0.02), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		price_l.name = "PriceLbl"; price_l.position = Vector2(10, 208); price_l.size = Vector2(204, 28)
		btn.add_child(price_l)


static func _confirm_pick(plant_id: String, gold_cost: int, on_done: Callable) -> void:
	if not RunData.spend_gold(gold_cost):
		on_done.call("金币不足，交易取消。")
		return
	RunTelemetryService.choose(RunData, "event_card", "pick", {"plant_id": plant_id})
	var summary := MapEventService.grant_plant_card(RunData, plant_id, 2)
	on_done.call("黑市交易完成！%s" % summary)
