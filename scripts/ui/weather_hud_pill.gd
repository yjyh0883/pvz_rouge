extends Panel
class_name WeatherHudPill

## 战斗气象徽章：桌面端为旗帜进度条左侧的大图标框（悬停查看详情），移动端保留右上角胶囊

var _env_ctrl: Node = null
var _icon: TextureRect = null
var _title_lbl: Label = null
var _next_lbl: Label = null
var _refresh_timer: float = 0.0
var _last_sig: String = ""
var _fest_panel: Panel = null
var _fest_lbl: Label = null


func _init() -> void:
	name = "WeatherHudPill"
	position = Vector2(1018.0, 662.0)
	size = Vector2(216.0, 30.0) if PlatformProfile.is_mobile() else Vector2(52.0, 52.0)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
	_icon = TextureRect.new()
	_icon.position = Vector2(6.0, 4.0)
	_icon.size = Vector2(18.0, 18.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

	_title_lbl = Label.new()
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.position = Vector2(28.0, 2.0)
	_title_lbl.size = Vector2(104.0, 22.0)
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	FontStyles.apply_body(_title_lbl)
	_title_lbl.add_theme_constant_override("outline_size", 2)
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_lbl)

	_next_lbl = Label.new()
	_next_lbl.clip_text = true
	_next_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_next_lbl.position = Vector2(130.0, 2.0)
	_next_lbl.size = Vector2(66.0, 22.0)
	_next_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20))
	_next_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	FontStyles.apply_body(_next_lbl)
	_next_lbl.add_theme_constant_override("outline_size", 2)
	_next_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_next_lbl)
	_fest_panel = Panel.new(); _fest_panel.position = Vector2(0.0, 29.0); _fest_panel.size = Vector2(202.0, 24.0)
	_fest_panel.mouse_filter = Control.MOUSE_FILTER_PASS; _fest_panel.visible = false
	_fest_panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well(Color(0.32, 0.17, 0.10, 0.94), Color(0.95, 0.62, 0.34, 0.96), 8))
	_fest_lbl = Label.new(); _fest_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _fest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	FontStyles.apply_body(_fest_lbl)
	_fest_lbl.add_theme_constant_override("outline_size", 2)
	_fest_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20)); _fest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fest_panel.add_child(_fest_lbl); add_child(_fest_panel)
	apply_mobile_layout(PlatformProfile.is_mobile())


func apply_mobile_layout(mobile: bool) -> void:
	if _icon == null or _title_lbl == null:
		return
	if not mobile and ResourceLoader.exists("res://assets/ui/hud_weather_frame.png"):
		add_theme_stylebox_override("panel", VisualAssets.make_style_texture("res://assets/ui/hud_weather_frame.png", 0, 0, 0, 0, 0, 0, 0, 0))
	else:
		add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
	size = Vector2(300.0, 38.0) if mobile else Vector2(52.0, 52.0)
	_icon.position = Vector2(6.0, 3.0) if mobile else Vector2(10.0, 10.0)
	_icon.size = Vector2(32.0, 32.0) if mobile else Vector2(32.0, 32.0)
	_title_lbl.visible = mobile
	_title_lbl.position = Vector2(44.0, 1.0) if mobile else Vector2(28.0, 2.0)
	_title_lbl.size = Vector2(150.0 if _next_lbl.visible else 250.0, 36.0) if mobile else Vector2(100.0, 22.0)
	_title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(16, 20, 24) if mobile else 14)
	_next_lbl.visible = mobile and _next_lbl.visible
	_next_lbl.position = Vector2(196.0, 1.0) if mobile else Vector2(130.0, 2.0)
	_next_lbl.size = Vector2(98.0, 36.0) if mobile else Vector2(66.0, 22.0)
	_next_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 19, 21) if mobile else 13)
	_fest_panel.position = Vector2(0.0, 41.0) if mobile else Vector2(-150.0, -30.0)
	_fest_panel.size = Vector2(300.0, 34.0) if mobile else Vector2(202.0, 24.0)
	_fest_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 19, 22) if mobile else 13)
	_fest_lbl.clip_text = true
	_fest_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func bind_env(env_ctrl: Node) -> void:
	_env_ctrl = env_ctrl
	_last_sig = ""
	_sync()


func _process(delta: float) -> void:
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
	var sig := "%s|%s|%s|%s|%d" % [primary, overlay, tod, next_t if show_next else "", int(ceilf(sec)) if show_next else -1]
	if sig == _last_sig:
		return
	_last_sig = sig

	var tod_tag := "夜·" if tod == "night" else ("暮·" if tod == "dusk" else "")
	var disp_title := "%s%s" % [tod_tag, title]
	var scene_override := _get_waterworld_scene_label(primary, tod)
	if scene_override != "":
		disp_title = scene_override
		tod_tag = ""
	var is_mob := PlatformProfile.is_mobile()
	_title_lbl.visible = is_mob
	_title_lbl.text = disp_title
	_next_lbl.visible = is_mob and show_next
	if show_next:
		_next_lbl.text = "→%s%ds" % [next_t.left(2), maxi(1, int(ceilf(sec)))]
		_title_lbl.size.x = 150.0 if is_mob else 100.0
	else:
		_title_lbl.size.x = 250.0 if is_mob else 166.0

	var def := WeatherCatalog.get_primary_def(primary)
	var ipath := str(def.get("icon", ""))
	if primary == "clear" and overlay != "none":
		ipath = str(WeatherCatalog.get_overlay_def(overlay).get("icon", "res://assets/weather/icon_haze_fog.png"))
	if ipath == "":
		ipath = "res://assets/weather/icon_clear.png"
	var tx := VisualAssets.get_texture(ipath)
	_icon.texture = tx
	_icon.visible = tx != null

	var temp := int(round(float(st.get("ambient_temp", 22.0))))
	var ov_txt := (" · 附加：%s" % str(WeatherCatalog.get_overlay_def(overlay).get("name", ""))) if overlay != "none" else ""
	var nxt_txt := ("\n即将转变为：%s（约 %d 秒）" % [next_t, maxi(1, int(ceilf(sec)))]) if (sec > 0.0 and next_t != "") else ""
	tooltip_text = "【%s%s】气温 %d°C%s\n%s%s" % [tod_tag, title if scene_override == "" else scene_override, temp, ov_txt, str(def.get("desc", "")), nxt_txt]
	if _fest_panel != null and _fest_lbl != null:
		var bi := BiomeEnvRuntime.get_banner_info(self)
		_fest_panel.visible = bool(bi.get("visible", false))
		if _fest_panel.visible:
			_fest_lbl.text = str(bi.get("text", ""))
			_fest_lbl.add_theme_color_override("font_color", bi.get("accent", Color.WHITE) as Color)
			_fest_panel.tooltip_text = str(bi.get("tooltip", ""))


func _get_waterworld_scene_label(primary: String, tod: String) -> String:
	if primary != "clear" or not SecretSeedService.has_rule("waterworld") or not is_inside_tree():
		return ""
	var grid := get_tree().get_first_node_in_group("grid_manager") as GridManager
	if grid == null:
		return ""
	var is_n := (tod == "night") or WaterUnitVisualHelper.is_night_scene(self)
	if WaterUnitVisualHelper.is_waterpark_roof(grid):
		return "月夜水上乐园" if is_n else "屋顶水上乐园"
	if bool(grid.get_meta("waterworld_full_pool", false)):
		return "月光水庭" if is_n else "洪水后院"
	return ""
