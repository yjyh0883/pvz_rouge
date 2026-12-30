extends CanvasLayer
class_name WeatherAlmanacOverlay

## 天气图鉴（浅蓝晴雨底卡让暗色雷暴/浓雾清晰可见 + 羊皮纸详情与 2×2 指标卡）

const OVERLAY_NAME := "WeatherAlmanacOverlay"
const FILTERS := [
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
	{"id": "flood_rain", "kind": "primary", "cat": "storm", "always_unlocked": false, "tips": "一幕F7+：深水0~1行/浅水2~3格，水怪10%，水生攻速+10%。二幕F13+：1行/3~5格，15%，+10%。三幕F25+：1~2行/4~6格，20%，+15%。深水战前确定，开局左侧自动刷新荷叶；战中将先预警浅水坑。"},
	{"id": "thunderstorm", "kind": "primary", "cat": "storm", "always_unlocked": false, "tips": "停天阳并大幅降暗；落雷优先劈向金属甲僵尸(水坑内 1.5× 感电)。推荐路灯花照明、磁力菇引雷吸能。"},
	{"id": "snow", "kind": "primary", "cat": "cold", "always_unlocked": false, "tips": "冰系伤害+15%且减速延长；常规植物攻速-10%，可用火炬树桩或火爆辣椒行暖抵消。"},
	{"id": "blizzard", "kind": "primary", "cat": "cold", "always_unlocked": false, "tips": "极寒冻伤无热源常规植物并概率结冰；推荐火炬树桩供暖，或利用寒冰射手/冰瓜打爆发增伤。"},
	{"id": "hail", "kind": "primary", "cat": "cold", "always_unlocked": false, "tips": "冷锋冰雹砸击无防植物与无甲僵尸；叶子保护伞 3×3 挡雹，坚果/花盆与地下植物耐受更高。"},
	{"id": "haze_fog", "kind": "overlay", "cat": "fog", "always_unlocked": false, "tips": "右侧视野被轻雾遮蔽；路灯花/火炬/三叶草可破雾，菌菇与透视植物不受视野影响。"},
	{"id": "dense_fog", "kind": "overlay", "cat": "fog", "always_unlocked": false, "tips": "右侧大范围视野归零；优先布置路灯花、三叶草或大喷菇/杨桃等穿透索敌植物。"},
]

const CAT_BACKDROPS := {
	"warm": {"bg": Color(0.95, 0.91, 0.72), "bd": Color(0.80, 0.62, 0.18)},
	"storm": {"bg": Color(0.79, 0.88, 0.96), "bd": Color(0.32, 0.54, 0.78)},
	"cold": {"bg": Color(0.82, 0.92, 0.98), "bd": Color(0.38, 0.68, 0.86)},
	"fog": {"bg": Color(0.84, 0.87, 0.90), "bd": Color(0.46, 0.54, 0.62)},
}

var _filter_id: String = "all"
var _selected_id: String = "clear"
var _initial_weather_id: String = ""
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _scroll: ScrollContainer = null
var _card_btns: Dictionary = {}
var _right_bg: Panel = null
var _icon_bg: Panel = null
var _detail_icon: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_body: RichTextLabel = null


static func open(parent: Node, target_layer: int = 60, initial_weather_id: String = "") -> WeatherAlmanacOverlay:
	if parent == null:
		return null
	var existing := parent.get_node_or_null(OVERLAY_NAME)
	if existing != null and is_instance_valid(existing):
		parent.remove_child(existing)
		existing.queue_free()
	var ov := WeatherAlmanacOverlay.new()
	ov.name = OVERLAY_NAME
	ov.layer = target_layer
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov._initial_weather_id = initial_weather_id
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


func _init() -> void:
	name = OVERLAY_NAME
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	set_filter("all")
	if _initial_weather_id != "":
		select_weather(_initial_weather_id)
	AlmanacLayoutHelper.attach_resize_listener(self, _rebuild_preserve_state)


func on_display_adapt_changed() -> void:
	_rebuild_preserve_state()


func _rebuild_preserve_state() -> void:
	var saved_scroll := _scroll.scroll_vertical if (_scroll != null and is_instance_valid(_scroll)) else 0
	for ch: Node in get_children():
		remove_child(ch); ch.queue_free()
	_filter_btns.clear(); _card_btns.clear()
	_build_ui(); set_filter(_filter_id)
	if _scroll != null and is_instance_valid(_scroll): _scroll.scroll_vertical = saved_scroll


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not MobileViewportHelper.is_back_consumed_this_frame():
		MobileViewportHelper.mark_back_consumed()
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func set_filter(fid: String) -> void:
	_filter_id = fid
	for k: Variant in _filter_btns:
		AlmanacStyleHelper.apply_filter_btn_style(_filter_btns[k] as Button, str(k) == fid, false)
	_refresh_grid()
	var ids := get_filtered_ids()
	if not ids.is_empty():
		select_weather(_selected_id if (_selected_id in ids) else ids[0])


func get_filtered_ids() -> Array[String]:
	var out: Array[String] = []
	for e in WEATHER_ORDER:
		if _filter_id == "all" or str(e["cat"]) == _filter_id:
			out.append(str(e["id"]))
	return out


func select_weather(wid: String) -> void:
	_selected_id = wid
	for k: Variant in _card_btns:
		var b := _card_btns[k] as Button
		var sel := (str(k) == wid)
		var sb := AlmanacBookHelper.make_card_box_style(sel, Color(0.38, 0.28, 0.12, 0.98) if sel else Color(0.24, 0.18, 0.11, 0.96), Color(0.56, 0.42, 0.20, 0.90))
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(wid)


func _build_ui() -> void:
	var shell := AlmanacBookHelper.build_book_shell(self, 0.42)
	var win := shell["win"] as Panel
	_scroll = shell["scroll"] as ScrollContainer
	_right_bg = shell["right_bg"] as Panel
	var fbar_rect := shell["fbar_rect"] as Rect2
	AlmanacNavBar.attach(win, self, "weather", "res://assets/weather/icon_clear.png", "郊区图鉴")

	var fbar := HBoxContainer.new()
	fbar.position = fbar_rect.position
	fbar.size = fbar_rect.size
	fbar.add_theme_constant_override("separation", 8)
	win.add_child(fbar)
	for f_v: Variant in FILTERS:
		var f := f_v as Dictionary
		var fid := str(f["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(92.0, fbar_rect.size.y)
		btn.text = str(f["label"])
		btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_filter(fid))
		fbar.add_child(btn); _filter_btns[fid] = btn

	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(_grid)

	var rw := _right_bg.size.x
	_icon_bg = AlmanacBookHelper.make_backdrop_panel(_right_bg, Vector2(18, 16), Vector2(98, 98), Color(0.82, 0.90, 0.96), Color(0.32, 0.54, 0.78), 10)
	_detail_icon = TextureRect.new()
	_detail_icon.position = Vector2(26, 24); _detail_icon.size = Vector2(82, 82)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_right_bg.add_child(_detail_icon)
	_detail_name = AlmanacBookHelper.make_paper_lbl(_right_bg, Vector2(130, 22), Vector2(rw - 148.0, 36), "", 24, AlmanacBookHelper.INK_PAPER, true)
	_detail_tags = AlmanacBookHelper.make_paper_lbl(_right_bg, Vector2(130, 60), Vector2(rw - 148.0, 44), "", 14, Color(0.18, 0.42, 0.62), false, true)
	_detail_body = AlmanacBookHelper.make_paper_richtext(_right_bg, Vector2(18, 240), Vector2(rw - 36.0, _right_bg.size.y - 254.0), 16, 17)


func _get_raw_def(wid: String, kind: String) -> Dictionary:
	return WeatherCatalog.get_overlay_def(wid) if kind == "overlay" else WeatherCatalog.get_primary_def(wid)


func _refresh_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_card_btns.clear()
	var mob := PlatformProfile.is_mobile()
	var gm := AlmanacLayoutHelper.compute_grid_metrics(_scroll.size.x, mob, 144.0, 134.0, 8.0, 132.0)
	_grid.columns = int(gm["cols"])
	var cw := float(gm["card_w"])
	var ch := float(gm["card_h"])
	var art_h := maxf(68.0, ch - (58.0 if mob else 54.0))
	for wid in get_filtered_ids():
		var e := get_entry_def(wid)
		var def := _get_raw_def(wid, str(e["kind"]))
		var unlocked := is_weather_unlocked(wid)
		var pal := (CAT_BACKDROPS.get(str(e["cat"]), CAT_BACKDROPS["storm"]) as Dictionary)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(cw, ch); btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); select_weather(wid))
		AlmanacBookHelper.make_backdrop_panel(btn, Vector2(8, 7), Vector2(cw - 16.0, art_h), (pal["bg"] as Color) if unlocked else Color(0.76, 0.80, 0.86), (pal["bd"] as Color) if unlocked else Color(0.46, 0.50, 0.58), 8)
		var tex := TextureRect.new()
		tex.position = Vector2(20, 11); tex.size = Vector2(cw - 40.0, art_h - 8.0)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = VisualAssets.get_texture(str(def.get("icon", "res://assets/weather/icon_clear.png")))
		tex.modulate = Color.WHITE if unlocked else Color(0.84, 0.88, 0.94, 0.96)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn.add_child(tex)
		var lbl := Label.new()
		lbl.position = Vector2(4, 10.0 + art_h); lbl.size = Vector2(cw - 8.0, 26)
		lbl.text = str(def.get("name", wid))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19) if mob else FontStyles.sz(13, 14, 16))
		lbl.add_theme_constant_override("outline_size", 2); lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84) if unlocked else Color(0.84, 0.88, 0.92))
		FontStyles.apply_body(lbl); btn.add_child(lbl)
		if unlocked:
			var st_lbl := Label.new()
			st_lbl.position = Vector2(4, 34.0 + art_h); st_lbl.size = Vector2(cw - 8.0, 22)
			st_lbl.text = "已收录"; st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			st_lbl.add_theme_font_size_override("font_size", FontStyles.sz(11, 14, 16))
			st_lbl.add_theme_color_override("font_color", Color(0.58, 0.98, 0.62))
			st_lbl.add_theme_constant_override("outline_size", 1)
			st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn.add_child(st_lbl)
		else:
			UiLockIconHelper.set_node_lock_icon(btn, true, Vector2(cw - 32.0, 9.0), 22.0 if mob else 18.0)
		_grid.add_child(btn); _card_btns[wid] = btn


func _render_detail(wid: String) -> void:
	var e := get_entry_def(wid)
	var kind := str(e["kind"])
	var def := _get_raw_def(wid, kind)
	var unlocked := is_weather_unlocked(wid)
	var pal := (CAT_BACKDROPS.get(str(e["cat"]), CAT_BACKDROPS["storm"]) as Dictionary)
	_icon_bg.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(pal["bg"] as Color, pal["bd"] as Color, 2, 10))
	_detail_icon.texture = VisualAssets.get_texture(str(def.get("icon", "res://assets/weather/icon_clear.png")))
	_detail_icon.self_modulate = Color.WHITE if unlocked else Color(0.84, 0.88, 0.94, 0.96)
	UiLockIconHelper.set_node_lock_icon(_detail_icon, not unlocked, Vector2(56, 56), 24.0)
	_detail_name.text = str(def.get("name", wid))
	var kind_lbl := "叠加雾霾" if kind == "overlay" else "主天气"
	_detail_tags.text = ("[%s] / [已收录]" % kind_lbl) if unlocked else ("[%s]" % kind_lbl)
	var exp_pct := int(round(float(def.get("exp_bonus", 0.0)) * 100.0))
	if kind == "overlay":
		AlmanacBookHelper.make_metric_grid(_right_bg, Vector2(18, 122), Vector2(_right_bg.size.x - 36.0, 108), [
			{"label": "雾霾浓度", "value": "%d%%" % int(round(float(def.get("rho", 0.0)) * 100.0)), "color": Color(0.24, 0.34, 0.46)},
			{"label": "起始遮蔽", "value": "%d%%" % int(round(float(def.get("d_start", 0.2)) * 100.0)), "color": AlmanacBookHelper.INK_PAPER},
			{"label": "最低可见", "value": "%d%%" % int(round(float(def.get("v_min", 0.0)) * 100.0)), "color": Color(0.56, 0.22, 0.16)},
			{"label": "经验加成", "value": "+%d%%" % exp_pct, "color": Color(0.16, 0.48, 0.18)},
		])
		_detail_body.text = "[color=#7A3F00]【视野影响】[/color]\n起始遮蔽 %d%% → 终末 %d%%（最低可见 %d%%）\n\n[color=#1B5E7A]【应对建议】[/color]\n%s" % [
			int(round(float(def.get("d_start", 0.2)) * 100.0)),
			int(round(float(def.get("d_end", 1.0)) * 100.0)),
			int(round(float(def.get("v_min", 0.0)) * 100.0)),
			str(e["tips"]),
		]
	else:
		var t_day := int(round(float(def.get("temp_day", 20.0))))
		var t_night := int(round(float(def.get("temp_night", 15.0))))
		var sun_m := float(def.get("sky_sun_mult", 1.0))
		var sun_txt := "停天阳" if sun_m <= 0.01 else ("×%.2f" % sun_m)
		var wind_pct := int(round(float(def.get("wind", 0.0)) * 100.0))
		AlmanacBookHelper.make_metric_grid(_right_bg, Vector2(18, 122), Vector2(_right_bg.size.x - 36.0, 108), [
			{"label": "昼夜温度", "value": "%d°C / %d°C" % [t_day, t_night], "color": Color(0.62, 0.30, 0.06)},
			{"label": "自然阳光", "value": sun_txt, "color": Color(0.58, 0.40, 0.02)},
			{"label": "风力影响", "value": "%d%%" % wind_pct, "color": Color(0.18, 0.42, 0.62)},
			{"label": "经验加成", "value": "+%d%%" % exp_pct, "color": Color(0.16, 0.48, 0.18)},
		])
		_detail_body.text = "[color=#7A3F00]【机制描述】[/color]\n%s\n\n[color=#1B5E7A]【应对建议】[/color]\n%s" % [str(def.get("desc", "")), str(e["tips"])]
