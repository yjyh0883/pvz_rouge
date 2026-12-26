extends RefCounted
class_name SpecialtyAwakenHelper

## Act I 中途流派专精觉醒 3 选 1 弹窗辅助（PvZ1 dialog_panel + 植物纹章 + 横向标签防溢出）

const PANEL_PATH := "res://assets/ui/dialog_panel.png"
const HEADER_PATH := "res://assets/ui/dialog_header.png"
const CARD_BG_NORMAL := Color(0.20, 0.15, 0.10, 0.96)
const CARD_BORDER_NORMAL := Color(0.62, 0.48, 0.28, 0.95)
const CARD_BG_HOVER := Color(0.28, 0.22, 0.13, 0.99)
const CARD_BORDER_HOVER := Color(1.0, 0.90, 0.34, 1.0)
const EMBLEM_PLANTS := {
	"barrage": "repeater",
	"swarm": "gloom_shroom",
	"solar": "sunflower",
	"control": "snow_pea",
	"ash": "cherry_bomb",
	"fortress": "tall_nut",
}


static func try_open(host: Control, on_picked: Callable) -> bool:
	if host == null or not is_instance_valid(host):
		return false
	if not RunModifierHelper.is_specialty_pending(RunData) or RunModifierHelper.get_specialty_id(RunData) != "":
		return false
	if host.get_node_or_null("SpecialtyAwakenOverlay") != null:
		return true

	var ov := Control.new()
	ov.name = "SpecialtyAwakenOverlay"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 68

	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	ov.add_child(dim)

	var root := Control.new()
	root.position = Vector2(100, 74)
	root.size = Vector2(1080, 586)
	ov.add_child(root)

	var frame := NinePatchRect.new()
	frame.position = Vector2(0, 44)
	frame.size = Vector2(1080, 542)
	frame.texture = VisualAssets.get_texture(PANEL_PATH)
	frame.patch_margin_left = 48
	frame.patch_margin_top = 56
	frame.patch_margin_right = 56
	frame.patch_margin_bottom = 106
	root.add_child(frame)

	var skull := TextureRect.new()
	skull.position = Vector2(412, 0)
	skull.size = Vector2(256, 80)
	skull.texture = VisualAssets.get_texture(HEADER_PATH)
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(skull)

	var title := _lbl("第一幕流派觉醒 · 选择 1 项核心专精", 24, Color(1.0, 0.92, 0.36))
	title.position = Vector2(40, 86); title.size = Vector2(1000, 34)
	title.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.03))
	title.add_theme_constant_override("outline_size", 4)
	FontStyles.apply_title(title)
	root.add_child(title)

	var sub := _lbl("与大脑特质叠加生效 · 三项流派同阶无高低之分", 14, Color(0.92, 0.90, 0.80))
	sub.position = Vector2(40, 122); sub.size = Vector2(1000, 24)
	root.add_child(sub)

	var row := HBoxContainer.new()
	row.position = Vector2(62, 156); row.size = Vector2(956, 356)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	root.add_child(row)

	var choices := SpecialtyCatalog.roll_awakening_choices(RunData, 3)
	RunTelemetryService.present(RunData, "specialty", choices)
	for sp in choices:
		row.add_child(_build_choice_card(host, ov, sp, on_picked))

	host.add_child(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return true


static func _build_choice_card(host: Control, ov: Control, sp: Dictionary, on_picked: Callable) -> Button:
	var sid := str(sp["id"])
	var col: Color = sp["color"] as Color
	var fit_tag := str(sp.get("fit_tag", "专精"))
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(306, 344)
	btn.flat = false
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(CARD_BG_NORMAL, CARD_BORDER_NORMAL))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(CARD_BG_HOVER, CARD_BORDER_HOVER))
	VisualAssets.add_hover_pop(btn, 1.03)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 18; vb.offset_top = 16; vb.offset_right = -18; vb.offset_bottom = -18
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)
	btn.add_child(vb)

	vb.add_child(_make_fit_pill(fit_tag))
	vb.add_child(_make_emblem_crest(sid, col))
	vb.add_child(_make_archetype_badge(str(sp.get("short", "")), col))

	var name_lbl := _lbl(str(sp["name"]), 20, Color(1.0, 0.93, 0.42))
	name_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02))
	name_lbl.add_theme_constant_override("outline_size", 3)
	vb.add_child(name_lbl)

	vb.add_child(_lbl(str(sp["title"]), 14, col.lightened(0.24)))

	var desc_sc := ScrollContainer.new()
	desc_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desc_sc.mouse_filter = Control.MOUSE_FILTER_PASS
	var desc_lbl := _lbl(str(sp["desc"]), 14, Color(0.95, 0.94, 0.88), true)
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc_sc.add_child(desc_lbl)
	vb.add_child(desc_sc)

	btn.pressed.connect(func() -> void:
		RunModifierHelper.set_specialty_id(RunData, sid)
		RunTelemetryService.choose(RunData, "specialty", "pick", sp)
		RunData.record_buff_acquired("流派专精：" + str(sp["name"]), str(sp["desc"]), "specialty")
		FeedbackFX.spawn_buff_banner(host, "流派觉醒：" + str(sp["name"]), str(sp["desc"]), col, VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
		Sfx.play("relic_gain", 0.04)
		ov.queue_free()
		if on_picked.is_valid():
			on_picked.call(sid)
	)
	return btn


static func _make_emblem_crest(sid: String, accent: Color) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(68, 68)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.18, 0.12, 0.95)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	frame.add_theme_stylebox_override("panel", sb)
	var ico := TextureRect.new()
	ico.position = Vector2(5, 5)
	ico.size = Vector2(58, 58)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pid := str(EMBLEM_PLANTS.get(sid, "peashooter"))
	ico.texture = VisualAssets.get_plant_portrait(pid)
	frame.add_child(ico)
	cc.add_child(frame)
	return cc


static func _make_fit_pill(fit_tag: String) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bg := Color(0.32, 0.25, 0.11, 0.94)
	var border := Color(0.90, 0.72, 0.30, 0.92)
	var txt_col := Color(1.0, 0.90, 0.56)
	if fit_tag == "跨流派转阵":
		bg = Color(0.14, 0.22, 0.26, 0.92)
		border = Color(0.46, 0.66, 0.74, 0.84)
		txt_col = Color(0.76, 0.90, 0.95)
	elif fit_tag == "推荐方向":
		bg = Color(0.22, 0.22, 0.25, 0.92)
		border = Color(0.58, 0.60, 0.66, 0.80)
		txt_col = Color(0.88, 0.90, 0.92)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(1); sb.set_corner_radius_all(10)
	sb.content_margin_left = 14; sb.content_margin_right = 14
	sb.content_margin_top = 3; sb.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", sb)
	pill.add_child(_lbl(fit_tag, 12, txt_col, false))
	cc.add_child(pill)
	return cc


static func _make_archetype_badge(short_name: String, accent: Color) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hb.add_theme_constant_override("separation", 6)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_sb := StyleBoxFlat.new()
	dot_sb.bg_color = accent
	dot_sb.set_corner_radius_all(5)
	dot.add_theme_stylebox_override("panel", dot_sb)
	hb.add_child(dot)
	if short_name != "":
		hb.add_child(_lbl(short_name, 13, accent.lightened(0.22), false))
	cc.add_child(hb)
	return cc


static func _lbl(txt: String, sz: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, 18, maxi(20, sz + 3)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 2)
	return l
