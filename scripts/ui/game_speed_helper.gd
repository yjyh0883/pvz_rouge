extends RefCounted
class_name GameSpeedHelper



const FACTOR_KEY: = "player_speed"
const ICON_1X_PATH: = "res://assets/ui/ui_speed_1x.png"
const ICON_2X_PATH: = "res://assets/ui/ui_speed_2x.png"
const SPEED_NORMAL: = 1.0
const SPEED_FAST: = 2.0

static var preferred_speed: float = SPEED_NORMAL


static func is_fast() -> bool:
	return preferred_speed >= SPEED_FAST - 0.01


static func set_speed(speed_val: float, hud: HUD = null) -> float:
	preferred_speed = SPEED_FAST if speed_val >= 1.5 else SPEED_NORMAL
	var eff: = apply_preferred()
	if hud != null:
		refresh_button(hud)
	return eff


static func toggle_speed(hud: HUD = null) -> float:
	var next_spd: = SPEED_NORMAL if is_fast() else SPEED_FAST
	var eff: = set_speed(next_spd, hud)
	Sfx.play("ui_click", 0.04, -3.0)
	if hud != null and hud.speed_button != null:
		FeedbackFX.pulse_control(hud.speed_button, 1.12)
	return eff


static func apply_preferred() -> float:
	if is_fast():
		return FactorComposer.set_time_scale_factor(FACTOR_KEY, SPEED_FAST)
	return FactorComposer.clear_time_scale_factor(FACTOR_KEY)


static func clear_active_scale() -> void :
	FactorComposer.clear_time_scale_factor(FACTOR_KEY)


static func reset_preference() -> void :
	preferred_speed = SPEED_NORMAL
	clear_active_scale()


static func ensure_speed_button(hud: HUD) -> Button:
	if hud == null:
		return null
	if hud.speed_button != null and is_instance_valid(hud.speed_button):
		refresh_button(hud)
		return hud.speed_button
	var btn: = Button.new()
	btn.name = "SpeedButton"
	btn.text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.offset_left = 1072.0
	btn.offset_top = 14.0
	btn.offset_right = 1140.0
	btn.offset_bottom = 68.0
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	PauseMenu.apply_pvz_stone_button(btn, Color(0.88, 1.0, 0.72), Color(1.0, 0.94, 0.56), true)
	VisualAssets.add_hover_pop(btn, 1.05)

	var ico: = TextureRect.new()
	ico.name = "SpeedIcon"
	ico.position = Vector2(7.0, 16.0)
	ico.size = Vector2(22.0, 22.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(ico)

	var badge: = Label.new()
	badge.name = "SpeedBadge"
	badge.position = Vector2(30.0, 13.0)
	badge.size = Vector2(34.0, 28.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", FontStyles.sz(16, 22, 25))
	badge.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.98))
	badge.add_theme_constant_override("outline_size", 4)
	FontStyles.apply_title(badge)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(badge)

	btn.pressed.connect(Callable(hud, "_toggle_speed"))
	hud.speed_button = btn
	hud.add_child(btn)
	refresh_button(hud)
	return btn


static func refresh_button(hud: HUD) -> void :
	if hud == null or hud.speed_button == null or not is_instance_valid(hud.speed_button):
		return
	var fast: = is_fast()
	var compact_h: = hud.speed_button.size.y > 1.0 and hud.speed_button.size.y <= 48.0
	var is_mob: = PlatformProfile.is_mobile()
	var ico: = hud.speed_button.get_node_or_null("SpeedIcon") as TextureRect
	if ico != null:
		ico.texture = VisualAssets.get_texture(ICON_2X_PATH if fast else ICON_1X_PATH)
		ico.position = Vector2(7.0, 14.0) if is_mob else (Vector2(6.0, 10.0) if compact_h else Vector2(7.0, 16.0))
		ico.size = Vector2(26.0, 26.0) if is_mob else (Vector2(20.0, 20.0) if compact_h else Vector2(22.0, 22.0))
	var badge: = hud.speed_button.get_node_or_null("SpeedBadge") as Label
	if badge != null:
		badge.text = "2x" if fast else "1x"
		badge.position = Vector2(34.0, 11.0) if is_mob else (Vector2(28.0, 8.0) if compact_h else Vector2(30.0, 13.0))
		badge.size = Vector2(36.0, 32.0) if is_mob else (Vector2(30.0, 24.0) if compact_h else Vector2(34.0, 28.0))
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", FontStyles.sz(18, 22, 25) if is_mob else (14 if compact_h else FontStyles.sz(16, 22, 25)))
		badge.add_theme_color_override("font_color", Color(1.0, 0.9, 0.28) if fast else Color(1.0, 0.99, 0.95))
	hud.speed_button.self_modulate = Color(1.12, 1.06, 0.86, 1.0) if fast else Color.WHITE
	var key_lbl: = SaveService.get_key_label(SaveService.get_action_keycode("speed_toggle"))
	hud.speed_button.tooltip_text = ""
