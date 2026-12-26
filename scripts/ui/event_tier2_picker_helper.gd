extends RefCounted
class_name EventTier2PickerHelper




static func show_picker(host: Control, plant_ids: Array[String], gold_cost: int, on_done: Callable, on_cancel: Callable) -> void :
	for c in host.get_children():
		c.queue_free()
	var hdr: = Label.new()
	hdr.text = "黑市二阶 · %dG" % gold_cost
	hdr.position = Vector2(12, 10)
	hdr.size = Vector2(560, 34)
	hdr.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 24))
	FontStyles.apply_title(hdr)
	hdr.add_theme_constant_override("outline_size", 2)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32))
	host.add_child(hdr)
	var back: = Button.new()
	back.text = "← 返回"
	back.position = Vector2(620, 8)
	back.size = Vector2(108, 36)
	back.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	VisualAssets.apply_stone_button_style(back)
	back.pressed.connect( func() -> void : RunTelemetryService.choose(RunData, "event_card", "cancel");on_cancel.call())
	host.add_child(back)
	var telemetry_options: Array[Dictionary] = []
	for pid: String in plant_ids:
		telemetry_options.append({"plant_id": pid, "star": 2, "price": gold_cost})
	RunTelemetryService.present(RunData, "event_card", telemetry_options)
	for i in range(plant_ids.size()):
		var pid: = plant_ids[i]
		var pd: = DataRegistry.get_plant(pid)
		var pname: = pd.plant_name if pd != null else pid
		var rar: = StarterShopService.get_plant_rarity(pd) if pd != null else "common"
		var ac: Color = StarterShopService.get_rarity_meta(rar)["color"] as Color
		var btn: = Button.new()
		btn.name = "Tier2Card_%d" % i
		btn.position = Vector2(12 + i * 244, 68)
		btn.size = Vector2(224, 260)
		btn.text = ""
		btn.flat = false
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.18, 0.14, 0.08, 0.98), ac))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.26, 0.21, 0.12, 0.99), Color(1.0, 0.92, 0.34, 1.0)))
		VisualAssets.add_hover_pop(btn, 1.03)
		btn.pressed.connect(_confirm_pick.bind(pid, gold_cost, on_done))
		host.add_child(btn)

		var tag: = Label.new()
		tag.name = "TagLbl"; tag.text = "【2 阶幼苗】"
		tag.position = Vector2(10, 10); tag.size = Vector2(204, 26)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19))
		tag.add_theme_constant_override("outline_size", 2)
		tag.add_theme_color_override("font_color", ac)
		btn.add_child(tag)

		var portrait: = TextureRect.new()
		portrait.name = "Portrait"
		portrait.texture = VisualAssets.get_plant_portrait(pid)
		portrait.position = Vector2(52, 42); portrait.size = Vector2(120, 120)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(portrait)

		var name_l: = Label.new()
		name_l.name = "NameLbl"; name_l.text = pname
		name_l.position = Vector2(10, 170); name_l.size = Vector2(204, 30)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.clip_text = true; name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		FontStyles.apply_title(name_l)
		name_l.add_theme_font_size_override("font_size", FontStyles.sz(20, 21, 24))
		name_l.add_theme_color_override("font_color", Color(0.99, 0.96, 0.86))
		name_l.add_theme_constant_override("outline_size", 2)
		btn.add_child(name_l)

		var price_l: = Label.new()
		price_l.name = "PriceLbl"; price_l.text = "%d G" % gold_cost
		price_l.position = Vector2(10, 208); price_l.size = Vector2(204, 28)
		price_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price_l.add_theme_font_size_override("font_size", FontStyles.sz(18, 19, 21))
		price_l.add_theme_constant_override("outline_size", 2)
		price_l.add_theme_color_override("font_color", Color(1.0, 0.90, 0.28))
		btn.add_child(price_l)


static func _confirm_pick(plant_id: String, gold_cost: int, on_done: Callable) -> void :
	if not RunData.spend_gold(gold_cost):
		on_done.call("金币不足，交易取消。")
		return
	RunTelemetryService.choose(RunData, "event_card", "pick", {"plant_id": plant_id})
	var summary: = MapEventService.grant_plant_card(RunData, plant_id, 2)
	on_done.call("黑市交易完成！%s" % summary)
