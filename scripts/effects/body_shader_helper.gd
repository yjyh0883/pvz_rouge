extends RefCounted
class_name BodyShaderHelper

## 角色体表着色器助手：管理模仿者灰白滤镜、水平世界坐标软裁切（出土/入水/垂吊）及动画联动

const IMITATER_SHADER_PATH := "res://assets/shaders/imitater_grayscale.gdshader"
const BODY_CLIP_SHADER_PATH := "res://assets/shaders/body_clip.gdshader"
const WATER_RIPPLE_DIR := "res://assets/effects/water_ripple"
const WATER_LINE_OFFSET_Y := 12.0

static var _imitater_shader: Shader = null
static var _clip_shader: Shader = null
static var _ripple_frames: SpriteFrames = null


static func get_imitater_shader() -> Shader:
	if _imitater_shader == null and ResourceLoader.exists(IMITATER_SHADER_PATH):
		_imitater_shader = load(IMITATER_SHADER_PATH) as Shader
	return _imitater_shader


static func get_body_clip_shader() -> Shader:
	if _clip_shader == null and ResourceLoader.exists(BODY_CLIP_SHADER_PATH):
		_clip_shader = load(BODY_CLIP_SHADER_PATH) as Shader
	return _clip_shader


static func apply_imitater_shader(target: CanvasItem, gray_strength: float = 0.92) -> ShaderMaterial:
	var sh := get_imitater_shader()
	if target == null or not is_instance_valid(target) or sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("gray_strength", clampf(gray_strength, 0.0, 1.0))
	target.material = mat
	return mat


static func apply_body_clip(target: CanvasItem, cutoff_y: float, fade_width: float = 4.0, clip_above: bool = false, water_rim_width: float = 0.0) -> ShaderMaterial:
	var sh := get_body_clip_shader()
	if target == null or not is_instance_valid(target) or sh == null:
		return null
	var mat: ShaderMaterial = null
	if target.material is ShaderMaterial and (target.material as ShaderMaterial).shader == sh:
		mat = target.material as ShaderMaterial
	else:
		mat = ShaderMaterial.new()
		mat.shader = sh
		target.material = mat
	mat.set_shader_parameter("cutoff_y", cutoff_y)
	mat.set_shader_parameter("fade_width", maxf(0.0, fade_width))
	mat.set_shader_parameter("clip_above", clip_above)
	mat.set_shader_parameter("use_world_coordinates", true)
	mat.set_shader_parameter("water_rim_width", maxf(0.0, water_rim_width))
	return mat


static func clear_body_clip(target: CanvasItem) -> void:
	if target == null or not is_instance_valid(target):
		return
	var sh := get_body_clip_shader()
	if sh != null and target.material is ShaderMaterial and (target.material as ShaderMaterial).shader == sh:
		target.material = null


static func play_ground_rise(host: Node2D, anim: CanvasItem, ground_y: float, duration: float = 0.55) -> void:
	if host == null or not is_instance_valid(host) or anim == null or not is_instance_valid(anim):
		return
	host.set_meta("_ground_rising", true)
	apply_body_clip(anim, ground_y, 3.0, false, 0.0)
	if not host.is_inside_tree():
		return
	var rest_y: float = float(anim.get("position").y)
	anim.set("position", Vector2(float(anim.get("position").x), rest_y + 44.0))
	var tw := host.create_tween()
	tw.tween_property(anim, "position:y", rest_y, maxf(0.10, duration)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(host):
			host.set_meta("_ground_rising", false)
		if is_instance_valid(anim):
			clear_body_clip(anim)
	)


static func sync_water_submerge(host: Node2D, anim: CanvasItem, in_water: bool, water_line_y: float) -> void:
	if host == null or not is_instance_valid(host) or anim == null or not is_instance_valid(anim):
		return
	if bool(host.get_meta("_ground_rising", false)):
		return
	var was_sub := bool(host.get_meta("_water_submerged", false))
	if in_water:
		host.set_meta("_water_submerged", true)
		apply_body_clip(anim, water_line_y, 3.0, false, 7.0)
	elif was_sub:
		host.set_meta("_water_submerged", false)
		clear_body_clip(anim)


static func get_water_sink_y(zombie_id: String) -> float:
	match zombie_id:
		"canal_lifeguard": return 20.0
		"canal_harpooner", "canal_netter": return 18.0
		"canal_diver", "canal_sailor": return 16.0
		"dolphin_rider": return 12.0
		_: return 3.0


static func _get_ripple_frames() -> SpriteFrames:
	if _ripple_frames != null:
		return _ripple_frames
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("ripple")
	sf.set_animation_speed("ripple", 6.5)
	sf.set_animation_loop("ripple", true)
	for i in range(3):
		var path := "%s/frame_%02d.png" % [WATER_RIPPLE_DIR, i]
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				sf.add_frame("ripple", tex)
	if sf.get_frame_count("ripple") > 0:
		_ripple_frames = sf
	return _ripple_frames


static func get_water_profile(zombie_id: String) -> Dictionary:
	match zombie_id:
		"zomboni":
			return {"water_y": 22.0, "sink_y": 8.0, "fade_w": 8.0, "rim_w": 12.0, "rip_x": -18.0, "rip_scale": Vector2(2.05, 1.25), "tilt": -0.055, "bob_amp": 2.0, "bob_spd": 2.6, "wake_x": 38.0}
		"catapult":
			return {"water_y": 20.0, "sink_y": 7.0, "fade_w": 7.0, "rim_w": 11.0, "rip_x": 24.0, "rip_scale": Vector2(1.95, 1.20), "tilt": -0.045, "bob_amp": 1.8, "bob_spd": 2.4, "wake_x": 44.0}
		"frost_ice_roller":
			return {"water_y": 20.0, "sink_y": 7.0, "fade_w": 7.0, "rim_w": 11.0, "rip_x": 8.0, "rip_scale": Vector2(1.95, 1.20), "tilt": -0.045, "bob_amp": 1.8, "bob_spd": 2.4, "wake_x": 40.0}
		"gargantuar", "giga_gargantuar", "red_eye_tyrant":
			return {"water_y": 18.0, "sink_y": 6.0, "fade_w": 6.0, "rim_w": 10.0, "rip_x": -18.0, "rip_scale": Vector2(1.65, 1.15), "tilt": 0.0, "bob_amp": 1.8, "bob_spd": 2.5, "wake_x": 20.0}
		_:
			var rx := -6.0 if zombie_id in ["basic", "cone", "bucket", "flag", "screendoor", "newspaper"] else 0.0
			return {"water_y": WATER_LINE_OFFSET_Y, "sink_y": get_water_sink_y(zombie_id), "fade_w": 3.0, "rim_w": 7.0, "rip_x": rx, "rip_scale": Vector2(1.06, 1.0), "tilt": 0.0, "bob_amp": 1.6, "bob_spd": 3.0, "wake_x": 10.0}


static func _sync_water_ripple(host: Node2D, show: bool, bob_y: float, offset_x: float, water_y: float = WATER_LINE_OFFSET_Y, rip_scale: Vector2 = Vector2(1.06, 1.0)) -> void:
	var rip := host.get_node_or_null("WaterRipple") as AnimatedSprite2D
	if not show:
		if rip != null:
			rip.visible = false
		return
	if rip == null:
		var rf := _get_ripple_frames()
		if rf == null:
			return
		rip = AnimatedSprite2D.new()
		rip.name = "WaterRipple"
		rip.sprite_frames = rf
		rip.z_index = 1
		rip.modulate = Color(1.0, 1.0, 1.0, 0.90)
		host.add_child(rip)
		rip.play("ripple")
	rip.visible = true
	rip.scale = rip_scale
	rip.position = Vector2(offset_x, water_y + bob_y * 0.35)


static func sync_zombie_water(zb: Node2D, in_water: bool, delta: float = 0.0) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	if bool(zb.get_meta("_fl_sinking", false)):
		return
	var anim := zb.get("anim_sprite") as CanvasItem
	var shadow := zb.get("shadow_sprite") as CanvasItem
	if anim == null or not is_instance_valid(anim):
		return
	var was_sub := bool(zb.get_meta("_water_submerged", false))
	if not in_water:
		WaterUnitVisualHelper.sync_zombie_visuals(zb, false, delta)
		if was_sub:
			zb.set_meta("_water_submerged", false)
			zb.set_meta("_water_sink_offset", 0.0)
			if shadow != null and is_instance_valid(shadow):
				shadow.visible = true
			clear_body_clip(anim)
			_sync_water_ripple(zb, false, 0.0, 0.0)
			var base_p: Variant = zb.get("_base_sprite_pos")
			if base_p is Vector2:
				anim.set("position", base_p as Vector2)
			anim.set("rotation", 0.0)
		return
	if bool(zb.get_meta("_ground_rising", false)):
		return
	var zd := zb.get("zombie_data") as ZombieData
	var zid := zd.zombie_id if zd != null else ""
	var st_v: Variant = zb.get("trait_state")
	var st := st_v as Dictionary if st_v is Dictionary else {}
	if bool(st.get("flying", false)):
		if was_sub:
			sync_zombie_water(zb, false, delta)
		return
	var is_vault := bool(st.get("vaulting", false))
	var is_eating := bool(zb.get("is_eating"))
	var has_swim := false
	if anim is AnimatedSprite2D and (anim as AnimatedSprite2D).sprite_frames != null:
		has_swim = (anim as AnimatedSprite2D).sprite_frames.has_animation("swim")
	var riding_dolphin := (zid == "dolphin_rider") and bool(st.get("has_dolphin", false)) and (not is_vault) and (not is_eating) and has_swim
	zb.set_meta("_water_submerged", true)
	WaterUnitVisualHelper.sync_zombie_visuals(zb, true, delta)
	if shadow != null and is_instance_valid(shadow):
		shadow.visible = false
	if riding_dolphin:
		zb.set_meta("_water_sink_offset", 0.0)
		clear_body_clip(anim)
		_sync_water_ripple(zb, false, 0.0, 0.0)
		var base_rp: Variant = zb.get("_base_sprite_pos")
		if base_rp is Vector2:
			anim.set("position", base_rp as Vector2)
		return
	var prof := get_water_profile(zid)
	var water_y: float = float(prof["water_y"])
	var rip_x: float = float(prof["rip_x"])
	var rip_sc: Vector2 = prof["rip_scale"] as Vector2
	var tilt: float = float(prof["tilt"])
	var bob_t := float(zb.get_meta("_water_bob_t", 0.0)) + delta * float(prof["bob_spd"])
	zb.set_meta("_water_bob_t", bob_t)
	var bob_y := sin(bob_t) * float(prof["bob_amp"])
	var sink_y := float(prof["sink_y"]) + bob_y
	zb.set_meta("_water_sink_offset", sink_y)
	zb.set_meta("_water_line_y", water_y)
	zb.set_meta("_water_wake_x", float(prof["wake_x"]))
	if not was_sub and DisplayServer.get_name() != "headless" and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(rip_x, water_y), Color(0.75, 0.94, 1.0, 0.85), 34.0 * rip_sc.x * 0.65, 0.38)
	if not is_vault:
		apply_body_clip(anim, zb.position.y + water_y, float(prof["fade_w"]), false, float(prof["rim_w"]))
		var base_wp: Variant = zb.get("_base_sprite_pos")
		if base_wp is Vector2 and not (zid in ["canal_diver", "canal_harpooner", "canal_lifeguard", "canal_netter", "canal_sailor"]):
			var bp := base_wp as Vector2
			anim.set("position", Vector2(bp.x, bp.y + sink_y))
		elif base_wp is Vector2 and is_eating:
			var bp2 := base_wp as Vector2
			anim.set("position", Vector2(bp2.x, bp2.y + sink_y))
		if tilt != 0.0:
			anim.set("rotation", tilt + sin(bob_t) * 0.025)
	else:
		clear_body_clip(anim)
		anim.set("rotation", 0.0)
	_sync_water_ripple(zb, not is_vault, bob_y, rip_x, water_y, rip_sc)
