extends RefCounted
class_name MapWeatherIntelHelper

## 地图侧栏天气标签旁放大镜入口与节点天气图鉴解锁判定（零 Autoload 静态引用）

const WEATHER_BTN_NAME := "WeatherIntelBtn"
const LEGACY_HAZARD_MAP := {
	"rainstorm": ["rain", "none"],
	"lightning_blackout": ["thunderstorm", "none"],
	"light_fog": ["clear", "haze_fog"],
	"fog": ["clear", "dense_fog"],
	"fog_lightning": ["thunderstorm", "dense_fog"],
}

static var _mag_tex: Texture2D = null


static func get_node_weather_ids(node: MapNode) -> Array[String]:
	var out: Array[String] = []
	if node == null:
		return out
	var eh: Dictionary = node.env_hazard
	var pri := str(eh.get("primary", "")).strip_edges()
	var ov := str(eh.get("overlay", "")).strip_edges()
	if pri == "":
		var raw_id := str(eh.get("id", "clear")).strip_edges()
		if LEGACY_HAZARD_MAP.has(raw_id):
			var mapped: Array = LEGACY_HAZARD_MAP[raw_id] as Array
			pri = str(mapped[0])
			if ov == "":
				ov = str(mapped[1])
		else:
			pri = raw_id
	if pri != "" and pri != "clear":
		out.append(pri)
	if ov != "" and ov != "none" and not (ov in out):
		out.append(ov)
	if out.is_empty():
		out.append("clear")
	return out


static func is_in_almanac(wid: String) -> bool:
	for e: Dictionary in WeatherAlmanacOverlay.WEATHER_ORDER:
		if str(e["id"]) == wid:
			return true
	return false


static func is_weather_detail_unlocked(wid: String) -> bool:
	if wid in ["clear", "flood_rain"] or not is_in_almanac(wid):
		return true
	return WeatherAlmanacOverlay.is_weather_unlocked(wid)


static func is_node_weather_unlocked(node: MapNode) -> bool:
	var ids := get_node_weather_ids(node)
	if ids.is_empty():
		return false
	for wid in ids:
		if not is_weather_detail_unlocked(wid):
			return false
	return true


static func get_primary_open_id(node: MapNode) -> String:
	for wid in get_node_weather_ids(node):
		if is_in_almanac(wid):
			return wid
	return "clear"


static func get_magnifier_icon() -> Texture2D:
	if _mag_tex != null:
		return _mag_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(12.5, 12.5)
	var h_a := Vector2(18.5, 18.5)
	var h_b := Vector2(27.5, 27.5)
	var h_ab := h_b - h_a
	var h_len_sq := h_ab.length_squared()
	var col_glass := Color(0.76, 0.92, 1.0, 0.48)
	var col_gold := Color(1.0, 0.92, 0.62, 1.0)
	var col_handle := Color(0.96, 0.84, 0.48, 1.0)
	var col_outline := Color(0.14, 0.09, 0.04, 0.92)
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var d := p.distance_to(center)
			var c := Color(0.0, 0.0, 0.0, 0.0)
			# Handle segment SDF (drawn behind lens rim)
			var t := clampf((p - h_a).dot(h_ab) / h_len_sq, 0.0, 1.0)
			var sd := p.distance_to(h_a + h_ab * t)
			if sd <= 3.4:
				var o_a := clampf(3.4 - sd, 0.0, 1.0)
				c = Color(col_outline.r, col_outline.g, col_outline.b, col_outline.a * o_a)
			if sd <= 2.3:
				var i_a := clampf(2.3 - sd, 0.0, 1.0)
				c = c.lerp(col_handle, i_a)
			# Lens fill + specular highlight + gold rim + dark outline
			if d <= 5.8:
				var g_c := col_glass
				var spec := clampf(1.0 - p.distance_to(Vector2(10.0, 10.0)) / 3.2, 0.0, 1.0)
				g_c = g_c.lerp(Color(1.0, 1.0, 1.0, 0.86), spec * 0.65)
				c = c.lerp(g_c, clampf(5.8 - d, 0.0, 1.0))
			if d >= 5.3 and d <= 10.1:
				var rim_col := col_outline
				if d >= 5.8 and d <= 8.8:
					rim_col = col_gold
				elif d > 8.8:
					var rt := clampf((d - 8.8) / 0.5, 0.0, 1.0)
					rim_col = col_gold.lerp(col_outline, rt)
				var alpha := clampf(10.1 - d, 0.0, 1.0) * clampf(d - 5.3, 0.0, 1.0)
				c = c.lerp(Color(rim_col.r, rim_col.g, rim_col.b, 1.0), alpha * rim_col.a)
			img.set_pixel(x, y, c)
	_mag_tex = ImageTexture.create_from_image(img)
	return _mag_tex


static func add_weather_chip_with_magnifier(flow: HFlowContainer, node: MapNode, on_press: Callable) -> HBoxContainer:
	var mob := PlatformProfile.is_mobile()
	var hid := str(node.env_hazard.get("id", "clear"))
	var is_special := hid != "" and hid != "clear"
	var chip_txt := str(node.env_hazard.get("name", "特殊气候")) if is_special else "晴朗"
	if FloodWeatherService.is_flood_hazard(node.env_hazard):
		var plan := FloodWeatherService.get_plan(node.env_hazard)
		chip_txt = "暴雨内涝 · 深水%d行" % (plan.get("deep_rows", []) as Array).size()
	var col := Color(0.4, 0.74, 0.92) if is_special else Color(0.88, 0.74, 0.28)
	var group := HBoxContainer.new()
	group.name = "WeatherChipGroup"
	group.alignment = BoxContainer.ALIGNMENT_CENTER
	group.add_theme_constant_override("separation", 4)

	var pc := PanelContainer.new()
	pc.tooltip_text = WaterMapIntelHelper.get_node_alert(node) if FloodWeatherService.is_flood_hazard(node.env_hazard) else "查看本关天气详情"
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	pc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r * 0.28, col.g * 0.26, col.b * 0.24, 0.78)
	sb.border_color = Color(col.r, col.g, col.b, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8.0; sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0; sb.content_margin_bottom = 3.0
	pc.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = chip_txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20) if mob else FontStyles.sz(13, 15, 17))
	if mob:
		var bf := FontStyles.get_body_font()
		if bf != null: l.add_theme_font_override("font", bf)
	l.add_theme_color_override("font_color", col.lightened(0.62))
	pc.add_child(l)
	pc.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("ui_click", 0.04)
			if on_press.is_valid(): on_press.call()
	)
	group.add_child(pc)

	var btn := Button.new()
	btn.name = WEATHER_BTN_NAME
	btn.text = ""
	btn.icon = get_magnifier_icon()
	btn.expand_icon = true
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.custom_minimum_size = Vector2(36.0, 36.0) if mob else Vector2(28.0, 28.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = false
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.tooltip_text = "查看本关天气详情"
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color(col.r * 0.30, col.g * 0.28, col.b * 0.26, 0.92)
	n_sb.border_color = Color(col.r, col.g, col.b, 0.78)
	n_sb.set_border_width_all(1); n_sb.set_corner_radius_all(8)
	n_sb.content_margin_left = 3.0; n_sb.content_margin_right = 3.0
	n_sb.content_margin_top = 3.0; n_sb.content_margin_bottom = 3.0
	var h_sb := n_sb.duplicate() as StyleBoxFlat
	h_sb.bg_color = Color(0.36, 0.28, 0.14, 0.96)
	h_sb.border_color = Color(1.0, 0.88, 0.38, 1.0)
	h_sb.set_border_width_all(2)
	var p_sb := h_sb.duplicate() as StyleBoxFlat
	p_sb.bg_color = Color(0.24, 0.18, 0.10, 0.96)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_stylebox_override("pressed", p_sb)
	if not mob:
		VisualAssets.add_hover_pop(btn, 1.08)
	btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		if on_press.is_valid(): on_press.call()
	)
	group.add_child(btn)
	flow.add_child(group)
	return group


static func open_weather_detail(host: Node, node: MapNode) -> BattleWeatherDetailOverlay:
	if host == null or node == null:
		return null
	return BattleWeatherDetailOverlay.open(host, node, 98)
