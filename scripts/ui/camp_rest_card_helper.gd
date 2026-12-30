extends RefCounted
class_name CampRestCardHelper

## 花园休整营地：PvZ1 暖木羊皮纸行动卡、昼夜底图匹配与植物小队氛围助手（零 Autoload 静态引用）

const CARD_THEMES: Dictionary = {
	"heal_lives": {"icon": "res://assets/ui/icon_heart.png", "rim": Color(0.42, 0.24, 0.12)},
	"camp_wait": {"icon": "res://assets/ui/icon_bullet_time.png", "rim": Color(0.42, 0.24, 0.12)},
	"add_cells": {"icon": "res://assets/ui/icon_brain.png", "rim": Color(0.42, 0.24, 0.12)},
	"grant_plant_exp_pick": {"icon": "res://assets/ui/icon_upgrade.png", "rim": Color(0.42, 0.24, 0.12)},
	"camp_inscription": {"icon": "res://assets/ui/store/packet_upgrade.png", "rim": Color(0.29, 0.18, 0.09)},
	"camp_tool_upgrade": {"icon": "res://assets/ui/shovel.png", "rim": Color(0.29, 0.18, 0.09)},
	"camp_duo_lab": {"icon": "res://assets/ui/ui_specialty.png", "rim": Color(0.29, 0.18, 0.09)},
	"inherit_card": {"icon": "res://assets/ui/zen_glove.png", "rim": Color(0.29, 0.18, 0.09)},
	"purify_curse": {"icon": "res://assets/ui/ui_alert.png", "rim": Color(0.36, 0.18, 0.44)},
}


static func get_theme(effect_type: String) -> Dictionary:
	return CARD_THEMES.get(effect_type, {"icon": "res://assets/ui/icon_gift.png", "rim": Pvz1UiStyle.WOOD_RIM}) as Dictionary


static func resolve_backdrop_spec(tod: String) -> Dictionary:
	match tod:
		"night": return {"tex": "res://assets/backgrounds/lawn_night.jpg", "dim": Color(0.04, 0.06, 0.14, 0.28)}
		"dusk": return {"tex": "res://assets/backgrounds/lawn_day.jpg", "dim": Color(0.30, 0.14, 0.04, 0.36)}
		_: return {"tex": "res://assets/backgrounds/lawn_day.jpg", "dim": Color(0.06, 0.10, 0.04, 0.24)}


static func build_action_card(ch: Dictionary, card_sz: Vector2, compact: bool, on_pick: Callable) -> Button:
	var etype: String = str(ch.get("effect_type", ""))
	var is_dis: bool = bool(ch.get("disabled", false))
	var is_ws: bool = bool(ch.get("is_workshop", false))
	var th: Dictionary = get_theme(etype)
	var rim: Color = th["rim"] as Color
	var paper_bg: Color = Color(0.93, 0.85, 0.69, 0.99) if is_ws else Color(0.96, 0.90, 0.77, 0.99)

	var btn := Button.new(); btn.name = "CampCard_" + etype
	btn.custom_minimum_size = card_sz; btn.size = card_sz
	btn.disabled = is_dis; btn.focus_mode = Control.FOCUS_NONE; btn.pivot_offset = card_sz * 0.5
	var n_sb := Pvz1UiStyle.make_paper_card(rim, 0, 0, paper_bg)
	n_sb.set_border_width_all(3 if not is_ws else 4); n_sb.border_width_bottom = 6; n_sb.set_corner_radius_all(12)
	var h_sb := Pvz1UiStyle.make_paper_card(Color(1.0, 0.84, 0.24), 0, 0, Color(1.0, 0.97, 0.88, 1.0))
	h_sb.set_border_width_all(4); h_sb.border_width_bottom = 6; h_sb.set_corner_radius_all(12)
	var d_sb := VisualButtonStyles.make_disabled_stone_style(6, 6); d_sb.set_corner_radius_all(12)
	btn.add_theme_stylebox_override("normal", n_sb); btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb); btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)
	if not is_dis: VisualAssets.add_hover_pop(btn, 1.04)

	var med_h: float = 80.0 if compact else 116.0
	var med := Panel.new(); med.position = Vector2(12.0, 10.0); med.size = Vector2(card_sz.x - 24.0, med_h)
	med.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var med_bg: Color = Color(0.36, 0.38, 0.44, 0.90) if is_dis else (Color(0.32, 0.21, 0.12, 0.96) if is_ws else Color(0.91, 0.83, 0.66, 0.96))
	var med_rim: Color = Color(0.76, 0.56, 0.24, 0.95) if (is_ws and not is_dis) else Color(0.56, 0.38, 0.18, 0.88)
	med.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(med_bg, med_rim, 2, 9))
	btn.add_child(med)

	var ico_sz: float = 64.0 if compact else 82.0
	var ico := TextureRect.new()
	ico.position = Vector2(roundf((med.size.x - ico_sz) * 0.5), roundf((med.size.y - ico_sz) * 0.5))
	ico.size = Vector2(ico_sz, ico_sz); ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(str(th["icon"]))
	if is_dis: ico.modulate = Color(0.75, 0.75, 0.78, 0.75)
	med.add_child(ico)

	var shift_txt: String = str(ch.get("tod_shift", ""))
	if shift_txt != "":
		var is_night_shift: bool = str(ch.get("end_tod", "")) == "night"
		var sp := Panel.new(); sp.position = Vector2(6.0, 6.0); sp.size = Vector2(90.0, 26.0); sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.36, 0.20, 0.52, 0.96) if is_night_shift else Color(0.68, 0.34, 0.10, 0.96), Color(0.92, 0.82, 1.0) if is_night_shift else Color(1.0, 0.86, 0.44), 6, 0, 0))
		var sl := Pvz1UiStyle.make_wood_label(shift_txt, 13, 18, Color(1.0, 0.98, 0.90), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		sl.set_anchors_preset(Control.PRESET_FULL_RECT); sp.add_child(sl); btn.add_child(sp)

	var badge_txt: String = str(ch.get("hour_badge", ""))
	if badge_txt != "":
		var is_free: bool = bool(ch.get("free_action", false)) or badge_txt == "免费"
		var bp := Panel.new(); bp.position = Vector2(card_sz.x - 68.0, 6.0); bp.size = Vector2(62.0, 26.0); bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bp.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.16, 0.54, 0.18, 0.96) if is_free else Color(0.24, 0.15, 0.08, 0.94), Color(0.70, 1.0, 0.58) if is_free else Color(0.84, 0.64, 0.28), 6, 0, 0))
		var bl := Pvz1UiStyle.make_wood_label(badge_txt, 13, 18, Color(1.0, 0.98, 0.88), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		bl.set_anchors_preset(Control.PRESET_FULL_RECT); bp.add_child(bl); btn.add_child(bp)

	var t_y: float = (10.0 + med_h + 6.0) if compact else (10.0 + med_h + 14.0)
	var card_vb := VBoxContainer.new()
	card_vb.position = Vector2(10.0, t_y); card_vb.size = Vector2(card_sz.x - 20.0, maxf(54.0, card_sz.y - t_y - 8.0))
	card_vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	card_vb.add_theme_constant_override("separation", 2)
	card_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t_lbl := Label.new(); t_lbl.text = str(ch.get("label", ""))
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t_lbl.clip_text = true; t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_title(t_lbl); t_lbl.add_theme_font_size_override("font_size", FontStyles.sz(20 if not compact else 18, 18, 22))
	t_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.97) if is_dis else Pvz1UiStyle.INK_DARK)
	t_lbl.add_theme_constant_override("outline_size", 2 if is_dis else 0)
	t_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.04, 0.92))
	card_vb.add_child(t_lbl)

	var d_lbl := Label.new(); d_lbl.text = str(ch.get("short_desc", ch.get("effect_desc", "")))
	d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; d_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d_lbl.clip_text = false
	d_lbl.max_lines_visible = 2 if compact else 3; d_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; FontStyles.apply_body(d_lbl)
	d_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
	d_lbl.add_theme_color_override("font_color", Color(0.86, 0.89, 0.94) if is_dis else Pvz1UiStyle.INK_MUTED)
	d_lbl.add_theme_constant_override("outline_size", 0)
	card_vb.add_child(d_lbl)
	btn.add_child(card_vb)
	btn.pressed.connect(on_pick)
	return btn


static func build_campfire_backdrop(parent: Control, rd: Node, cx: float, base_y: float, tod: String = "day") -> void:
	var layer := Control.new(); layer.name = "LawnBg"
	layer.position = Vector2(cx - 420.0, base_y - 140.0); layer.size = Vector2(840.0, 210.0)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE; parent.add_child(layer)
	var is_night: bool = (tod == "night")

	var grad := Gradient.new(); grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.68, 0.22, 0.48) if is_night else Color(1.0, 0.94, 0.56, 0.34), Color(0.96, 0.42, 0.10, 0.20) if is_night else Color(0.96, 0.86, 0.34, 0.12), Color(0.90, 0.30, 0.06, 0.0)])
	var gtex := GradientTexture2D.new(); gtex.gradient = grad; gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.65); gtex.fill_to = Vector2(0.5, 0.0); gtex.width = 160; gtex.height = 120
	var glow := TextureRect.new(); glow.position = Vector2(180.0, -20.0); glow.size = Vector2(480.0, 230.0)
	glow.texture = gtex; glow.mouse_filter = Control.MOUSE_FILTER_IGNORE; glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.add_child(glow)

	var shadow_tex: Texture2D = VisualAssets.get_texture("res://assets/ui/plant_shadow.png")
	var mid_sh := TextureRect.new(); mid_sh.position = Vector2(360.0, 148.0); mid_sh.size = Vector2(120.0, 32.0)
	mid_sh.texture = shadow_tex; mid_sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; mid_sh.modulate = Color(1, 1, 1, 0.62)
	mid_sh.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(mid_sh)

	if is_night:
		var log_a := ColorRect.new(); log_a.position = Vector2(382.0, 152.0); log_a.size = Vector2(76.0, 14.0); log_a.rotation = 0.20; log_a.color = Color(0.36, 0.20, 0.09, 1.0); log_a.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(log_a)
		var log_b := ColorRect.new(); log_b.position = Vector2(382.0, 162.0); log_b.size = Vector2(76.0, 14.0); log_b.rotation = -0.22; log_b.color = Color(0.28, 0.15, 0.07, 1.0); log_b.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(log_b)
		var fo := Polygon2D.new(); fo.polygon = PackedVector2Array([Vector2(420, 96), Vector2(446, 134), Vector2(440, 158), Vector2(400, 158), Vector2(394, 134)]); fo.color = Color(1.0, 0.48, 0.10, 0.95); layer.add_child(fo)
		var fi := Polygon2D.new(); fi.polygon = PackedVector2Array([Vector2(420, 114), Vector2(436, 138), Vector2(432, 156), Vector2(408, 156), Vector2(404, 138)]); fi.color = Color(1.0, 0.90, 0.34, 0.98); layer.add_child(fi)
	else:
		var wc := VisualAssets.make_icon("res://assets/ui/zen_tools/watering_can_gold.png", 68.0); wc.position = Vector2(374.0, 98.0); layer.add_child(wc)
		var fz := VisualAssets.make_icon("res://assets/ui/zen_tools/fertilizer.png", 44.0); fz.position = Vector2(428.0, 120.0); layer.add_child(fz)

	var battle_ids: Array[String] = []
	if rd != null and rd.has_method("get_battle_deck"):
		for sv: Variant in (rd.call("get_battle_deck") as Array):
			var pid: String = str((sv as Dictionary).get("plant_id", ""))
			if pid != "" and not (pid in battle_ids): battle_ids.append(pid)
			if battle_ids.size() >= 4: break
	var spots: Array[Dictionary] = [{"x": 168.0, "y": 78.0, "flip": false}, {"x": 274.0, "y": 84.0, "flip": false}, {"x": 490.0, "y": 84.0, "flip": true}, {"x": 594.0, "y": 78.0, "flip": true}]
	for i: int in range(mini(battle_ids.size(), spots.size())):
		var sp: Dictionary = spots[i]; var px: float = float(sp["x"]); var py: float = float(sp["y"])
		var sh := TextureRect.new(); sh.position = Vector2(px + 2.0, py + 64.0); sh.size = Vector2(74.0, 22.0)
		sh.texture = shadow_tex; sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; sh.modulate = Color(1, 1, 1, 0.56)
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(sh)
		var tr := TextureRect.new(); tr.position = Vector2(px, py); tr.size = Vector2(78.0, 78.0)
		tr.pivot_offset = Vector2(39.0, 72.0); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.flip_h = bool(sp["flip"])
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; tr.texture = VisualAssets.get_plant_portrait(battle_ids[i])
		layer.add_child(tr)
		if parent.is_inside_tree():
			var tw := tr.create_tween().set_loops(); var d: float = 0.85 + float(i) * 0.11
			tw.tween_property(tr, "rotation_degrees", 3.0 if (i % 2 == 0) else -3.0, d).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(tr, "scale:y", 1.04, d).set_trans(Tween.TRANS_SINE)
			tw.tween_property(tr, "rotation_degrees", -2.5 if (i % 2 == 0) else 2.5, d).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(tr, "scale:y", 0.98, d).set_trans(Tween.TRANS_SINE)
