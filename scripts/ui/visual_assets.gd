extends RefCounted
class_name VisualAssets




static var active_theme_id: String = "day_frontyard"
static var _plant_frames_cache: Dictionary = {}
static var _effect_frames_cache: Dictionary = {}
static var _sun_frames_cache: SpriteFrames = null
static var _texture_cache: Dictionary = {}


static func set_active_theme(theme_id: String) -> void :
	active_theme_id = theme_id if theme_id != "" else "day_frontyard"


static func resolve_theme_texture(rel_path: String) -> Texture2D:
	var themed: = "res://assets/themes/%s/%s" % [active_theme_id, rel_path]
	if ResourceLoader.exists(themed):
		return get_texture(themed)
	return get_texture("res://assets/" + rel_path)


static func get_texture(res_path: String) -> Texture2D:
	if _texture_cache.has(res_path):
		return _texture_cache[res_path]
	if ResourceLoader.exists(res_path):
		var tex: = load(res_path) as Texture2D
		_texture_cache[res_path] = tex
		return tex
	return null


static func get_plant_card_texture(plant_id: String) -> Texture2D:
	if plant_id == "imitater":
		return ImitaterVisuals.get_card_texture()
	var path: = "res://assets/cards/card_%s.png" % plant_id
	var tex: = get_texture(path)
	if tex != null:
		return tex
	var compact_path: = "res://assets/cards/card_%s.png" % plant_id.replace("_", "")
	tex = get_texture(compact_path)
	if tex != null:
		return tex
	return get_texture("res://assets/cards/card_peashooter.png")


static func get_plant_portrait(plant_id: String) -> Texture2D:
	if plant_id == "imitater":
		return ImitaterVisuals.get_portrait_texture()
	if plant_id in ["wallnut", "tall_nut", "explode_o_nut", "giant_wallnut", "cob_cannon"]:
		return get_texture("res://assets/plants/%s/idle/frame_00.png" % plant_id)
	var frame0: = "res://assets/plants/%s/frame_00.png" % plant_id
	var tex: = get_texture(frame0)
	if tex != null:
		return tex
	return get_texture("res://assets/ui/icon_upgrade.png")


static func get_zombie_portrait(zombie_id: String) -> Texture2D:
	return ZombieVisualAssets.get_zombie_portrait(zombie_id)


const BOSS_PORTRAIT_BY_ID: = {
	"pansidong_queen": "a2_spider_queen", "baiguling_banner": "a3_baiguling_marshal", "baiguling_lord": "a3_baiguling_lord", "red_eye_tyrant": "a3_red_eye_tyrant", "dr_zomboss": "a4_dr_zomboss", 
}


static func get_boss_portrait(id_or_variant: String) -> Texture2D:
	var stem: = str(BOSS_PORTRAIT_BY_ID.get(id_or_variant, id_or_variant))
	var path: = "res://assets/ui/bosses/%s.png" % stem
	var tex: = get_texture(path) if stem != "" else null
	return tex if tex != null else ZombieVisualAssets.get_zombie_portrait(id_or_variant)


static func get_plant_frames(plant_id: String) -> SpriteFrames:
	if plant_id == "imitater":
		return ImitaterVisuals.get_sprite_frames()
	if _plant_frames_cache.has(plant_id):
		return _plant_frames_cache[plant_id]

	var sf: = SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	if plant_id in ["wallnut", "tall_nut", "explode_o_nut", "giant_wallnut"]:
		_add_dir_frames(sf, "idle", "res://assets/plants/%s/idle" % plant_id, 10.0, true);_add_dir_frames(sf, "cracked1", "res://assets/plants/%s/cracked1" % plant_id, 10.0, true)
		_add_dir_frames(sf, "cracked2", "res://assets/plants/%s/cracked2" % plant_id, 10.0, true); if DirAccess.dir_exists_absolute("res://assets/plants/%s/roll" % plant_id): _add_dir_frames(sf, "roll", "res://assets/plants/%s/roll" % plant_id, 10.0 if plant_id == "explode_o_nut" else 7.0, true)
	elif plant_id == "cob_cannon":
		_add_dir_frames(sf, "idle", "res://assets/plants/cob_cannon/idle", 12.0, true); _add_dir_frames(sf, "unarmed", "res://assets/plants/cob_cannon/unarmed", 12.0, true); _add_dir_frames(sf, "charge", "res://assets/plants/cob_cannon/charge", 12.0, false); _add_dir_frames(sf, "shoot", "res://assets/plants/cob_cannon/shoot", 12.0, false)
	else:
		var fps: = 10.0 if plant_id in ["cherry_bomb", "jalapeno", "ice_shroom", "doom_shroom"] else 12.0
		_add_dir_frames(sf, "idle", "res://assets/plants/%s" % plant_id, fps, true)
		if plant_id == "sun_shroom":
			_add_dir_frames(sf, "big", "res://assets/plants/sun_shroom/big", 12.0, true)
		for opt_anim in [["init", 10.0, true], ["attack", 22.0 if plant_id == "fume_shroom" else (16.0 if plant_id == "gloom_shroom" else 14.0), false], ["digest", 10.0, true]]:
			var o_dir: = "res://assets/plants/%s/%s" % [plant_id, str(opt_anim[0])]
			if DirAccess.dir_exists_absolute(o_dir):
				_add_dir_frames(sf, str(opt_anim[0]), o_dir, float(opt_anim[1]), bool(opt_anim[2]))
		for dmg_anim: String in ["cracked1", "cracked2"]:
			var d_dir: = "res://assets/plants/%s/%s" % [plant_id, dmg_anim]
			if DirAccess.dir_exists_absolute(d_dir):
				_add_dir_frames(sf, dmg_anim, d_dir, fps, true)

	_plant_frames_cache[plant_id] = sf
	return sf


static func get_zombie_frames(zombie_id: String) -> SpriteFrames:
	return ZombieVisualAssets.get_zombie_frames(zombie_id, active_theme_id)


static func get_effect_frames(effect_id: String, fps: float = 14.0, loop: bool = false) -> SpriteFrames:
	var cache_key: = "%s:%.1f:%s" % [effect_id, fps, str(loop)]
	if _effect_frames_cache.has(cache_key):
		return _effect_frames_cache[cache_key]
	var sf: = SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	_add_dir_frames(sf, "play", "res://assets/effects/%s" % effect_id, fps, loop)
	_effect_frames_cache[cache_key] = sf
	return sf


static func get_sun_frames() -> SpriteFrames:
	if _sun_frames_cache != null:
		return _sun_frames_cache
	var sf: = SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	_add_dir_frames(sf, "idle", "res://assets/effects/sun", 14.0, true)
	_sun_frames_cache = sf
	return sf


static func _add_dir_frames(sf: SpriteFrames, anim_name: String, dir_path: String, fps: float, loop: bool) -> void :
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)

	var dir: = DirAccess.open(dir_path)
	if dir == null:
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var fname: = dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var clean: = fname.trim_suffix(".import") if fname.ends_with(".png.import") else (fname if fname.ends_with(".png") else "")
			if clean != "" and clean != "back.png" and not (clean in files):
				files.append(clean)
		fname = dir.get_next()
	dir.list_dir_end()
	files.sort()

	for f in files:
		var tex: = get_texture(dir_path + "/" + f)
		if tex:
			sf.add_frame(anim_name, tex)


static func make_style_texture(path: String, ml: int, mt: int, mr: int, mb: int, cl: int = 12, ct: int = 8, cr: int = 12, cb: int = 8) -> StyleBoxTexture:
	var sb: = StyleBoxTexture.new()
	sb.texture = get_texture(path)
	sb.texture_margin_left = ml
	sb.texture_margin_top = mt
	sb.texture_margin_right = mr
	sb.texture_margin_bottom = mb
	sb.content_margin_left = cl
	sb.content_margin_top = ct
	sb.content_margin_right = cr
	sb.content_margin_bottom = cb
	return sb


static func make_dialog_style() -> StyleBoxTexture:
	return make_style_texture("res://assets/ui/dialog_panel.png", 68, 68, 72, 72, 26, 22, 26, 26)


static func make_wood_panel_style(bg_color: Color = Color(0.24, 0.14, 0.06, 0.9), border_color: Color = Color(0.56, 0.38, 0.16, 1.0)) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func apply_cta_button_style(btn: Button) -> void :
	if btn == null:
		return
	var normal: = make_style_texture("res://assets/ui/primary_btn_normal.png", 36, 10, 35, 10, 18, 8, 18, 10)
	var hover: = make_style_texture("res://assets/ui/primary_btn_hover.png", 36, 10, 35, 10, 18, 8, 18, 10)
	var pressed: = make_style_texture("res://assets/ui/primary_btn_pressed.png", 36, 10, 35, 10, 18, 10, 18, 8)
	var disabled: = make_style_texture("res://assets/ui/primary_btn_disabled.png", 36, 10, 35, 10, 18, 8, 18, 10)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.68))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.88))
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.88, 0.56))
	btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.65, 0.6))
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.16, 0.05))
	btn.add_theme_constant_override("outline_size", 5)
	FontStyles.apply_title(btn)


static func apply_stone_button_style(btn: Button) -> void :
	if btn == null:
		return
	var normal: = make_style_texture("res://assets/ui/stone_btn_normal.png", 36, 10, 35, 10, 18, 8, 18, 10)
	var hover: = make_style_texture("res://assets/ui/stone_btn_hover.png", 36, 10, 35, 10, 18, 8, 18, 10)
	var pressed: = make_style_texture("res://assets/ui/stone_btn_pressed.png", 36, 10, 35, 10, 18, 10, 18, 8)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", Color(0.88, 1.0, 0.72))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.76))
	btn.add_theme_color_override("font_pressed_color", Color(0.75, 0.9, 0.6))
	btn.add_theme_color_override("font_outline_color", Color(0.1, 0.14, 0.06))
	btn.add_theme_constant_override("outline_size", 4)
	FontStyles.apply_title(btn)


static func apply_small_button_style(btn: Button) -> void :
	if btn == null:
		return


	var normal: = make_style_texture("res://assets/ui/small_btn_plain_normal.png", 14, 6, 14, 6, 12, 4, 12, 4)
	var hover: = make_style_texture("res://assets/ui/small_btn_plain_hover.png", 14, 6, 14, 6, 12, 4, 12, 4)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", Color(0.96, 0.94, 0.82))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.95))
	btn.add_theme_color_override("font_outline_color", Color(0.15, 0.12, 0.05))
	btn.add_theme_constant_override("outline_size", 3)


static func make_health_bar_styles(fill_color: Color) -> Dictionary:
	var bg: = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.08, 0.85)
	bg.border_color = Color(0.02, 0.02, 0.02, 0.95)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)

	var fill: = StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	return {"background": bg, "fill": fill}


static func apply_button_icon(btn: Button, icon_path: String, max_width: int = 26) -> void :
	if btn == null:
		return
	var tex: = get_texture(icon_path)
	if tex == null:
		return
	btn.icon = tex
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", maxi(max_width, 22) if PlatformProfile.is_touch_ui() else max_width)


static func make_icon(icon_path: String, icon_size: float) -> TextureRect:
	var rect: = TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.custom_minimum_size = Vector2(icon_size, icon_size)
	rect.texture = get_texture(icon_path)
	rect.size = Vector2(icon_size, icon_size)
	return rect


static func add_hover_pop(btn: BaseButton, scale_factor: float = 1.05) -> void :
	if btn == null:
		return
	btn.mouse_entered.connect( func() -> void :
		if btn.disabled:
			return
		btn.pivot_offset = btn.size * 0.5
		var tw: = btn.create_tween()
		tw.tween_property(btn, "scale", Vector2(scale_factor, scale_factor), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect( func() -> void :
		btn.pivot_offset = btn.size * 0.5
		var tw: = btn.create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.1)
	)
