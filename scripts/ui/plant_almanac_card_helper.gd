extends RefCounted
class_name PlantAlmanacCardHelper

## 植物图鉴「方案 A」满幅生态头像卡（零嵌套种子包、统一深褐细边、唯一亮金选中框、左上动态阳光角标）

const BORDER_IDLE := Color("#5E4220")
const BORDER_SELECTED := Color("#FFDB3D")
const BG_IDLE := Color(0.24, 0.17, 0.09, 0.96)
const BG_SELECTED := Color(0.38, 0.28, 0.12, 0.98)

static var _biome_tex_cache: Dictionary = {}


static func get_biome_key(pd: PlantData) -> String:
	if pd == null:
		return "day"
	if pd.plant_id in ["lily_pad", "sea_shroom", "cattail", "tangle_kelp"] or ("aquatic" in pd.tags):
		return "water"
	if ("mushroom" in pd.tags) or pd.plant_id in ["plantern", "grave_buster"]:
		return "night"
	if pd.plant_id == "flower_pot":
		return "roof"
	return "day"


static func _get_biome_tex(key: String) -> GradientTexture2D:
	if _biome_tex_cache.has(key):
		return _biome_tex_cache[key] as GradientTexture2D
	var grad := Gradient.new()
	match key:
		"water":
			grad.offsets = PackedFloat32Array([0.0, 0.45, 0.48, 1.0])
			grad.colors = PackedColorArray([Color(0.68, 0.88, 0.96), Color(0.76, 0.92, 0.97), Color(0.46, 0.78, 0.88), Color(0.36, 0.70, 0.84)])
		"night":
			grad.offsets = PackedFloat32Array([0.0, 0.56, 0.60, 1.0])
			grad.colors = PackedColorArray([Color(0.26, 0.32, 0.48), Color(0.34, 0.40, 0.56), Color(0.30, 0.44, 0.32), Color(0.24, 0.36, 0.26)])
		"roof":
			grad.offsets = PackedFloat32Array([0.0, 0.56, 0.60, 1.0])
			grad.colors = PackedColorArray([Color(0.78, 0.88, 0.96), Color(0.95, 0.84, 0.70), Color(0.76, 0.46, 0.34), Color(0.64, 0.36, 0.26)])
		_:
			grad.offsets = PackedFloat32Array([0.0, 0.56, 0.60, 1.0])
			grad.colors = PackedColorArray([Color(0.68, 0.88, 0.97), Color(0.88, 0.95, 0.92), Color(0.62, 0.82, 0.48), Color(0.50, 0.74, 0.38)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 4
	tex.height = 48
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	_biome_tex_cache[key] = tex
	return tex


static func build_plant_card(pd: PlantData, state: String, card_w: float, card_h: float, is_mob: bool, on_press: Callable) -> Button:
	var locked := (state == "locked")
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(card_w, card_h)
	btn.size = Vector2(card_w, card_h)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(on_press)
	apply_card_selected_style(btn, false)

	var name_h := 36.0 if is_mob else 28.0
	var art_h := maxf(54.0, card_h - name_h - 8.0)
	var art_wrap := Panel.new()
	art_wrap.name = "ArtWindow"
	art_wrap.position = Vector2(5.0, 5.0)
	art_wrap.size = Vector2(card_w - 10.0, art_h)
	art_wrap.clip_contents = true
	art_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_wrap.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.5, 0.7, 0.5, 1.0), Color(0.22, 0.16, 0.08, 0.65), 1, 6))
	btn.add_child(art_wrap)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = _get_biome_tex(get_biome_key(pd))
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked:
		bg.modulate = Color(0.62, 0.64, 0.68, 1.0)
	art_wrap.add_child(bg)

	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.position = Vector2(4.0, 2.0)
	portrait.size = Vector2(art_wrap.size.x - 8.0, art_wrap.size.y - 4.0)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = VisualAssets.get_plant_portrait(pd.plant_id)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_wrap.add_child(portrait)

	var sun_pill := PanelContainer.new()
	sun_pill.name = "SunCostBadge"
	sun_pill.position = Vector2(7.0, 7.0)
	sun_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.98, 0.96, 0.88, 0.93)
	ssb.border_color = Color(0.48, 0.32, 0.10, 0.88)
	ssb.set_border_width_all(1)
	ssb.set_corner_radius_all(6)
	ssb.content_margin_left = 4; ssb.content_margin_right = 5
	ssb.content_margin_top = 1; ssb.content_margin_bottom = 1
	sun_pill.add_theme_stylebox_override("panel", ssb)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 2)
	var sico := VisualAssets.make_icon(PvzSeedPacketHelper.SUN_ICON_PATH, 15.0 if is_mob else 13.0)
	sico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(sico)
	var slbl := PvzSeedPacketHelper.make_ink_lbl("?" if locked else str(pd.sun_cost), 15 if is_mob else 13, Color(0.14, 0.08, 0.02), HORIZONTAL_ALIGNMENT_CENTER, false, true)
	slbl.name = "SunCostLabel"
	hb.add_child(slbl)
	sun_pill.add_child(hb)
	btn.add_child(sun_pill)

	AlmanacNavBar.apply_state_badge(btn, portrait, state)

	var lbl := Label.new()
	lbl.name = "PlantNameLabel"
	lbl.position = Vector2(4.0, 5.0 + art_h + 1.0)
	lbl.size = Vector2(card_w - 8.0, name_h)
	lbl.text = "???" if locked else pd.plant_name
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 19, 19) if is_mob else FontStyles.sz(13, 14, 15))
	lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.82) if locked else Color(1.0, 0.99, 0.94))
	lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(lbl)
	btn.add_child(lbl)
	return btn


static func apply_card_selected_style(btn: Button, selected: bool) -> void:
	if btn == null:
		return
	var sb := AlmanacBookHelper.make_tile_style(BG_SELECTED if selected else BG_IDLE, BORDER_SELECTED if selected else BORDER_IDLE, 3 if selected else 2, 8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34 if selected else 0.20)
	sb.shadow_size = 4 if selected else 1
	sb.shadow_offset = Vector2(0, 2)
	for st: String in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, sb)
