extends RefCounted
class_name LastStandHudFx


static func sync(hud: CanvasLayer, active: bool) -> void :
	if hud == null:
		return
	var previous: Node = hud.get_node_or_null("LastStandVignette")
	var lives: Control = hud.get("lives_panel") as Control
	if not active:
		if previous != null: previous.queue_free()
		if lives != null and lives.has_node("LastStandGlow"): lives.get_node("LastStandGlow").queue_free()
		return
	if previous != null:
		return
	var gradient: = Gradient.new()
	gradient.set_offset(0, 0.48)
	gradient.set_color(0, Color(0.3, 0.01, 0.02, 0.0))
	gradient.set_color(1, Color(0.36, 0.01, 0.03, 0.25))
	var texture: = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var vignette: = TextureRect.new()
	vignette.name = "LastStandVignette"
	vignette.texture = texture
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.z_index = -1
	hud.add_child(vignette)
	if lives == null:
		return
	var glow: = Panel.new()
	glow.name = "LastStandGlow"
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rim: = StyleBoxFlat.new()
	rim.bg_color = Color(0.52, 0.05, 0.08, 0.07)
	rim.border_color = Color(0.98, 0.28, 0.3, 0.82)
	rim.set_border_width_all(2)
	rim.set_corner_radius_all(6)
	glow.add_theme_stylebox_override("panel", rim)
	lives.add_child(glow)
	var pulse: Tween = glow.create_tween().set_loops()
	pulse.tween_property(glow, "self_modulate:a", 0.34, 0.65).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(glow, "self_modulate:a", 0.82, 0.65).set_trans(Tween.TRANS_SINE)
