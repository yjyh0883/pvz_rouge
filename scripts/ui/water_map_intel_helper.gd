extends RefCounted
class_name WaterMapIntelHelper

## Public terrain warnings use the authored route plan, never a preview-only RNG roll.
static var _waterpark_icon: Texture2D = null


static func get_water_label(node: MapNode) -> String:
	if node == null or not node.is_combat_node(): return ""
	if node.terrain_preset == "flooded_yard": return "全水域"
	if node.terrain_preset == "roof_waterpark": return "屋顶水上乐园"
	if node.terrain_preset == "frozen_lake": return "冰封湖面"
	if FloodWeatherService.is_flood_hazard(node.env_hazard): return "暴雨内涝"
	return ""


static func get_node_alert(node: MapNode) -> String:
	match get_water_label(node):
		"全水域": return "全水域：5 行深水，每行预铺睡莲×1；无睡莲卡时开局5木筏、旗帜补3、上限8。水生攻速+15%。漂流瓶可能直铺睡莲（满格转+25☀）。"
		"屋顶水上乐园": return "第 2/4 行滑道，植物随水流左移；利用坚果/高坚果筑坝稳定防线。"
		"冰封湖面": return FrozenLakeDirector.get_node_alert()
		"暴雨内涝": return FloodWeatherService.describe_plan(node.env_hazard) + "；预铺睡莲，无睡莲卡时自动补木筏。"
	return ""


static func get_node_icon(node: MapNode) -> Texture2D:
	if node == null: return null
	if node.terrain_preset == "flooded_yard": return VisualAssets.get_texture("res://assets/tiles/pool_cleaner.png")
	if node.terrain_preset == "frozen_lake": return FrozenLakeDirector.get_node_icon()
	if node.terrain_preset != "roof_waterpark": return null
	if _waterpark_icon == null: _waterpark_icon = _build_waterpark_icon()
	return _waterpark_icon


static func _build_waterpark_icon() -> Texture2D:
	# A compact native map icon: outlined blue slide and existing rubber-duck artwork.
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var points := PackedVector2Array([Vector2(8, 10), Vector2(19, 10), Vector2(24, 16), Vector2(30, 36), Vector2(39, 44), Vector2(55, 44)])
	for y in range(64):
		for x in range(64):
			var p := Vector2(x + 0.5, y + 0.5)
			var d := 99.0
			for i in range(points.size() - 1):
				d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, points[i], points[i + 1])))
			if d < 8.0:
				var c := Color(0.07, 0.24, 0.33) if d > 5.8 else (Color(0.70, 0.96, 1.0) if d > 4.1 else Color(0.17, 0.69, 0.89))
				img.set_pixel(x, y, c)
	var duck_tex := VisualAssets.get_texture("res://assets/tiles/waterpark_rubber_duck.png")
	if duck_tex != null:
		var duck := duck_tex.get_image()
		duck.convert(Image.FORMAT_RGBA8)
		var r := duck.get_used_rect()
		if r.size.x > 0 and r.size.y > 0: duck = duck.get_region(r)
		var scale_f := 31.0 / float(maxi(duck.get_width(), duck.get_height()))
		duck.resize(maxi(1, roundi(duck.get_width() * scale_f)), maxi(1, roundi(duck.get_height() * scale_f)), Image.INTERPOLATE_LANCZOS)
		img.blend_rect(duck, Rect2i(Vector2i.ZERO, duck.get_size()), Vector2i(2, 62 - duck.get_height()))
	return ImageTexture.create_from_image(img)


static func sync_shop_forecast(shop_ui: ShopUI, rd: Node) -> void:
	if shop_ui.top_bar == null or rd == null: return
	var current := rd.call("get_current_map_node") as MapNode
	var tags := MapGenerator.get_upcoming_counter_tags(current, 3)
	var has_water := "pool" in tags or "flood" in tags or "frozen_lake" in tags
	var btn := shop_ui.top_bar.get_node_or_null("WaterForecastBtn") as Button
	if btn == null:
		btn = Button.new()
		btn.name = "WaterForecastBtn"
		btn.position = Vector2(898, 8); btn.size = Vector2(112, 40)
		btn.text = "水域前瞻"
		btn.focus_mode = Control.FOCUS_NONE
		VisualAssets.apply_stone_button_style(btn)
		UiLockIconHelper.tighten_button_margins(btn, 8, 4)
		btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 21))
		btn.pressed.connect(func() -> void: _open_shop_forecast(shop_ui, str(btn.get_meta("forecast", ""))))
		shop_ui.top_bar.add_child(btn)
	btn.visible = has_water
	if not has_water: return
	var bubble := shop_ui.top_bar.get_node_or_null("DaveBubbleIcon") as Control
	if bubble != null: bubble.visible = false
	if shop_ui.next_wave_banner != null: shop_ui.next_wave_banner.offset_left = 1014.0
	var msg := "未来 3 步的可达路线存在水域或内涝风险，建议补充睡莲、猫尾草或海蘑菇。"
	if "flood" in tags or "full_water" in tags:
		msg += "\n内涝深水道/洪水后院预铺睡莲；未带睡莲卡时自动补木筏，无需强制买卡。"
	if "waterpark" in tags:
		msg += "\n屋顶水上乐园：建议准备坚果/高坚果筑坝，稳定滑道防线。"
	if "frozen_lake" in tags:
		msg += "\n冰封湖面：裂冰后会变水格，可备睡莲。"
	btn.tooltip_text = msg; btn.set_meta("forecast", msg)


static func _open_shop_forecast(shop_ui: ShopUI, msg: String) -> void:
	var rows: Array[Dictionary] = []
	for part: String in msg.split("\n", false):
		rows.append({"label": part, "id": rows.size()})
	Pvz1ChoiceModal.open(shop_ui, "水域对策前瞻", rows, Callable(), "WaterForecastDialog")
