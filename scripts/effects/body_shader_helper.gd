extends RefCounted
class_name BodyShaderHelper

## 角色体表着色器助手：管理模仿者灰白滤镜、水平世界坐标软裁切（出土/入水/垂吊）及动画联动

const IMITATER_SHADER_PATH := "res://assets/shaders/imitater_grayscale.gdshader"
const BODY_CLIP_SHADER_PATH := "res://assets/shaders/body_clip.gdshader"

static var _imitater_shader: Shader = null
static var _clip_shader: Shader = null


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
