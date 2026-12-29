extends Panel
class_name WeatherHudPill

## 战斗气象徽章：桌面端与移动端统一停靠生命框左侧（高亮色底 + 气象微标签 + 点击展开详情卡）

var _env_ctrl: Node = null
var _well_bg: Panel = null
var _icon: TextureRect = null
var _overlay_badge: TextureRect = null
var _tag_panel: Panel = null
var _tag_lbl: Label = null
var _title_lbl: Label = null
var _next_lbl: Label = null
var _refresh_timer: float = 0.0
var _last_sig: String = ""
var _fest_panel: Panel = null
var _fest_lbl: Label = null
var _detail_card: PanelContainer = null
var _detail_timer: float = 0.0
var _cached_detail: Dictionary = {}


func _init() -> void:
	name = "WeatherHudPill"
	position = Vector2(882.0, 15.0)
	size = Vector2(52.0, 52.0)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
	_well_bg = Panel.new()
	_well_bg.position = Vector2(7.0, 7.0)
	_well_bg.size = Vector2(38.0, 38.0)
	_well_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_well_bg.add_theme_stylebox_override("panel", WeatherHudStyleHelper.make_well_style(Color(0.26, 0.44, 0.70, 0.90), Color(0.96, 0.88, 0.54, 0.92), 6))
	add_child(_well_bg)

	_icon = TextureRect.new()
	_icon.position = Vector2(8.0, 8.0)
	_icon.size = Vector2(36.0, 36.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_overlay_badge = TextureRect.new()
	_overlay_badge.position = Vector2(30.0, 30.0)
	_overlay_badge.size = Vector2(20.0, 20.0)
	_overlay_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_overlay_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_overlay_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_badge.visible = false
	add_child(_overlay_badge)

	var tag_parts := WeatherHudStyleHelper.build_tag_badge(_on_pill_gui_input)
	_tag_panel = tag_parts["panel"] as Panel
	_tag_lbl = tag_parts["label"] as Label
	add_child(_tag_panel)

	_title_lbl = WeatherHudStyleHelper.make_hidden_label(Vector2(28.0, 2.0), Vector2(104.0, 22.0), FontStyles.sz(14, 18, 20), Color(0.95, 0.96, 0.98))
	add_child(_title_lbl)

	_next_lbl = WeatherHudStyleHelper.make_hidden_label(Vector2(130.0, 2.0), Vector2(66.0, 22.0), FontStyles.sz(13, 18, 20), Color(1.0, 0.84, 0.36), HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(_next_lbl)

	_fest_panel = Panel.new(); _fest_panel.position = Vector2(-150.0, 56.0); _fest_panel.size = Vector2(202.0, 24.0)
	_fest_panel.mouse_filter = Control.MOUSE_FILTER_PASS; _fest_panel.visible = false
	_fest_panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well(Color(0.32, 0.17, 0.10, 0.94), Color(0.95, 0.62, 0.34, 0.96), 8))
	_fest_lbl = Label.new(); _fest_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _fest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	FontStyles.apply_body(_fest_lbl)
	_fest_lbl.add_theme_constant_override("outline_size", 2)
	_fest_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20)); _fest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fest_panel.add_child(_fest_lbl); add_child(_fest_panel)
	gui_input.connect(_on_pill_gui_input)
	apply_mobile_layout(PlatformProfile.is_mobile())


func _exit_tree() -> void:
	_dismiss_detail()


func apply_mobile_layout(mobile: bool) -> void:
	if _icon == null or _title_lbl == null:
		return
	if ResourceLoader.exists("res://assets/ui/hud_weather_frame.png"):
		add_theme_stylebox_override("panel", VisualAssets.make_style_texture("res://assets/ui/hud_weather_frame.png", 0, 0, 0, 0, 0, 0, 0, 0))
	else:
		add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
	size = Vector2(52.0, 52.0)
	if _well_bg != null:
		_well_bg.position = Vector2(7.0, 7.0)
		_well_bg.size = Vector2(38.0, 38.0)
	_icon.position = Vector2(8.0, 8.0)
	_icon.size = Vector2(36.0, 36.0)
	_title_lbl.visible = false
	_next_lbl.visible = false
	if _tag_lbl != null:
		_tag_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18) if mobile else 14)
	if _fest_panel != null:
		var fest_y := 86.0 if (_tag_panel != null and _tag_panel.visible) else 56.0
		_fest_panel.position = Vector2(-150.0, fest_y)
		_fest_panel.size = Vector2(202.0, 26.0) if mobile else Vector2(202.0, 24.0)
	if _fest_lbl != null:
		_fest_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 19, 22) if mobile else 13)
		_fest_lbl.clip_text = true
		_fest_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func bind_env(env_ctrl: Node) -> void:
	_env_ctrl = env_ctrl
	_last_sig = ""
	_sync()


func _process(delta: float) -> void:
	if _detail_timer > 0.0:
		_detail_timer -= delta
		if _detail_timer <= 0.0:
			_dismiss_detail()
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.25
		_sync()


func _sync() -> void:
	if _env_ctrl == null or not is_instance_valid(_env_ctrl) or not _env_ctrl.has_method("get_weather_state"):
		return
	var st: Dictionary = _env_ctrl.call("get_weather_state") as Dictionary
	var primary := str(st.get("primary", "clear"))
	var overlay := str(st.get("overlay", "none"))
	var tod := str(st.get("time_of_day", "day"))
	var title := str(st.get("title", "晴朗草坪"))
	var sec := float(st.get("seconds_to_next", -1.0))
	var next_t := str(st.get("next_title", ""))
	var show_next := sec > 0.0 and sec <= 5.5 and next_t != ""
	var scene_override := _get_water_domain_scene_label(primary, tod)
	var flood_plan: Dictionary = st.get("flood_plan", {})
	var sig := "%s|%s|%s|%s|%d|%s" % [primary, overlay, tod, next_t if show_next else "", int(ceilf(sec)) if show_next else -1, scene_override]
	if sig == _last_sig:
		return
	_last_sig = sig

	var tod_tag := "夜·" if tod == "night" else ("暮·" if tod == "dusk" else "")
	var disp_title := "%s%s" % [tod_tag, title]
	if scene_override != "":
		disp_title = scene_override
		tod_tag = ""
	if primary == "flood_rain":
		disp_title = "暴雨内涝 · 深水%d行" % (flood_plan.get("deep_rows", []) as Array).size()
	_title_lbl.visible = false
	_title_lbl.text = disp_title
	_next_lbl.visible = false
	if show_next:
		_next_lbl.text = "→%s%ds" % [next_t.left(2), maxi(1, int(ceilf(sec)))]

	var def := WeatherCatalog.get_primary_def(primary)
	var ipath := str(def.get("icon", ""))
	if primary == "clear" and overlay != "none":
		ipath = str(WeatherCatalog.get_overlay_def(overlay).get("icon", "res://assets/weather/icon_haze_fog.png"))
	if ipath == "":
		ipath = "res://assets/weather/icon_clear.png"
	var tx := VisualAssets.get_texture(ipath)
	_icon.texture = tx
	_icon.visible = tx != null
	_icon.modulate = Color(1.14, 1.02, 0.68, 1.0) if (primary == "clear" and tod == "day") else Color.WHITE

	var prof := WeatherHudStyleHelper.get_visual_profile(primary, overlay, tod)
	if _well_bg != null:
		_well_bg.add_theme_stylebox_override("panel", WeatherHudStyleHelper.make_well_style(prof["well_bg"] as Color, prof["well_border"] as Color, 6))
	if _overlay_badge != null:
		var show_ov := (primary != "clear" and overlay != "none")
		_overlay_badge.visible = show_ov
		if show_ov:
			var o_path := str(WeatherCatalog.get_overlay_def(overlay).get("icon", "res://assets/weather/icon_haze_fog.png"))
			_overlay_badge.texture = VisualAssets.get_texture(o_path)
	WeatherHudStyleHelper.sync_tag_badge(_tag_panel, _tag_lbl, prof, size.x, PlatformProfile.is_mobile())
	if _fest_panel != null and _fest_lbl != null:
		_fest_panel.position.y = 86.0 if (_tag_panel != null and _tag_panel.visible) else 56.0
		var bi := BiomeEnvRuntime.get_banner_info(self)
		_fest_panel.visible = bool(bi.get("visible", false))
		if _fest_panel.visible:
			_fest_lbl.text = str(bi.get("text", ""))
			_fest_lbl.add_theme_color_override("font_color", bi.get("accent", Color.WHITE) as Color)
			_fest_panel.tooltip_text = str(bi.get("tooltip", ""))

	var temp := int(round(float(st.get("ambient_temp", 22.0))))
	var ov_txt := ("附加：%s" % str(WeatherCatalog.get_overlay_def(overlay).get("name", ""))) if overlay != "none" else ""
	var nxt_txt := ("即将转为：%s（约 %d 秒）" % [next_t, maxi(1, int(ceilf(sec)))]) if (sec > 0.0 and next_t != "") else ""
	var full_desc := str(def.get("desc", ""))
	if primary == "flood_rain":
		full_desc += "\n" + FloodWeatherService.describe_plan({"id": primary, "flood_plan": flood_plan})
	var disp_name := "%s%s" % [tod_tag, title if scene_override == "" else scene_override]
	tooltip_text = "【%s】气温 %d°C%s\n%s%s" % [disp_name, temp, (" · " + ov_txt) if ov_txt != "" else "", full_desc, ("\n" + nxt_txt) if nxt_txt != "" else ""]
	_cached_detail = {"title": disp_name, "temp": temp, "ov_txt": ov_txt, "desc": full_desc, "nxt_txt": nxt_txt, "accent": prof["tag_accent"]}


func _on_pill_gui_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		tapped = (mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed)
	elif event is InputEventScreenTouch:
		tapped = (event as InputEventScreenTouch).pressed
	if tapped:
		accept_event()
		if _detail_card != null and is_instance_valid(_detail_card):
			_dismiss_detail()
		else:
			_open_detail()


func _open_detail() -> void:
	if _cached_detail.is_empty():
		return
	_dismiss_detail()
	_detail_card = WeatherHudStyleHelper.build_detail_card(
		str(_cached_detail["title"]), int(_cached_detail["temp"]),
		str(_cached_detail["ov_txt"]), str(_cached_detail["desc"]),
		str(_cached_detail["nxt_txt"]), _cached_detail["accent"] as Color,
		_dismiss_detail
	)
	var parent_n := get_parent()
	if parent_n != null:
		parent_n.add_child(_detail_card)
		var vp_w := get_viewport().get_visible_rect().size.x if get_viewport() != null else 1280.0
		var target_x := clampf(position.x + size.x - 308.0, 12.0, maxf(12.0, vp_w - 320.0))
		_detail_card.position = Vector2(target_x, position.y + 88.0)
	_detail_timer = 5.5


func _dismiss_detail() -> void:
	_detail_timer = 0.0
	if _detail_card != null and is_instance_valid(_detail_card):
		_detail_card.queue_free()
	_detail_card = null


func _get_water_domain_scene_label(primary: String, tod: String) -> String:
	if primary != "clear" or not is_inside_tree():
		return ""
	var grid := get_tree().get_first_node_in_group("grid_manager") as GridManager
	if grid == null:
		return ""
	var is_n := (tod == "night") or WaterUnitVisualHelper.is_night_scene(self)
	if WaterUnitVisualHelper.is_waterpark_roof(grid):
		return "月夜水上乐园" if is_n else "屋顶水上乐园"
	if FloodTerrainService.is_full_pool(grid):
		return "月光水庭" if is_n else "洪水后院"
	return ""
