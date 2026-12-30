extends RefCounted
class_name VisualButtonStyles

## 共享按钮与血条样式工厂（零 Autoload 静态引用，高对比禁用态）

const DISABLED_BG := Color(0.30, 0.32, 0.38, 0.96)
const DISABLED_RIM := Color(0.56, 0.59, 0.66, 0.95)
const DISABLED_INK_CTA := Color(0.86, 0.88, 0.84, 1.0)
const DISABLED_INK_STONE := Color(0.88, 0.90, 0.95, 1.0)


static func make_disabled_stone_style(pad_x: int = 18, pad_y: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = DISABLED_BG
	sb.border_color = DISABLED_RIM
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(8)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func apply_cta_button_style(btn: Button) -> void:
	if btn == null:
		return
	var normal := VisualAssets.make_style_texture("res://assets/ui/primary_btn_normal.png", 36, 10, 35, 10, 18, 8, 18, 10)
	var hover := VisualAssets.make_style_texture("res://assets/ui/primary_btn_hover.png", 36, 10, 35, 10, 18, 8, 18, 10)
	var pressed := VisualAssets.make_style_texture("res://assets/ui/primary_btn_pressed.png", 36, 10, 35, 10, 18, 10, 18, 8)
	var disabled := VisualAssets.make_style_texture("res://assets/ui/primary_btn_disabled.png", 36, 10, 35, 10, 18, 8, 18, 10)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.78))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.88))
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.88, 0.56))
	btn.add_theme_color_override("font_disabled_color", DISABLED_INK_CTA)
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.12, 0.03, 0.98))
	btn.add_theme_constant_override("outline_size", 5)
	FontStyles.apply_title(btn)


static func apply_stone_button_style(btn: Button) -> void:
	if btn == null:
		return
	var normal := VisualAssets.make_style_texture("res://assets/ui/stone_btn_normal.png", 36, 10, 35, 10, 18, 8, 18, 10)
	var hover := VisualAssets.make_style_texture("res://assets/ui/stone_btn_hover.png", 36, 10, 35, 10, 18, 8, 18, 10)
	var pressed := VisualAssets.make_style_texture("res://assets/ui/stone_btn_pressed.png", 36, 10, 35, 10, 18, 10, 18, 8)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", make_disabled_stone_style(18, 8))
	btn.add_theme_color_override("font_color", Color(0.99, 0.98, 0.92))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.82))
	btn.add_theme_color_override("font_pressed_color", Color(0.90, 0.92, 0.86))
	btn.add_theme_color_override("font_disabled_color", DISABLED_INK_STONE)
	btn.add_theme_color_override("font_outline_color", Color(0.07, 0.08, 0.12, 0.98))
	btn.add_theme_constant_override("outline_size", 4)
	FontStyles.apply_title(btn)


static func apply_small_button_style(btn: Button) -> void:
	if btn == null:
		return
	var normal := VisualAssets.make_style_texture("res://assets/ui/small_btn_plain_normal.png", 14, 6, 14, 6, 12, 4, 12, 4)
	var hover := VisualAssets.make_style_texture("res://assets/ui/small_btn_plain_hover.png", 14, 6, 14, 6, 12, 4, 12, 4)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", make_disabled_stone_style(12, 4))
	btn.add_theme_color_override("font_color", Color(0.96, 0.94, 0.82))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.95))
	btn.add_theme_color_override("font_disabled_color", DISABLED_INK_STONE)
	btn.add_theme_color_override("font_outline_color", Color(0.15, 0.12, 0.05))
	btn.add_theme_constant_override("outline_size", 3)


static func make_health_bar_styles(fill_color: Color) -> Dictionary:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.06, 0.04, 0.90)
	bg.border_color = Color(0.12, 0.07, 0.04, 0.98)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(3)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	return {"background": bg, "fill": fill}
