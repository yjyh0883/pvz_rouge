extends RefCounted
class_name RewardCardStyleHelper

## 胜利三选一强化卡片的高对比 PvZ1 视觉助手（1280x720 基准，无 Autoload 强依赖）

const SKY_GRADIENT_TOP := Color(0.56, 0.84, 0.98, 1.0)
const SKY_GRADIENT_MID := Color(0.86, 0.96, 0.94, 1.0)
const LAWN_COLOR := Color(0.54, 0.80, 0.36, 1.0)


static func build_sky_lawn_backdrop(pos: Vector2, sz: Vector2) -> Control:
	var wrap := Control.new()
	wrap.position = pos
	wrap.size = sz
	wrap.clip_contents = true
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.62, 0.64, 1.0])
	grad.colors = PackedColorArray([SKY_GRADIENT_TOP, SKY_GRADIENT_MID, Color(0.68, 0.88, 0.48, 1.0), LAWN_COLOR])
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


static func style_rarity_badge(badge: Panel, rarity_lbl: Label, bg_col: Color, txt: String) -> void:
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = bg_col
	badge_sb.border_color = Color(1.0, 0.94, 0.72, 0.98)
	badge_sb.set_border_width_all(2)
	badge_sb.border_width_bottom = 3
	badge_sb.set_corner_radius_all(7)
	badge_sb.shadow_color = Color(0, 0, 0, 0.35)
	badge_sb.shadow_size = 3
	badge_sb.shadow_offset = Vector2(0, 2)
	badge.add_theme_stylebox_override("panel", badge_sb)

	rarity_lbl.text = txt
	rarity_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rarity_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rarity_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 16, 18))
	rarity_lbl.add_theme_color_override("font_color", Color(1.0, 0.99, 0.92))
	rarity_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02, 0.96))
	rarity_lbl.add_theme_constant_override("outline_size", 3)
	FontStyles.apply_title(rarity_lbl)


static func get_effect_accent_color(reward: Dictionary) -> Color:
	var data: Variant = reward.get("data", null)
	if data is UpgradeData:
		match (data as UpgradeData).stat:
			"attack_damage": return Color(0.68, 0.16, 0.08, 1.0)
			"attack_cooldown": return Color(0.12, 0.42, 0.14, 1.0)
			"sun_cost": return Color(0.62, 0.38, 0.02, 1.0)
			"max_health": return Color(0.12, 0.36, 0.62, 1.0)
			"all": return Color(0.46, 0.16, 0.62, 1.0)
	return Color(0.14, 0.42, 0.12, 1.0)


static func style_continue_button(btn: Button, enabled: bool) -> void:
	if btn == null:
		return
	VisualAssets.apply_cta_button_style(btn)
	if enabled:
		btn.text = "继续冒险 ▶"
		btn.disabled = false
		btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.72))
		btn.add_theme_color_override("font_outline_color", Color(0.08, 0.16, 0.05))
		btn.add_theme_constant_override("outline_size", 4)
	else:
		btn.text = "请先选择 1 项强化"
		btn.disabled = true
		var dis_sb := StyleBoxFlat.new()
		dis_sb.bg_color = Color(0.44, 0.46, 0.51, 1.0)
		dis_sb.border_color = Color(0.62, 0.65, 0.70, 0.95)
		dis_sb.set_border_width_all(2)
		dis_sb.border_width_bottom = 4
		dis_sb.set_corner_radius_all(10)
		dis_sb.content_margin_left = 18
		dis_sb.content_margin_right = 18
		dis_sb.content_margin_top = 8
		dis_sb.content_margin_bottom = 10
		btn.add_theme_stylebox_override("disabled", dis_sb)
		btn.add_theme_color_override("font_disabled_color", Color(0.95, 0.96, 0.98, 1.0))
		btn.add_theme_color_override("font_outline_color", Color(0.14, 0.15, 0.18, 0.95))
		btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_font_size_override("font_size", FontStyles.sz(19, 21, 24))
	FontStyles.apply_title(btn)


static func style_header_banner(header_panel: Panel, title_lbl: Label, sub_lbl: Label) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.32, 0.19, 0.08, 0.96)
	sb.border_color = Color(0.95, 0.76, 0.24, 1.0)
	sb.set_border_width_all(3)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.42)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	header_panel.add_theme_stylebox_override("panel", sb)

	if title_lbl != null:
		title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(28, 30, 34))
		title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.34))
		title_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.02, 0.98))
		title_lbl.add_theme_constant_override("outline_size", 4)
		FontStyles.apply_title(title_lbl)
	if sub_lbl != null:
		sub_lbl.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
		sub_lbl.add_theme_color_override("font_color", Color(0.99, 0.95, 0.84))
		sub_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.02, 0.92))
		sub_lbl.add_theme_constant_override("outline_size", 2)
