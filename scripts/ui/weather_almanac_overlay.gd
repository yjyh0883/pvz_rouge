extends CanvasLayer
class_name WeatherAlmanacOverlay



const FILTERS: = [
	{"id": "all", "label": "全部"}, 
	{"id": "warm", "label": "晴暖"}, 
	{"id": "storm", "label": "风雨雷"}, 
	{"id": "cold", "label": "冰雪雹"}, 
	{"id": "fog", "label": "雾霾"}, 
]

const WEATHER_ORDER: Array[Dictionary] = [
	{"id": "clear", "kind": "primary", "cat": "warm", "always_unlocked": true, "tips": "标准环境，阳光与植物状态稳定，可正常发育铺场。"}, 
	{"id": "heatwave", "kind": "primary", "cat": "warm", "always_unlocked": false, "tips": "向日葵/金盏花产阳+20%、间隔×0.85；非火/日耀植物会触发烧根(-2.5%/s)，可用花盆、保护伞遮阴或种在阳光砖上免疫。"}, 
	{"id": "overcast", "kind": "primary", "cat": "storm", "always_unlocked": false, "tips": "天阳略慢、菌菇成长加快；通常是降雨、雷暴或降雪的前兆，提前备好防潮或防寒植物。"}, 
	{"id": "rain", "kind": "primary", "cat": "storm", "always_unlocked": false, "tips": "持续降雨产生水坑(浅水减速、深水沤根)；可用睡莲/花盆承托，水生植物加速，阵风会偏转直线弹道。"}, 
	{"id": "thunderstorm", "kind": "primary", "cat": "storm", "always_unlocked": false, "tips": "停天阳并大幅降暗；落雷优先劈向金属甲僵尸(水坑内 1.5× 感电)。推荐路灯花照明、磁力菇引雷吸能。"}, 
	{"id": "snow", "kind": "primary", "cat": "cold", "always_unlocked": false, "tips": "冰系伤害+15%且减速延长；常规植物攻速-10%，可用火炬树桩或火爆辣椒行暖抵消。"}, 
	{"id": "blizzard", "kind": "primary", "cat": "cold", "always_unlocked": false, "tips": "极寒冻伤无热源常规植物并概率结冰；推荐火炬树桩供暖，或利用寒冰射手/冰瓜打爆发增伤。"}, 
	{"id": "hail", "kind": "primary", "cat": "cold", "always_unlocked": false, "tips": "冷锋冰雹砸击无防植物与无甲僵尸；叶子保护伞 3×3 挡雹，坚果/花盆与地下植物耐受更高。"}, 
	{"id": "haze_fog", "kind": "overlay", "cat": "fog", "always_unlocked": false, "tips": "右侧视野被轻雾遮蔽；路灯花/火炬/三叶草可破雾，菌菇与透视植物不受视野影响。"}, 
	{"id": "dense_fog", "kind": "overlay", "cat": "fog", "always_unlocked": false, "tips": "右侧大范围视野归零；优先布置路灯花、三叶草或大喷菇/杨桃等穿透索敌植物。"}, 
]

var _filter_id: String = "all"
var _selected_id: String = "clear"
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _card_btns: Dictionary = {}
var _detail_icon: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_stats: Label = null
var _detail_body: RichTextLabel = null


static func open(parent: Node, target_layer: int = 60) -> WeatherAlmanacOverlay:
	if parent == null:
		return null
	var ov: = WeatherAlmanacOverlay.new()
	ov.layer = target_layer
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(ov)
	return ov


static func is_weather_unlocked(weather_id: String) -> bool:
	if weather_id == "clear":
		return true
	return SaveService.has_seen_hint("weather_" + weather_id)


static func get_entry_def(weather_id: String) -> Dictionary:
	for e in WEATHER_ORDER:
		if str(e["id"]) == weather_id:
			return e
	return WEATHER_ORDER[0]


func _init() -> void :
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void :
	_build_ui()
	set_filter("all")
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: queue_free()


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func set_filter(fid: String) -> void :
	_filter_id = fid
	for k in _filter_btns:
		var b: Button = _filter_btns[k]
		b.modulate = Color(1.0, 0.94, 0.56) if k == fid else Color(0.88, 0.9, 0.88)
	_refresh_grid()
	var ids: = get_filtered_ids()
	if not ids.is_empty():
		select_weather(_selected_id if (_selected_id in ids) else ids[0])


func get_filtered_ids() -> Array[String]:
	var out: Array[String] = []
	for e in WEATHER_ORDER:
		if _filter_id == "all" or str(e["cat"]) == _filter_id:
			out.append(str(e["id"]))
	return out


func select_weather(wid: String) -> void :
	_selected_id = wid
	for k in _card_btns:
		var b: Button = _card_btns[k]
		var sel: bool = (k == wid)
		var sb: = VisualAssets.make_wood_panel_style(
			Color(0.28, 0.22, 0.1, 0.98) if sel else Color(0.14, 0.1, 0.06, 0.92), 
			Color(0.98, 0.84, 0.3, 1.0) if sel else Color(0.46, 0.34, 0.16, 0.85)
		)
		sb.set_border_width_all(3 if sel else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(wid)


func _build_ui() -> void :
	var dim: = ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78);add_child(dim)
	var win: = Panel.new();win.position = Vector2(96, 48);win.size = Vector2(1088, 624)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.98), Color(0.76, 0.56, 0.24, 1.0)))
	add_child(win)

	var unlocked_cnt: = 0
	for e in WEATHER_ORDER:
		if is_weather_unlocked(str(e["id"])): unlocked_cnt += 1
	AlmanacNavBar.attach(win, self, "weather", "res://assets/weather/icon_clear.png", "天气图鉴 · %d/%d" % [unlocked_cnt, WEATHER_ORDER.size()])

	var fbar: = HBoxContainer.new();fbar.position = Vector2(22, 54);fbar.size = Vector2(560, 34)
	fbar.add_theme_constant_override("separation", 6);win.add_child(fbar)
	for f in FILTERS:
		var fid: = str(f["id"])
		var btn: = Button.new();btn.custom_minimum_size = Vector2(86, 32)
		btn.text = str(f["label"]);btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 14, 16))
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);set_filter(fid))
		fbar.add_child(btn);_filter_btns[fid] = btn

	var left_bg: = Panel.new();left_bg.position = Vector2(20, 96);left_bg.size = Vector2(560, 506)
	left_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.1, 0.08, 0.04, 0.92), Color(0.45, 0.34, 0.16, 0.9)))
	win.add_child(left_bg)
	var scroll: = ScrollContainer.new();scroll.position = Vector2(10, 10);scroll.size = Vector2(540, 486)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED;left_bg.add_child(scroll)
	_grid = GridContainer.new();_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10);_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	var right_bg: = Panel.new();right_bg.position = Vector2(596, 54);right_bg.size = Vector2(472, 548)
	right_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.95), Color(0.6, 0.45, 0.2, 0.95)))
	win.add_child(right_bg)
	_detail_icon = TextureRect.new();_detail_icon.position = Vector2(20, 18);_detail_icon.size = Vector2(88, 88)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_bg.add_child(_detail_icon)
	_detail_name = _make_lbl(right_bg, Vector2(120, 18), Vector2(332, 34), 22, Color(1.0, 0.92, 0.42), true)
	_detail_tags = _make_lbl(right_bg, Vector2(120, 54), Vector2(332, 44), 13, Color(0.58, 0.9, 1.0), false)
	_detail_stats = _make_lbl(right_bg, Vector2(20, 110), Vector2(432, 52), 13, Color(0.92, 0.92, 0.86), false)
	_detail_tags.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _detail_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body = RichTextLabel.new();_detail_body.position = Vector2(20, 170);_detail_body.size = Vector2(432, 358)
	_detail_body.bbcode_enabled = true;FontStyles.apply_richtext(_detail_body, 16, 17)
	_detail_body.add_theme_color_override("default_color", Color(0.95, 0.93, 0.86));right_bg.add_child(_detail_body)


func _add_top_btn(win: Panel, pos: Vector2, sz: Vector2, text: String, fsize: int, action: Callable, active: bool = false) -> void :
	var btn: = Button.new();btn.position = pos;btn.size = sz
	btn.text = text;btn.add_theme_font_size_override("font_size", FontStyles.sz(fsize, 15, maxi(18, fsize + 3)))
	VisualAssets.apply_stone_button_style(btn)
	if active: btn.modulate = Color(1.0, 0.94, 0.56)
	btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);action.call())
	win.add_child(btn)


func _make_lbl(parent: Control, pos: Vector2, sz: Vector2, fsize: int, col: Color, is_title: bool) -> Label:
	var lbl: = Label.new();lbl.position = pos;lbl.size = sz
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(fsize, 15, maxi(18, fsize + 3)));lbl.add_theme_color_override("font_color", col)
	if is_title: FontStyles.apply_title(lbl)
	else: FontStyles.apply_body(lbl)
	parent.add_child(lbl);return lbl


func _switch_to_plants() -> void :
	var p: = get_parent()
	if p != null:
		var pv: = PlantAlmanacOverlay.new()
		pv.layer = layer;pv.process_mode = Node.PROCESS_MODE_ALWAYS
		p.add_child(pv)
	queue_free()


func _switch_to_zombies() -> void :
	var p: = get_parent()
	if p != null:
		ZombieAlmanacOverlay.open(p, layer)
	queue_free()


func _get_raw_def(wid: String, kind: String) -> Dictionary:
	return WeatherCatalog.get_overlay_def(wid) if kind == "overlay" else WeatherCatalog.get_primary_def(wid)


func _refresh_grid() -> void :
	for c in _grid.get_children():
		c.queue_free()
	_card_btns.clear()
	for wid in get_filtered_ids():
		var e: = get_entry_def(wid)
		var def: = _get_raw_def(wid, str(e["kind"]))
		var unlocked: = is_weather_unlocked(wid)
		var btn: = Button.new();btn.custom_minimum_size = Vector2(124, 126);btn.flat = false
		btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);select_weather(wid))
		var tex: = TextureRect.new();tex.position = Vector2(28, 12);tex.size = Vector2(68, 68)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = VisualAssets.get_texture(str(def.get("icon", "res://assets/weather/icon_clear.png")))
		tex.modulate = Color.WHITE if unlocked else Color(0.55, 0.58, 0.62, 0.78)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE;btn.add_child(tex)
		var lbl: = Label.new();lbl.position = Vector2(4, 84);lbl.size = Vector2(116, 20)
		lbl.text = str(def.get("name", wid));lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 14, 16));lbl.clip_text = true;lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84) if unlocked else Color(0.7, 0.72, 0.74))
		btn.add_child(lbl)
		if unlocked:
			var st_lbl: = Label.new();st_lbl.position = Vector2(4, 104);st_lbl.size = Vector2(116, 16)
			st_lbl.text = "已收录"
			st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			st_lbl.add_theme_font_size_override("font_size", FontStyles.sz(10, 14, 16));lbl.clip_text = true;lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			st_lbl.add_theme_color_override("font_color", Color(0.52, 0.94, 0.56))
			btn.add_child(st_lbl)
		else:
			UiLockIconHelper.set_node_lock_icon(btn, true, Vector2(100, 6), 16.0)
		_grid.add_child(btn);_card_btns[wid] = btn


func _render_detail(wid: String) -> void :
	var e: = get_entry_def(wid)
	var kind: = str(e["kind"])
	var def: = _get_raw_def(wid, kind)
	var unlocked: = is_weather_unlocked(wid)
	_detail_icon.texture = VisualAssets.get_texture(str(def.get("icon", "res://assets/weather/icon_clear.png")))
	_detail_icon.self_modulate = Color.WHITE if unlocked else Color(0.72, 0.74, 0.78, 0.9)
	UiLockIconHelper.set_node_lock_icon(_detail_icon, not unlocked, Vector2(60, 60), 22.0)
	_detail_name.text = str(def.get("name", wid))
	var kind_lbl: = "叠加雾霾" if kind == "overlay" else "主天气"
	_detail_tags.text = ("[%s]  [已收录]" % kind_lbl) if unlocked else ("[%s]" % kind_lbl)
	var exp_pct: = int(round(float(def.get("exp_bonus", 0.0)) * 100.0))
	if kind == "overlay":
		var rho_pct: = int(round(float(def.get("rho", 0.0)) * 100.0))
		_detail_stats.text = "雾%d%%  经验+%d%%" % [rho_pct, exp_pct]
		_detail_body.text = "[color=#FFE484]【视野影响】[/color]\n起始遮蔽 %d%% → 终末 %d%%  最低可见 %d%%\n\n[color=#8CE8FF]【应对建议】[/color]\n%s" % [
			int(round(float(def.get("d_start", 0.2)) * 100.0)), 
			int(round(float(def.get("d_end", 1.0)) * 100.0)), 
			int(round(float(def.get("v_min", 0.0)) * 100.0)), 
			str(e["tips"]), 
		]
	else:
		var t_day: = int(round(float(def.get("temp_day", 20.0))))
		var t_night: = int(round(float(def.get("temp_night", 15.0))))
		var sun_m: = float(def.get("sky_sun_mult", 1.0))
		var sun_txt: = "停天阳" if sun_m <= 0.01 else ("天阳×%.2f" % sun_m)
		var wind_pct: = int(round(float(def.get("wind", 0.0)) * 100.0))
		_detail_stats.text = "%d°C/%d°C  %s\n风力%d%%  经验+%d%%" % [t_day, t_night, sun_txt, wind_pct, exp_pct]
		_detail_body.text = "[color=#FFE484]【机制描述】[/color]\n%s\n\n[color=#8CE8FF]【应对建议】[/color]\n%s" % [str(def.get("desc", "")), str(e["tips"])]
