extends RefCounted
class_name MobileHudStyleHelper



static var _imitater_mat: ShaderMaterial = null


static func _get_imitater_mat() -> ShaderMaterial:
	if _imitater_mat == null:
		var sh: = load("res://assets/shaders/imitater_grayscale.gdshader") as Shader
		if sh != null:
			_imitater_mat = ShaderMaterial.new()
			_imitater_mat.shader = sh
			_imitater_mat.set_shader_parameter("gray_strength", 0.95)
			_imitater_mat.set_shader_parameter("whiteness", 0.1)
			_imitater_mat.set_shader_parameter("brightness", 0.03)
			_imitater_mat.set_shader_parameter("contrast", 1.06)
			_imitater_mat.set_shader_parameter("tint_color", Color(0.95, 0.96, 0.98, 1.0))
	return _imitater_mat


static func _get_sun_icon_tex() -> Texture2D:
	var sf: = VisualAssets.get_sun_frames()
	if sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") > 0:
		return sf.get_frame_texture("idle", 0)
	return VisualAssets.get_texture("res://assets/ui/icon_sun.png")


static func make_round_tool_style(bg: Color, border: Color, radius: int, border_w: int = 3) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(maxi(4, radius))
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


static func ensure_sun_pill(hud: HUD, pos: Vector2, w: float, h: float, visible_flag: bool) -> Panel:
	var pill: = hud.get_node_or_null("MobileSunPill") as Panel
	if pill == null:
		pill = Panel.new()
		pill.name = "MobileSunPill"
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: = StyleBoxFlat.new()
		sb.bg_color = Color(0.56, 0.27, 0.09, 0.96)
		sb.border_color = Color(0.24, 0.1, 0.03, 1.0)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		pill.add_theme_stylebox_override("panel", sb)
		var plate: = Panel.new()
		plate.name = "SunPlate"
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb: = StyleBoxFlat.new()
		psb.bg_color = Color(0.95, 0.92, 0.72, 0.98)
		psb.border_color = Color(0.45, 0.24, 0.08, 0.75)
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(4)
		plate.add_theme_stylebox_override("panel", psb)
		pill.add_child(plate)
		var ico: = TextureRect.new()
		ico.name = "SunIcon"
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture = _get_sun_icon_tex()
		pill.add_child(ico)
		hud.add_child(pill)
	pill.position = pos
	pill.size = Vector2(w, h)
	pill.visible = visible_flag
	var px: = roundf(h * 0.73)
	var pw: = maxf(44.0, w - px - 5.0)
	var plate_n: = pill.get_node_or_null("SunPlate") as Panel
	if plate_n != null:
		plate_n.position = Vector2(px, 4.0)
		plate_n.size = Vector2(pw, maxf(20.0, h - 8.0))
	var ico_r: = pill.get_node_or_null("SunIcon") as TextureRect
	if ico_r != null:
		var id: = h + 4.0
		ico_r.position = Vector2(-4.0, -2.0)
		ico_r.size = Vector2(id, id)
	if hud.sun_label != null:
		if hud.sun_label.get_parent() != pill:
			hud.sun_label.reparent(pill, false)
		hud.sun_label.position = Vector2(px, 2.0)
		hud.sun_label.size = Vector2(pw, h - 4.0)
		hud.sun_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hud.sun_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hud.sun_label.add_theme_font_size_override("font_size", clampi(FontStyles.sz(int(round(h * 0.59)), 24, 30), 24, 30))
		hud.sun_label.add_theme_color_override("font_color", Color(0.12, 0.06, 0.02, 1.0))
		hud.sun_label.add_theme_constant_override("outline_size", 0)
	if hud.seed_bank_panel != null:
		hud.seed_bank_panel.visible = false
	return pill


static func restore_desktop_sun(hud: HUD) -> void :
	var pill: = hud.get_node_or_null("MobileSunPill") as Panel
	if pill != null:
		pill.visible = false
	var sun_panel: = hud.seed_bank_panel.get_node_or_null("SunPanel") if hud.seed_bank_panel != null else null
	if hud.sun_label != null and sun_panel != null and hud.sun_label.get_parent() != sun_panel:
		hud.sun_label.reparent(sun_panel, false)
	if hud.sun_label != null:
		hud.sun_label.offset_left = 10.0;hud.sun_label.offset_top = 65.0
		hud.sun_label.offset_right = 68.0;hud.sun_label.offset_bottom = 86.0
		hud.sun_label.add_theme_font_size_override("font_size", 17)
		hud.sun_label.add_theme_color_override("font_color", Color(0.14, 0.08, 0.02, 1.0))
		hud.sun_label.add_theme_constant_override("outline_size", 0)
	if hud.seed_bank_panel != null:
		hud.seed_bank_panel.visible = not hud.is_conveyor_active()


static func apply_landscape_card(card: PlantCard, w: float, h: float) -> void :
	if card == null:
		return
	card.clip_contents = false
	if card.card_texture != null:
		card.card_texture.visible = false
	var bg: = card.get_node_or_null("MobileCardBg") as Pvz2CardBackdrop
	if bg == null:
		bg = Pvz2CardBackdrop.new()
		bg.name = "MobileCardBg"
		card.add_child(bg)
		card.move_child(bg, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = 0.0;bg.offset_top = 0.0
	bg.offset_right = 0.0;bg.offset_bottom = 0.0
	bg.visible = true

	var por: = card.get_node_or_null("MobilePortrait") as TextureRect
	if por == null:
		por = TextureRect.new()
		por.name = "MobilePortrait"
		por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		por.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(por)
		card.move_child(por, 1)
	por.position = Vector2(1.0, 1.0)
	por.size = Vector2(maxf(40.0, w * 0.52), h - 2.0)
	por.visible = true
	refresh_landscape_card_visual(card)

	if card.cost_pill != null:
		card.cost_pill.visible = false
	if card.star_label != null:
		card.star_label.offset_left = w * 0.47;card.star_label.offset_top = 2.0
		card.star_label.offset_right = w - 3.0;card.star_label.offset_bottom = h * 0.48
		card.star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.star_label.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
		card.star_label.add_theme_color_override("font_outline_color", Color(0.07, 0.04, 0.02))
		card.star_label.add_theme_constant_override("outline_size", 3)
	if card.cost_label != null:
		card.cost_label.offset_left = w * 0.47;card.cost_label.offset_top = h * 0.49
		card.cost_label.offset_right = w - 4.0;card.cost_label.offset_bottom = h - 4.0
		card.cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card.cost_label.add_theme_font_size_override("font_size", clampi(FontStyles.sz(int(round(h * 0.36)), 22, 27), 22, 27))
		card.cost_label.add_theme_constant_override("outline_size", 0)
		card.cost_label.add_theme_constant_override("shadow_offset_x", 0)
		card.cost_label.add_theme_constant_override("shadow_offset_y", 0)
		sync_landscape_affordability(card)


static func sync_landscape_affordability(card: PlantCard) -> void:
	if card == null or card.cost_label == null or card.size.x <= card.size.y:
		return
	card.cost_label.add_theme_color_override("font_color", Color(0.10, 0.06, 0.02, 1.0) if card.is_affordable else Color(0.76, 0.08, 0.06, 1.0))


static func refresh_landscape_card_visual(card: PlantCard) -> void :
	if card == null:
		return
	var bg: = card.get_node_or_null("MobileCardBg") as Pvz2CardBackdrop
	if bg != null:
		bg.is_imitater = card.is_imitater
		bg.star_level = card.star_level
		bg.queue_redraw()
	var por: = card.get_node_or_null("MobilePortrait") as TextureRect
	if por != null:
		var tex: = VisualAssets.get_plant_portrait(card.plant_id)
		if tex == null and card.card_texture != null:
			tex = card.card_texture.texture
		por.texture = tex
		por.material = _get_imitater_mat() if card.is_imitater else null
		por.modulate = Color.WHITE


static func restore_portrait_card(card: PlantCard) -> void :
	if card == null:
		return
	if card.card_texture != null:
		card.card_texture.visible = true
	var bg: = card.get_node_or_null("MobileCardBg") as Control
	if bg != null:
		bg.visible = false
	var por: = card.get_node_or_null("MobilePortrait") as Control
	if por != null:
		por.visible = false
	if card.cost_pill != null:
		card.cost_pill.visible = true
	if card.star_label != null:
		card.star_label.offset_left = 2.0;card.star_label.offset_top = 1.0
		card.star_label.offset_bottom = 17.0
		card.star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.star_label.add_theme_font_size_override("font_size", 11)
	if card.cost_label != null:
		card.cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.cost_label.add_theme_font_size_override("font_size", 13)
		card.cost_label.add_theme_color_override("font_color", Color(0.12, 0.08, 0.02, 1.0))
		card.cost_label.add_theme_constant_override("outline_size", 0)


static func apply_mobile_shovel_style(hud: HUD, tool_sz: float) -> void :
	if hud == null or hud.shovel_button == null:
		return
	hud.shovel_button.flat = false
	var r: = int(round(tool_sz * 0.5))
	var bg: = hud.shovel_button.get_node_or_null("ShovelBg") as Control
	if bg != null: bg.visible = false
	var ico: = hud.shovel_button.get_node_or_null("ShovelIcon") as Control
	if ico != null:
		var pad: = roundf(tool_sz * 0.10)
		ico.offset_left = pad;ico.offset_top = pad;ico.offset_right = - pad;ico.offset_bottom = - pad
	var slbl: = hud.shovel_button.get_node_or_null("MobileShovelLabel") as Control
	if slbl != null: slbl.visible = false
	var n_sb: = make_round_tool_style(Color(0.1, 0.34, 0.32, 0.94), Color(0.42, 0.92, 0.78, 1.0), r, 3)
	var p_sb: = make_round_tool_style(Color(0.16, 0.48, 0.44, 0.98), Color(1.0, 0.92, 0.44, 1.0), r, 3)
	hud.shovel_button.add_theme_stylebox_override("normal", n_sb)
	hud.shovel_button.add_theme_stylebox_override("hover", n_sb)
	hud.shovel_button.add_theme_stylebox_override("pressed", p_sb)
	hud.shovel_button.add_theme_stylebox_override("focus", n_sb)
	if hud.shovel_border != null:
		var sel_sb: = StyleBoxFlat.new()
		sel_sb.bg_color = Color(1.0, 0.52, 0.16, 0.22);sel_sb.border_color = Color(1.0, 0.86, 0.26, 1.0)
		sel_sb.set_border_width_all(4);sel_sb.set_corner_radius_all(r)
		hud.shovel_border.add_theme_stylebox_override("panel", sel_sb)


static func restore_desktop_shovel_style(hud: HUD) -> void :
	if hud == null or hud.shovel_button == null:
		return
	hud.shovel_button.flat = true
	var bg: = hud.shovel_button.get_node_or_null("ShovelBg") as Control
	if bg != null: bg.visible = true
	var ico: = hud.shovel_button.get_node_or_null("ShovelIcon") as Control
	if ico != null:
		ico.offset_left = 8.0;ico.offset_top = 8.0;ico.offset_right = -8.0;ico.offset_bottom = -8.0
	var slbl: = hud.shovel_button.get_node_or_null("MobileShovelLabel") as Control
	if slbl != null: slbl.visible = false
	var empty_sb: = StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		hud.shovel_button.add_theme_stylebox_override(st, empty_sb)
	if hud.shovel_border != null:
		var sh_sb: = StyleBoxFlat.new()
		sh_sb.bg_color = Color(1.0, 0.4, 0.2, 0.22);sh_sb.border_color = Color(1.0, 0.45, 0.2, 1.0)
		sh_sb.set_border_width_all(3);sh_sb.set_corner_radius_all(8)
		hud.shovel_border.add_theme_stylebox_override("panel", sh_sb)
