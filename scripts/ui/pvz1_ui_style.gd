extends RefCounted
class_name Pvz1UiStyle

## 共享 PvZ1 暖橡木框 / 羊皮纸面板 / 高对比文字母版（零 Autoload 静态引用）

const WOOD_BG := Color(0.36, 0.22, 0.10, 0.98)
const WOOD_RIM := Color(0.76, 0.54, 0.22, 1.0)
const WELL_BG := Color(0.17, 0.11, 0.06, 0.97)
const WELL_RIM := Color(0.58, 0.40, 0.20, 0.92)
const PAPER_BG := Color(0.92, 0.86, 0.75, 0.99)
const PAPER_RIM := Color(0.58, 0.42, 0.22, 1.0)
const CARD_BG := Color(0.97, 0.94, 0.86, 0.99)
const CARD_RIM := Color(0.54, 0.36, 0.18, 0.98)
const INK_DARK := Color(0.09, 0.05, 0.02, 1.0)
const INK_MUTED := Color(0.24, 0.14, 0.055, 1.0)
const INK_GREEN := Color(0.05, 0.32, 0.08, 1.0)
const INK_RED := Color(0.54, 0.07, 0.05, 1.0)
const INK_BLUE := Color(0.06, 0.24, 0.44, 1.0)
const GOLD_TEXT := Color(1.0, 0.94, 0.50, 1.0)
const WOOD_LIGHT_TEXT := Color(0.99, 0.97, 0.90, 1.0)
const WOOD_OUTLINE := Color(0.10, 0.05, 0.02, 0.94)


static func make_wood_board(bg: Color = WOOD_BG, rim: Color = WOOD_RIM, rad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = rim
	sb.set_border_width_all(3)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(rad)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


static func make_wood_well(bg: Color = WELL_BG, rim: Color = WELL_RIM, rad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = rim
	sb.set_border_width_all(2)
	sb.border_width_top = 3
	sb.set_corner_radius_all(rad)
	return sb


static func make_paper_panel(bg: Color = PAPER_BG, rim: Color = PAPER_RIM, rad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = rim
	sb.set_border_width_all(3)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(rad)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


static func make_paper_card(rim: Color = CARD_RIM, pad_x: int = 12, pad_y: int = 8, bg: Color = CARD_BG) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = rim
	sb.set_border_width_all(2)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(8)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func make_wood_pill(bg: Color = WELL_BG, rim: Color = WELL_RIM, rad: int = 12, pad_x: int = 10, pad_y: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = rim
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func make_ink_label(txt: String, desk_px: int, mob_floor: int = 0, col: Color = INK_DARK, is_title: bool = false, wrap: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_title:
		FontStyles.apply_title(l)
	else:
		FontStyles.apply_body(l)
	var fl := mob_floor if mob_floor > 0 else desk_px
	l.add_theme_font_size_override("font_size", FontStyles.sz(desk_px, fl, maxi(18, maxi(desk_px + 6, fl + 4))))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 0)
	return l


static func make_wood_label(txt: String, desk_px: int, mob_floor: int = 0, col: Color = WOOD_LIGHT_TEXT, is_title: bool = false, wrap: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_title:
		FontStyles.apply_title(l)
	else:
		FontStyles.apply_body(l)
	var fl := mob_floor if mob_floor > 0 else desk_px
	l.add_theme_font_size_override("font_size", FontStyles.sz(desk_px, fl, maxi(18, maxi(desk_px + 6, fl + 4))))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", WOOD_OUTLINE)
	l.add_theme_constant_override("outline_size", 2)
	return l


static func make_close_button(parent: Control, pos: Vector2, on_close: Callable, sz: float = 44.0) -> Button:
	return AlmanacBookHelper.make_close_button(parent, pos, on_close, sz)


static func make_sky_lawn_backdrop(pos: Vector2, sz: Vector2) -> Control:
	var wrap := Control.new()
	wrap.position = pos
	wrap.size = sz
	wrap.clip_contents = true
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.62, 0.64, 1.0])
	grad.colors = PackedColorArray([Color(0.56, 0.84, 0.98, 1.0), Color(0.86, 0.96, 0.94, 1.0), Color(0.68, 0.88, 0.48, 1.0), Color(0.54, 0.80, 0.36, 1.0)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 8
	gtex.height = 64
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = gtex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(bg)

	var ray := ColorRect.new()
	ray.position = Vector2(sz.x * 0.08, -8.0)
	ray.size = Vector2(sz.x * 0.24, sz.y + 24.0)
	ray.rotation = -0.22
	ray.color = Color(1.0, 0.98, 0.82, 0.24)
	ray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(ray)

	var rim := Panel.new()
	rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color(0, 0, 0, 0)
	rsb.border_color = Color(0.28, 0.44, 0.20, 0.55)
	rsb.set_border_width_all(2)
	rsb.set_corner_radius_all(6)
	rim.add_theme_stylebox_override("panel", rsb)
	wrap.add_child(rim)
	return wrap


static func mark_dismissible_modal(modal: Control) -> void:
	if modal == null:
		return
	modal.add_to_group("pvz_dismissible_modal")
	modal.set_meta("pvz_dismissible_modal", true)


static func apply_disabled_contrast(btn: Button, on_paper: bool = false) -> void:
	if btn == null:
		return
	if on_paper:
		btn.add_theme_color_override("font_disabled_color", Color(0.35, 0.24, 0.14, 0.95))
	else:
		btn.add_theme_color_override("font_disabled_color", Color(0.88, 0.90, 0.95, 1.0))
