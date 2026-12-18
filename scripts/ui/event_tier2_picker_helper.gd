extends RefCounted
class_name EventTier2PickerHelper

## 黑市二阶植物三选一：候选由事件服务生成，此处只负责展示与确认购买。


static func show_picker(host: Control, plant_ids: Array[String], gold_cost: int, on_done: Callable, on_cancel: Callable) -> void:
	for c in host.get_children():
		c.queue_free()
	var hdr := Label.new()
	hdr.text = "神秘黑市 · 45G 任选 1 张二阶幼苗"
	hdr.position = Vector2(12, 10)
	hdr.size = Vector2(560, 34)
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32))
	host.add_child(hdr)
	var back := Button.new()
	back.text = "← 返回"
	back.position = Vector2(620, 8)
	back.size = Vector2(108, 36)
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
		var btn := Button.new()
		btn.position = Vector2(12 + i * 244, 74)
		btn.size = Vector2(224, 250)
		btn.text = "%s\n\n2 阶幼苗\n💰 %dG" % [pname, gold_cost]
		btn.add_theme_font_size_override("font_size", 19)
		VisualAssets.apply_stone_button_style(btn)
		VisualAssets.add_hover_pop(btn, 1.03)
		btn.pressed.connect(_confirm_pick.bind(pid, gold_cost, on_done))
		host.add_child(btn)
		var portrait := TextureRect.new()
		portrait.texture = VisualAssets.get_plant_portrait(pid)
		portrait.position = Vector2(52, 42)
		portrait.size = Vector2(120, 120)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(portrait)


static func _confirm_pick(plant_id: String, gold_cost: int, on_done: Callable) -> void:
	if not RunData.spend_gold(gold_cost):
		on_done.call("金币不足，交易取消。")
		return
	RunTelemetryService.choose(RunData, "event_card", "pick", {"plant_id": plant_id})
	var summary := MapEventService.grant_plant_card(RunData, plant_id, 2)
	on_done.call("黑市交易完成！%s" % summary)
