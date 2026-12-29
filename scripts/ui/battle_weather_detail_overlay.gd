extends CanvasLayer
class_name BattleWeatherDetailOverlay

## 本关独立天气详情弹窗（仅展示当前关卡生效的天气与机制/应对说明，不含全图鉴列表）

const OVERLAY_NAME := "BattleWeatherDetailOverlay"

var _node: MapNode = null
var _weather_ids: Array[String] = []


static func open(parent: Node, node: MapNode, target_layer: int = 98) -> BattleWeatherDetailOverlay:
	if parent == null or node == null:
		return null
	var existing := parent.get_node_or_null(OVERLAY_NAME)
	if existing != null and is_instance_valid(existing):
		parent.remove_child(existing)
		existing.queue_free()
	var ov := BattleWeatherDetailOverlay.new()
	ov.name = OVERLAY_NAME
	ov.layer = target_layer
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov._node = node
	ov._weather_ids = MapWeatherIntelHelper.get_node_weather_ids(node)
	parent.add_child(ov)
	return ov


func get_weather_ids() -> Array[String]:
	return _weather_ids


func _init() -> void:
	name = OVERLAY_NAME
	layer = 98
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not MobileViewportHelper.is_back_consumed_this_frame():
		MobileViewportHelper.mark_back_consumed()
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _close() -> void:
	queue_free()


func _get_weather_meta(wid: String) -> Dictionary:
	var is_overlay := (wid in ["haze_fog", "dense_fog"])
	var is_biome := BiomeEnvCatalog.is_biome_weather(wid)
	var def := WeatherCatalog.get_overlay_def(wid) if is_overlay else WeatherCatalog.get_primary_def(wid)
	var entry := WeatherAlmanacOverlay.get_entry_def(wid)
	var cat := str(entry.get("cat", "storm")) if str(entry.get("id", "")) == wid else "storm"
	var tips := str(entry.get("tips", "")) if str(entry.get("id", "")) == wid else ""
	if is_biome and tips == "":
		tips = BiomeEnvCatalog.get_tactical_tip(_node)
	var kind := "overlay" if is_overlay else ("biome" if is_biome else "primary")
	return {"id": wid, "kind": kind, "cat": cat, "def": def, "tips": tips}


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "DimOverlay"
	backdrop.color = Color(0.05, 0.04, 0.03, 0.62)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_close()
	)
	add_child(backdrop)

	var multi := _weather_ids.size() > 1
	var mob := PlatformProfile.is_mobile()
	var win_w := 620.0
	var win_h := (524.0 if mob else 508.0) if multi else (436.0 if mob else 420.0)
	var win := Panel.new()
	win.name = "WeatherDetailWin"
	win.position = Vector2((1280.0 - win_w) * 0.5, (720.0 - win_h) * 0.5)
	win.size = Vector2(win_w, win_h)
	win.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(win)

	var titles: Array[String] = []
	for wid in _weather_ids:
		if MapWeatherIntelHelper.is_weather_detail_unlocked(wid):
			var m := _get_weather_meta(wid)
			var d := m["def"] as Dictionary
			titles.append(str(d.get("name", wid)))
		else:
			titles.append("?")
	var title_lbl := PvzSeedPacketHelper.make_ink_lbl(
		"本关天气 · %s" % " / ".join(titles),
		FontStyles.sz(20, 22, 24),
		Color(1.0, 0.93, 0.56),
		HORIZONTAL_ALIGNMENT_LEFT,
		false,
		true
	)
	title_lbl.name = "TitleLabel"
	title_lbl.position = Vector2(22.0, 12.0)
	title_lbl.size = Vector2(win_w - 86.0, 34.0)
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	win.add_child(title_lbl)
	AlmanacBookHelper.make_close_button(win, Vector2(win_w - 56.0, 9.0), _close, 42.0)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(18.0, 56.0)
	scroll.size = Vector2(win_w - 36.0, win_h - 74.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	win.add_child(scroll)
	TouchScrollGestureController.attach(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	scroll.add_child(vbox)

	var card_w := win_w - 42.0
	for wid in _weather_ids:
		vbox.add_child(_build_weather_card(wid, card_w))


func _build_weather_card(wid: String, card_w: float) -> Panel:
	var meta := _get_weather_meta(wid)
	var kind := str(meta["kind"])
	var def := meta["def"] as Dictionary
	var tips := str(meta["tips"])
	var unlocked: bool = MapWeatherIntelHelper.is_weather_detail_unlocked(wid)
	var mob := PlatformProfile.is_mobile()
	var pal := (WeatherAlmanacOverlay.CAT_BACKDROPS.get(str(meta["cat"]), WeatherAlmanacOverlay.CAT_BACKDROPS["storm"]) as Dictionary)

	var card_h := 348.0 if mob else (334.0 if _weather_ids.size() == 1 else 318.0)
	if wid == "flood_rain": card_h += 130.0
	var grid_h := 104.0 if mob else 88.0
	var rtl_y := 228.0 if mob else 212.0
	var card := Panel.new()
	card.name = "WeatherCard_%s" % wid
	card.set_meta("weather_unlocked", unlocked)
	card.custom_minimum_size = Vector2(card_w, card_h)
	card.size = Vector2(card_w, card_h)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", AlmanacBookHelper.make_parchment_card_style(Color(0.95, 0.90, 0.76, 0.99), AlmanacBookHelper.PAPER_CARD_BD, 2))

	var ico_bg_c: Color = (pal["bg"] as Color) if unlocked else Color(0.76, 0.80, 0.86)
	var ico_bd_c: Color = (pal["bd"] as Color) if unlocked else Color(0.46, 0.50, 0.58)
	var ico_box := AlmanacBookHelper.make_backdrop_panel(card, Vector2(18.0, 16.0), Vector2(88.0, 88.0), ico_bg_c, ico_bd_c, 10)
	if unlocked:
		var icon := TextureRect.new()
		icon.position = Vector2(25.0, 23.0)
		icon.size = Vector2(74.0, 74.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = VisualAssets.get_texture(str(def.get("icon", "res://assets/weather/icon_clear.png")))
		card.add_child(icon)
	else:
		var q_lbl := Label.new()
		q_lbl.name = "MysteryMark"
		q_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		q_lbl.text = "?"
		q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		FontStyles.apply_title(q_lbl)
		q_lbl.add_theme_font_size_override("font_size", 44)
		q_lbl.add_theme_color_override("font_color", Color(0.24, 0.28, 0.36))
		q_lbl.add_theme_constant_override("outline_size", 0)
		ico_box.add_child(q_lbl)
		UiLockIconHelper.set_node_lock_icon(ico_box, true, Vector2(64.0, 4.0), 20.0)

	var name_txt := str(def.get("name", wid)) if unlocked else "?"
	var name_lbl := AlmanacBookHelper.make_paper_lbl(card, Vector2(122.0, 22.0), Vector2(card_w - 140.0, 36.0), name_txt, 24, AlmanacBookHelper.INK_PAPER, true)
	name_lbl.name = "WeatherNameLabel"
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var kind_lbl := "叠加雾霾" if kind == "overlay" else ("主题气候" if kind == "biome" else "主天气")
	AlmanacBookHelper.make_paper_lbl(card, Vector2(122.0, 60.0), Vector2(card_w - 140.0, 30.0), "[%s]" % kind_lbl, 15, Color(0.18, 0.42, 0.62), false, false)

	var metrics: Array = []
	var body_txt := ""
	if not unlocked:
		if kind == "overlay":
			metrics = [
				{"label": "雾霾浓度", "value": "?", "color": AlmanacBookHelper.INK_PAPER_MUTED},
				{"label": "起始遮蔽", "value": "?", "color": AlmanacBookHelper.INK_PAPER_MUTED},
				{"label": "最低可见", "value": "?", "color": AlmanacBookHelper.INK_PAPER_MUTED},
				{"label": "经验加成", "value": "?", "color": AlmanacBookHelper.INK_PAPER_MUTED},
			]
		else:
			metrics = [
				{"label": "昼夜温度", "value": "?", "color": AlmanacBookHelper.INK_PAPER_MUTED},
				{"label": "自然阳光", "value": "?", "color": AlmanacBookHelper.INK_PAPER_MUTED},
				{"label": "风力影响", "value": "?", "color": AlmanacBookHelper.INK_PAPER_MUTED},
				{"label": "经验加成", "value": "?", "color": AlmanacBookHelper.INK_PAPER_MUTED},
			]
		body_txt = "[color=#7A3F00]【机制描述】[/color]\n?\n\n[color=#1B5E7A]【应对建议】[/color]\n遭遇该天气并解锁天气图鉴后显示详情。"
	elif wid == "flood_rain":
		var plan := FloodWeatherService.get_plan(_node.env_hazard)
		metrics = [
			{"label": "深水道", "value": "%d行" % (plan.get("deep_rows", []) as Array).size(), "color": Color(0.18, 0.42, 0.62)},
			{"label": "浅水坑", "value": "%d格" % (plan.get("shallow_cells", []) as Array).size(), "color": Color(0.18, 0.42, 0.62)},
			{"label": "水路怪比率", "value": "%d%%" % (roundi(float(plan.get("spawn_rate", 0.0)) * 100.0) if not (plan.get("deep_rows", []) as Array).is_empty() else 0), "color": AlmanacBookHelper.INK_PAPER},
			{"label": "水生攻速", "value": "+%d%%" % roundi((float(plan.get("aquatic_speed_mult", 1.0)) - 1.0) * 100.0), "color": Color(0.16, 0.48, 0.18)},
		]
		body_txt = "[color=#7A3F00]【本关预告】[/color]\n%s\n深水道战前确定并预铺睡莲，无睡莲卡时自动补木筏；浅水坑先预警后形成。" % FloodWeatherService.describe_plan(_node.env_hazard)
	elif kind == "overlay":
		var exp_pct := int(round(float(def.get("exp_bonus", 0.0)) * 100.0))
		var d_s := int(round(float(def.get("d_start", 0.2)) * 100.0))
		var d_e := int(round(float(def.get("d_end", 1.0)) * 100.0))
		var v_m := int(round(float(def.get("v_min", 0.0)) * 100.0))
		metrics = [
			{"label": "雾霾浓度", "value": "%d%%" % int(round(float(def.get("rho", 0.0)) * 100.0)), "color": Color(0.24, 0.34, 0.46)},
			{"label": "起始遮蔽", "value": "%d%%" % d_s, "color": AlmanacBookHelper.INK_PAPER},
			{"label": "最低可见", "value": "%d%%" % v_m, "color": Color(0.56, 0.22, 0.16)},
			{"label": "经验加成", "value": "+%d%%" % exp_pct, "color": Color(0.16, 0.48, 0.18)},
		]
		body_txt = "[color=#7A3F00]【视野影响】[/color]\n起始遮蔽 %d%% → 终末 %d%%（最低可见 %d%%）" % [d_s, d_e, v_m]
	else:
		var exp_pct := int(round(float(def.get("exp_bonus", 0.0)) * 100.0))
		var t_day := int(round(float(def.get("temp_day", 20.0))))
		var t_night := int(round(float(def.get("temp_night", 15.0))))
		var sun_m := float(def.get("sky_sun_mult", 1.0))
		var sun_txt := "停天阳" if sun_m <= 0.01 else ("×%.2f" % sun_m)
		var wind_pct := int(round(float(def.get("wind", 0.0)) * 100.0))
		metrics = [
			{"label": "昼夜温度", "value": "%d°C / %d°C" % [t_day, t_night], "color": Color(0.62, 0.30, 0.06)},
			{"label": "自然阳光", "value": sun_txt, "color": Color(0.58, 0.40, 0.02)},
			{"label": "风力影响", "value": "%d%%" % wind_pct, "color": Color(0.18, 0.42, 0.62)},
			{"label": "经验加成", "value": "+%d%%" % exp_pct, "color": Color(0.16, 0.48, 0.18)},
		]
		body_txt = "[color=#7A3F00]【机制描述】[/color]\n%s" % str(def.get("desc", ""))
	if unlocked and tips != "":
		body_txt += "\n\n[color=#1B5E7A]【应对建议】[/color]\n%s" % tips

	AlmanacBookHelper.make_metric_grid(card, Vector2(18.0, 114.0), Vector2(card_w - 36.0, grid_h), metrics)
	var rtl := AlmanacBookHelper.make_paper_richtext(card, Vector2(18.0, rtl_y), Vector2(card_w - 36.0, card_h - rtl_y - 12.0), 16, 17)
	rtl.name = "WeatherBodyRtl"
	rtl.text = body_txt
	return card
