extends RefCounted
class_name WeatherHudStyleHelper

## 气象徽章高对比度配色与详情弹卡构建助手（独立于主控脚本，字号 >= 18px）


static func get_visual_profile(primary: String, overlay: String, tod: String) -> Dictionary:
	var bg := Color(0.28, 0.48, 0.72, 0.90)
	var border := Color(0.76, 0.90, 1.0, 0.92)
	var tag := ""
	var accent := Color(0.95, 0.97, 1.0)
	match primary:
		"overcast":
			bg = Color(0.56, 0.65, 0.78, 0.92)
			border = Color(0.84, 0.90, 0.98, 0.95)
			tag = "阴云"
			accent = Color(0.92, 0.96, 1.0)
		"heatwave":
			bg = Color(0.86, 0.44, 0.12, 0.94)
			border = Color(1.0, 0.86, 0.44, 0.96)
			tag = "酷暑"
			accent = Color(1.0, 0.90, 0.56)
		"rain":
			bg = Color(0.24, 0.48, 0.76, 0.94)
			border = Color(0.62, 0.88, 1.0, 0.95)
			tag = "暴雨"
			accent = Color(0.76, 0.93, 1.0)
		"flood_rain":
			bg = Color(0.14, 0.38, 0.68, 0.95)
			border = Color(0.46, 0.82, 1.0, 0.96)
			tag = "内涝"
			accent = Color(0.68, 0.92, 1.0)
		"thunderstorm":
			bg = Color(0.22, 0.24, 0.50, 0.95)
			border = Color(1.0, 0.84, 0.30, 0.98)
			tag = "雷暴"
			accent = Color(1.0, 0.88, 0.42)
		"snow":
			bg = Color(0.44, 0.68, 0.88, 0.92)
			border = Color(0.88, 0.97, 1.0, 0.96)
			tag = "降雪"
			accent = Color(0.88, 0.97, 1.0)
		"blizzard":
			bg = Color(0.56, 0.80, 0.96, 0.95)
			border = Color(0.95, 0.99, 1.0, 1.0)
			tag = "暴雪"
			accent = Color(0.90, 0.98, 1.0)
		"hail":
			bg = Color(0.32, 0.52, 0.70, 0.94)
			border = Color(0.72, 0.92, 1.0, 0.96)
			tag = "冰雹"
			accent = Color(0.82, 0.95, 1.0)
		"silk_miasma":
			bg = Color(0.24, 0.56, 0.36, 0.94)
			border = Color(0.66, 0.96, 0.68, 0.95)
			tag = "毒瘴"
			accent = Color(0.74, 1.0, 0.72)
		"bone_gale":
			bg = Color(0.18, 0.52, 0.46, 0.94)
			border = Color(0.56, 0.96, 0.82, 0.95)
			tag = "阴风"
			accent = Color(0.68, 1.0, 0.86)
		"osmanthus_mist":
			bg = Color(0.66, 0.52, 0.22, 0.94)
			border = Color(1.0, 0.88, 0.48, 0.95)
			tag = "桂岚"
			accent = Color(1.0, 0.90, 0.54)
		_:
			bg = Color(0.26, 0.44, 0.70, 0.90) if tod != "night" else Color(0.18, 0.24, 0.42, 0.92)
			border = Color(0.96, 0.88, 0.54, 0.92) if tod != "night" else Color(0.64, 0.76, 0.96, 0.92)
			tag = ""

	if overlay == "haze_fog":
		tag = "阴·轻雾" if primary == "overcast" else ("轻雾" if primary == "clear" else tag + "·雾")
	elif overlay == "dense_fog":
		tag = "阴·浓雾" if primary == "overcast" else ("浓雾" if primary == "clear" else tag + "·浓")
	return {"well_bg": bg, "well_border": border, "tag_text": tag, "tag_accent": accent}


static func make_well_style(bg: Color, border: Color, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	return sb


static func build_tag_badge(on_input: Callable) -> Dictionary:
	var panel := Panel.new()
	panel.name = "WeatherTagPanel"
	panel.position = Vector2(-8.0, 55.0)
	panel.size = Vector2(68.0, 26.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.visible = false
	panel.add_theme_stylebox_override("panel", make_well_style(Color(0.16, 0.12, 0.09, 0.90), Color(0.84, 0.90, 0.98, 0.90), 6))
	panel.gui_input.connect(on_input)
	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
	lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	FontStyles.apply_body(lbl)
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	return {"panel": panel, "label": lbl}


static func sync_tag_badge(panel: Panel, lbl: Label, prof: Dictionary, pill_w: float, mobile: bool) -> void:
	if panel == null or lbl == null:
		return
	var tag_txt := str(prof.get("tag_text", ""))
	panel.visible = (tag_txt != "")
	if tag_txt == "":
		return
	var fsz := FontStyles.sz(14, 18, 18) if mobile else 14
	lbl.text = tag_txt
	lbl.add_theme_font_size_override("font_size", fsz)
	lbl.add_theme_color_override("font_color", prof["tag_accent"] as Color)
	panel.add_theme_stylebox_override("panel", make_well_style(Color(0.16, 0.12, 0.09, 0.90), prof["well_border"] as Color, 6))
	var tw := maxf(68.0, float(tag_txt.length()) * (20.0 if mobile else 16.0) + 20.0)
	panel.size = Vector2(tw, 26.0 if mobile else 22.0)
	panel.position = Vector2((pill_w - tw) * 0.5, 55.0)


static func make_hidden_label(pos: Vector2, sz: Vector2, font_sz: int, col: Color, align_h: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align_h
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", col)
	FontStyles.apply_body(l)
	l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func build_detail_card(title: String, temp: int, ov_txt: String, desc: String, nxt_txt: String, accent: Color, on_close: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "WeatherDetailCard"
	card.custom_minimum_size = Vector2(300.0, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := Pvz1UiStyle.make_wood_well(Color(0.18, 0.12, 0.08, 0.96), accent, 10)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title_lbl := Label.new()
	title_lbl.text = "%s · %d°C" % [title, temp]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(18, 20, 22))
	title_lbl.add_theme_color_override("font_color", accent)
	FontStyles.apply_body(title_lbl)
	title_lbl.add_theme_constant_override("outline_size", 2)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.custom_minimum_size = Vector2(34.0, 32.0)
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.pressed.connect(on_close)
	hdr.add_child(close_btn)

	if ov_txt != "":
		var ov_lbl := Label.new()
		ov_lbl.text = ov_txt
		ov_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ov_lbl.add_theme_font_size_override("font_size", 18)
		ov_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0))
		FontStyles.apply_body(ov_lbl)
		ov_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(ov_lbl)

	var body_lbl := Label.new()
	body_lbl.text = desc
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.custom_minimum_size = Vector2(272.0, 0.0)
	body_lbl.add_theme_font_size_override("font_size", 18)
	body_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	FontStyles.apply_body(body_lbl)
	body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(body_lbl)

	if nxt_txt != "":
		var nxt_lbl := Label.new()
		nxt_lbl.text = nxt_txt
		nxt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nxt_lbl.add_theme_font_size_override("font_size", 18)
		nxt_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
		FontStyles.apply_body(nxt_lbl)
		nxt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(nxt_lbl)

	return card
