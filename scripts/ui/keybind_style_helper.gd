extends RefCounted
class_name KeybindStyleHelper

## 按键与音频弹窗视觉样式工厂：机械键帽四态、置顶凹槽音频条、矢量图标、柔和静音胶囊与扁平斑马行


static func make_panel_box() -> StyleBoxFlat:
	var sb := Pvz1UiStyle.make_wood_board(Pvz1UiStyle.WOOD_BG, Pvz1UiStyle.WOOD_RIM, 12)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	return sb


static func make_audio_strip_box() -> StyleBoxFlat:
	var sb := Pvz1UiStyle.make_wood_well(Pvz1UiStyle.WELL_BG, Pvz1UiStyle.WELL_RIM, 8)
	sb.content_margin_left = 14
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func make_row_box(is_odd: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.93, 0.76, 0.045) if is_odd else Color(0.0, 0.0, 0.0, 0.0)
	sb.border_color = Color(0.72, 0.54, 0.24, 0.14)
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	return sb


static func make_keycap_box(state: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 3
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 3
	match state:
		"hover":
			sb.bg_color = Color(0.28, 0.21, 0.125, 1.0)
			sb.border_color = Color(0.94, 0.74, 0.28, 1.0)
			sb.border_width_left = 2
			sb.border_width_top = 2
			sb.border_width_right = 2
		"pressed":
			sb.bg_color = Color(0.14, 0.10, 0.06, 1.0)
			sb.border_color = Color(0.62, 0.46, 0.20, 0.95)
			sb.border_width_top = 2
			sb.border_width_bottom = 1
			sb.content_margin_top = 4
			sb.content_margin_bottom = 2
		"listening":
			sb.bg_color = Color(0.36, 0.25, 0.06, 1.0)
			sb.border_color = Color(1.0, 0.88, 0.22, 1.0)
			sb.border_width_left = 2
			sb.border_width_top = 2
			sb.border_width_right = 2
			sb.shadow_color = Color(1.0, 0.82, 0.20, 0.35)
			sb.shadow_size = 6
		"swapped":
			sb.bg_color = Color(0.46, 0.26, 0.06, 1.0)
			sb.border_color = Color(1.0, 0.66, 0.18, 1.0)
			sb.border_width_left = 2
			sb.border_width_top = 2
			sb.border_width_right = 2
		"unbound":
			sb.bg_color = Color(0.13, 0.10, 0.075, 0.85)
			sb.border_color = Color(0.34, 0.26, 0.16, 0.72)
		_:
			sb.bg_color = Color(0.20, 0.15, 0.095, 0.98)
			sb.border_color = Color(0.48, 0.36, 0.19, 0.95)
	return sb


static func apply_keycap_state(btn: Button, state: String) -> void:
	if btn == null:
		return
	if state == "listening":
		var sb := make_keycap_box("listening")
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)
		btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.62))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.78))
	elif state == "swapped":
		var sb_s := make_keycap_box("swapped")
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb_s)
		btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68))
	else:
		var base_s := "unbound" if state == "unbound" else "normal"
		var sb_n := make_keycap_box(base_s)
		var sb_h := make_keycap_box("hover")
		var sb_p := make_keycap_box("pressed")
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_stylebox_override("focus", sb_h)
		var col := Color(0.84, 0.78, 0.66) if state == "unbound" else Color(0.98, 0.94, 0.84)
		btn.add_theme_color_override("font_color", col)
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.78))
		btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.84, 0.62))


static func style_audio_slider(sl: HSlider, muted: bool) -> void:
	if sl == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.055, 0.04, 0.025, 0.96)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.42, 0.38, 0.33, 0.72) if muted else Color(0.88, 0.66, 0.22, 1.0)
	fill.set_corner_radius_all(3)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3

	var fill_hl := fill.duplicate() as StyleBoxFlat
	fill_hl.bg_color = Color(0.50, 0.45, 0.39, 0.82) if muted else Color(0.98, 0.78, 0.30, 1.0)

	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill_hl)
	var grab_col := Color(0.62, 0.58, 0.52) if muted else Color(1.0, 0.91, 0.62)
	var grab_tex := _make_dot_texture(14, grab_col, Color(0.22, 0.14, 0.05))
	sl.add_theme_icon_override("grabber", grab_tex)
	sl.add_theme_icon_override("grabber_highlight", _make_dot_texture(16, Color(1.0, 0.96, 0.78), Color(0.32, 0.20, 0.06)))


static func style_mute_capsule(btn: Button, muted: bool) -> void:
	if btn == null:
		return
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(15)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	if muted:
		sb.bg_color = Color(0.58, 0.20, 0.14, 0.98)
		sb.border_color = Color(0.96, 0.48, 0.32, 1.0)
		sb.set_border_width_all(2)
		btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.90))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96))
	else:
		sb.bg_color = Color(0.20, 0.15, 0.095, 0.96)
		sb.border_color = Color(0.50, 0.38, 0.21, 0.90)
		sb.set_border_width_all(1)
		btn.add_theme_color_override("font_color", Color(0.90, 0.86, 0.75))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84))
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = sb.bg_color.lightened(0.10)
	sb_h.border_color = sb.border_color.lightened(0.18)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb_h)
	btn.add_theme_constant_override("outline_size", 0)


static func style_secondary_reset(btn: Button, confirming: bool) -> void:
	if btn == null:
		return
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if confirming:
		sb.bg_color = Color(0.46, 0.18, 0.12, 0.95)
		sb.border_color = Color(0.95, 0.54, 0.28, 0.95)
		btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.84))
	else:
		sb.bg_color = Color(0.16, 0.125, 0.085, 0.90)
		sb.border_color = Color(0.52, 0.42, 0.27, 0.85)
		btn.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66))
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = sb.bg_color.lightened(0.12)
	sb_h.border_color = sb.border_color.lightened(0.20)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb_h)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.80))
	btn.add_theme_constant_override("outline_size", 0)


static func style_close_button(btn: Button) -> void:
	if btn == null:
		return
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.76, 0.16, 0.13, 0.98)
	sb_n.border_color = Color(1.0, 0.88, 0.42, 0.95)
	sb_n.set_border_width_all(2)
	sb_n.set_corner_radius_all(8)
	var sb_h := sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.88, 0.24, 0.18, 1.0)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_n)
	btn.add_theme_stylebox_override("focus", sb_h)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.82))
	btn.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", 2)


static func make_separator(is_vertical: bool, alpha: float = 0.34) -> Control:
	var sep: Separator = VSeparator.new() if is_vertical else HSeparator.new()
	var sb := StyleBoxLine.new()
	sb.color = Color(0.76, 0.58, 0.24, alpha)
	sb.thickness = 1
	sb.vertical = is_vertical
	sep.add_theme_stylebox_override("separator", sb)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep


static func make_glyph_icon(kind: String, col: Color, sz: float = 18.0) -> Control:
	var icon := _AudioGlyph.new()
	icon.kind = kind
	icon.color = col
	icon.custom_minimum_size = Vector2(sz, sz)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


static func _make_dot_texture(diam: int, fill_col: Color, rim_col: Color) -> ImageTexture:
	var img := Image.create(diam, diam, false, Image.FORMAT_RGBA8)
	var r := (diam - 1) * 0.5
	for y in range(diam):
		for x in range(diam):
			var d := Vector2(x - r, y - r).length()
			if d <= r - 1.3:
				img.set_pixel(x, y, fill_col)
			elif d <= r + 0.1:
				var t := clampf(r + 0.1 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(rim_col.r, rim_col.g, rim_col.b, t))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


class _AudioGlyph extends Control:
	var kind: String = "music"
	var color: Color = Color(0.95, 0.86, 0.55)

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if kind == "music":
			draw_circle(Vector2(s * 0.28, s * 0.74), s * 0.15, color)
			draw_circle(Vector2(s * 0.74, s * 0.66), s * 0.15, color)
			draw_line(Vector2(s * 0.40, s * 0.72), Vector2(s * 0.40, s * 0.22), color, 1.8)
			draw_line(Vector2(s * 0.86, s * 0.64), Vector2(s * 0.86, s * 0.14), color, 1.8)
			draw_line(Vector2(s * 0.38, s * 0.22), Vector2(s * 0.88, s * 0.14), color, 2.8)
		else:
			var body := PackedVector2Array([
				Vector2(s * 0.14, s * 0.38), Vector2(s * 0.32, s * 0.38),
				Vector2(s * 0.54, s * 0.20), Vector2(s * 0.54, s * 0.80),
				Vector2(s * 0.32, s * 0.62), Vector2(s * 0.14, s * 0.62),
			])
			draw_colored_polygon(body, color)
			if kind == "muted":
				draw_line(Vector2(s * 0.64, s * 0.34), Vector2(s * 0.90, s * 0.66), color, 2.0)
				draw_line(Vector2(s * 0.90, s * 0.34), Vector2(s * 0.64, s * 0.66), color, 2.0)
			else:
				draw_arc(Vector2(s * 0.54, s * 0.50), s * 0.20, -0.85, 0.85, 8, color, 1.7)
				draw_arc(Vector2(s * 0.54, s * 0.50), s * 0.34, -0.78, 0.78, 10, color, 1.5)
