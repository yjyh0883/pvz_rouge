extends RefCounted
class_name PlantAlmanacStageHelper

## 植物图鉴右侧实景微缩动态舞台窗（待机播放 / 点击按 attack->shoot->弹跳反馈 / 锁定显示真实可见锁章）

static var _bounds_cache: Dictionary = {}

const STAGE_BG_PATHS := {
	"day": "res://assets/backgrounds/lawn_day.jpg",
	"night": "res://assets/backgrounds/lawn_night.jpg",
	"water": "res://assets/backgrounds/lawn_pool_day.jpg",
	"roof": "res://assets/backgrounds/lawn_roof_day.jpg",
}


static func create_stage(parent: Control, pos: Vector2, sz: Vector2, on_click: Callable) -> Dictionary:
	var host := Panel.new()
	host.name = "StageWindowHost"
	host.position = pos
	host.size = sz
	host.clip_contents = true
	host.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.28, 0.44, 0.20), Color(0.50, 0.31, 0.14), 3, 10))
	parent.add_child(host)

	var bg := TextureRect.new()
	bg.name = "StageLawnBg"
	bg.position = Vector2(3.0, 3.0)
	bg.size = sz - Vector2(6.0, 6.0)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.texture = VisualAssets.get_texture(STAGE_BG_PATHS["day"])
	host.add_child(bg)

	var wash := ColorRect.new()
	wash.position = Vector2(3.0, 3.0)
	wash.size = sz - Vector2(6.0, 6.0)
	wash.color = Color(1.0, 0.98, 0.90, 0.14)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(wash)

	var anim := AnimatedSprite2D.new()
	anim.name = "StageAnim"
	anim.centered = true
	anim.position = Vector2(sz.x * 0.5, sz.y * 0.55)
	host.add_child(anim)

	var portrait := TextureRect.new()
	portrait.name = "DetailPortrait"
	portrait.position = Vector2(10.0, 8.0)
	portrait.size = sz - Vector2(20.0, 16.0)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(portrait)

	var btn := Button.new()
	btn.name = "StageClickBtn"
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(on_click)
	host.add_child(btn)

	return {
		"host": host,
		"bg": bg,
		"anim": anim,
		"portrait": portrait,
		"btn": btn,
		"size": sz,
		"base_scale": Vector2.ONE,
		"base_pos": anim.position,
		"tween": null,
	}


static func _get_used_bounds(plant_id: String, tex: Texture2D) -> Rect2:
	if _bounds_cache.has(plant_id):
		return _bounds_cache[plant_id] as Rect2
	if tex == null:
		return Rect2(0, 0, 80, 80)
	var tw := maxf(1.0, float(tex.get_width()))
	var th := maxf(1.0, float(tex.get_height()))
	var fallback := Rect2(0, 0, tw, th)
	var img := tex.get_image()
	if img == null or img.is_empty():
		return fallback
	if img.is_compressed() and img.decompress() != OK:
		return fallback
	var used := img.get_used_rect()
	var res := Rect2(used.position, used.size) if (used.size.x > 4 and used.size.y > 4) else fallback
	_bounds_cache[plant_id] = res
	return res


static func _kill_tween(stage: Dictionary) -> void:
	var tw_v: Variant = stage.get("tween", null)
	if tw_v is Tween and (tw_v as Tween).is_valid():
		(tw_v as Tween).kill()
	stage["tween"] = null


static func show_plant(stage: Dictionary, pd: PlantData, locked: bool) -> void:
	if stage.is_empty() or pd == null:
		return
	_kill_tween(stage)
	var host := stage["host"] as Panel
	var bg := stage["bg"] as TextureRect
	var anim := stage["anim"] as AnimatedSprite2D
	var portrait := stage["portrait"] as TextureRect
	var btn := stage["btn"] as Button
	var sz := stage["size"] as Vector2
	if not is_instance_valid(host) or not is_instance_valid(anim) or not is_instance_valid(portrait):
		return

	var bkey := PlantAlmanacCardHelper.get_biome_key(pd)
	var bg_tex := VisualAssets.get_texture(str(STAGE_BG_PATHS.get(bkey, STAGE_BG_PATHS["day"])))
	if bg_tex != null:
		bg.texture = bg_tex
	bg.modulate = Color(0.76, 0.78, 0.84) if locked else Color(1.05, 1.03, 0.98)
	btn.disabled = locked

	if locked:
		anim.stop()
		anim.visible = false
		portrait.texture = VisualAssets.get_plant_portrait(pd.plant_id)
		portrait.self_modulate = Color(0.24, 0.26, 0.30, 0.92)
		portrait.visible = true
		UiLockIconHelper.set_node_lock_icon(portrait, true, (portrait.size - Vector2(34.0, 34.0)) * 0.5, 34.0)
		return

	UiLockIconHelper.set_node_lock_icon(portrait, false, Vector2.ZERO, 34.0)
	portrait.visible = false
	var sf := VisualAssets.get_plant_frames(pd.plant_id)
	anim.sprite_frames = sf
	anim.visible = true
	var ref_tex: Texture2D = VisualAssets.get_plant_portrait(pd.plant_id)
	if sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") > 0:
		ref_tex = sf.get_frame_texture("idle", 0)
		anim.play("idle")
	var used := _get_used_bounds(pd.plant_id, ref_tex)
	var fit_w := sz.x - 20.0
	var fit_h := sz.y - 20.0
	var sc := minf(fit_w / maxf(1.0, used.size.x), fit_h / maxf(1.0, used.size.y))
	sc = clampf(sc, 0.25, 2.2)
	var base_scale := Vector2(sc, sc)
	var tex_sz := Vector2(float(ref_tex.get_width()), float(ref_tex.get_height())) if ref_tex != null else used.size
	var cx_off := ((used.position.x + used.size.x * 0.5) - tex_sz.x * 0.5) * sc
	var bot_off := ((used.position.y + used.size.y) - tex_sz.y * 0.5) * sc
	var base_pos := Vector2(sz.x * 0.5 - cx_off, (sz.y - 10.0) - bot_off)
	stage["base_scale"] = base_scale
	stage["base_pos"] = base_pos
	anim.position = base_pos
	anim.scale = base_scale * 0.88
	if anim.is_inside_tree():
		var tw := anim.create_tween()
		tw.tween_property(anim, "scale", base_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stage["tween"] = tw
	else:
		anim.scale = base_scale


static func trigger_click_action(stage: Dictionary, pd: PlantData) -> void:
	if stage.is_empty() or pd == null:
		return
	var anim := stage["anim"] as AnimatedSprite2D
	if anim == null or not is_instance_valid(anim) or not anim.visible:
		return
	_kill_tween(stage)
	Sfx.play("ui_click", 0.04)
	var base_s := stage.get("base_scale", Vector2.ONE) as Vector2
	var sf := anim.sprite_frames
	if sf != null:
		for act: String in ["attack", "shoot"]:
			if sf.has_animation(act) and sf.get_frame_count(act) > 0:
				anim.play(act)
				var fps := maxf(4.0, sf.get_animation_speed(act))
				var dur := clampf(float(sf.get_frame_count(act)) / fps, 0.25, 1.2)
				if anim.is_inside_tree():
					var tw_a := anim.create_tween()
					tw_a.tween_interval(dur)
					tw_a.tween_callback(func() -> void:
						if is_instance_valid(anim) and anim.sprite_frames != null and anim.sprite_frames.has_animation("idle"):
							anim.play("idle")
					)
					stage["tween"] = tw_a
				return
	if anim.is_inside_tree():
		var tw := anim.create_tween()
		tw.tween_property(anim, "scale", Vector2(base_s.x * 1.14, base_s.y * 0.88), 0.07)
		tw.tween_property(anim, "scale", Vector2(base_s.x * 0.94, base_s.y * 1.08), 0.08)
		tw.tween_property(anim, "scale", base_s, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stage["tween"] = tw
