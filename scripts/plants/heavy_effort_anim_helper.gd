extends RefCounted
class_name HeavyEffortAnimHelper

## 重装弹道视觉反馈辅助：投手重弹放大（含阴影同步）+ PvZ2 五阶红脸憋气 Shader（仅染头部、鼓腮膨胀、高频颤抖）+ 锁根前甩回弹（零 Autoload 静态引用）

const BASE_SPRITE_POS: Vector2 = Vector2(0.0, 2.0)
const ROOT_Y: float = 28.0
const STRAIN_SHADER_PATH: String = "res://assets/shaders/heavy_strain_flush.gdshader"

const FACE_PRESETS: Dictionary = {
	"peashooter": {"center": Vector2(0.54, 0.41), "radii": Vector2(0.36, 0.22), "pivot_y": 0.63},
	"repeater": {"center": Vector2(0.60, 0.30), "radii": Vector2(0.37, 0.23), "pivot_y": 0.54},
	"snow_pea": {
		"center": Vector2(0.58, 0.29), "radii": Vector2(0.37, 0.23), "pivot_y": 0.53,
		"flush_dark": Color(0.24, 0.56, 0.06),
		"flush_mid": Color(0.56, 0.88, 0.14),
		"flush_hi": Color(0.88, 1.00, 0.54),
	},
	"threepeater": {"center": Vector2(0.52, 0.34), "radii": Vector2(0.48, 0.30), "pivot_y": 0.64},
	"melon_pult": {"center": Vector2(0.68, 0.72), "radii": Vector2(0.24, 0.14), "pivot_y": 0.82},
	"winter_melon": {"center": Vector2(0.68, 0.72), "radii": Vector2(0.24, 0.14), "pivot_y": 0.82},
	"kernel_pult": {"center": Vector2(0.62, 0.65), "radii": Vector2(0.21, 0.20), "pivot_y": 0.82},
}

static var _strain_shader: Shader = null


static func get_strain_shader() -> Shader:
	if _strain_shader == null and ResourceLoader.exists(STRAIN_SHADER_PATH):
		_strain_shader = load(STRAIN_SHADER_PATH) as Shader
	return _strain_shader


static func get_effort_intensity(plant: Node, rd: Node = null) -> float:
	if IZombieMode.is_active() or plant == null:
		return 0.0
	var pd: Resource = plant.get("plant_data") as Resource
	if pd == null:
		return 0.0
	var prof: Dictionary = HeavyOrdnanceService.get_profile_for_data(pd, rd)
	var w: float = float(prof.get("weight_pct", 0.0))
	if w < 0.30:
		return 0.0
	return clampf((w - 0.15) / 1.45, 0.25, 1.0)


static func scale_heavy_projectile(proj: Node, weight_pct: float) -> void:
	if not (proj is Node2D) or weight_pct <= 0.0:
		return
	var p2d: Node2D = proj as Node2D
	if bool(proj.get("is_lobbed")):
		var s: float = 1.0 + clampf(0.32 + weight_pct * 0.24, 0.32, 0.72)
		p2d.scale *= s
		var lob_v: Variant = proj.get("_lob")
		if lob_v != null and lob_v is Object and "shadow_scale" in lob_v:
			(lob_v as Object).set("shadow_scale", 1.0 + clampf(0.25 + weight_pct * 0.22, 0.25, 0.65))
	else:
		p2d.scale *= (1.0 + minf(0.32, weight_pct * 0.18))


static func _base_scale(plant: Node) -> float:
	var st: Variant = plant.get("star_level")
	var sl: int = int(st) if st != null else 1
	return 1.06 + float(sl - 1) * 0.04


static func _kill_prev_tween(plant: Node) -> void:
	if plant == null:
		return
	var prev: Variant = plant.get("_shoot_tween")
	if prev is Tween and (prev as Tween).is_valid():
		(prev as Tween).kill()


static func _ensure_strain_material(plant: Node, sp: AnimatedSprite2D) -> ShaderMaterial:
	if plant == null or sp == null or bool(plant.get("is_imitater_copy")):
		return null
	var sh: Shader = get_strain_shader()
	if sh == null:
		return null
	if sp.material is ShaderMaterial and (sp.material as ShaderMaterial).shader == sh:
		return sp.material as ShaderMaterial
	if sp.material != null:
		return null
	var pd: Resource = plant.get("plant_data") as Resource
	var pid: String = str(pd.get("plant_id")) if pd != null else ""
	var preset: Dictionary = FACE_PRESETS.get(pid, {"center": Vector2(0.54, 0.40), "radii": Vector2(0.36, 0.24), "pivot_y": 0.64}) as Dictionary
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("face_center", preset["center"] as Vector2)
	mat.set_shader_parameter("face_radii", preset["radii"] as Vector2)
	mat.set_shader_parameter("pivot_y", float(preset["pivot_y"]))
	for key: String in ["flush_dark", "flush_mid", "flush_hi"]:
		if preset.has(key):
			mat.set_shader_parameter(key, preset[key])
	mat.set_shader_parameter("flush_amount", 0.0)
	mat.set_shader_parameter("puff_amount", 0.0)
	mat.set_shader_parameter("shake_amp", 0.0)
	sp.material = mat
	return mat


static func _apply_root_pinned_pose(sp: AnimatedSprite2D, bs: float, rot: float, sx: float, sy: float, extra_offset: Vector2 = Vector2.ZERO) -> void:
	if sp == null or not is_instance_valid(sp):
		return
	sp.rotation = rot
	sp.scale = Vector2(bs * sx, bs * sy)
	sp.position = BASE_SPRITE_POS + Vector2(sin(rot) * ROOT_Y * sy, ROOT_Y * (1.0 - cos(rot) * sy)) + extra_offset


static func _set_shader_params(mat: ShaderMaterial, flush: float, puff: float, shake: float) -> void:
	if mat != null and is_instance_valid(mat):
		mat.set_shader_parameter("flush_amount", flush)
		mat.set_shader_parameter("puff_amount", puff)
		mat.set_shader_parameter("shake_amp", shake)


static func reset_strain_visual(plant: Node) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var sp: AnimatedSprite2D = plant.get("anim_sprite") as AnimatedSprite2D
	if sp == null:
		return
	var bs: float = _base_scale(plant)
	_apply_root_pinned_pose(sp, bs, 0.0, 1.0, 1.0)
	var sh: Shader = get_strain_shader()
	if sh != null and sp.material is ShaderMaterial and (sp.material as ShaderMaterial).shader == sh:
		_set_shader_params(sp.material as ShaderMaterial, 0.0, 0.0, 0.0)


static func play_shooter_strain_and_shoot(plant: Node2D, fire_cb: Callable) -> bool:
	var intensity: float = get_effort_intensity(plant)
	if intensity <= 0.0 or not plant.is_inside_tree():
		return false
	var sp: AnimatedSprite2D = plant.get("anim_sprite") as AnimatedSprite2D
	if sp == null:
		return false
	var bs: float = _base_scale(plant)
	var mat: ShaderMaterial = _ensure_strain_material(plant, sp)
	_kill_prev_tween(plant)
	var charge_t: float = lerpf(0.22, 0.28, intensity)
	var flush_peak: float = lerpf(0.75, 0.96, intensity)
	var puff_peak: float = lerpf(0.55, 0.95, intensity)
	var shake_peak: float = lerpf(0.008, 0.015, intensity)
	var tw: Tween = plant.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(sp):
			return
		var e: float = t * t * (3.0 - 2.0 * t)
		_set_shader_params(mat, e * flush_peak, e * puff_peak, e * shake_peak)
		_apply_root_pinned_pose(sp, bs, lerpf(0.0, -0.10 * intensity, e), lerpf(1.0, 0.94, e), lerpf(1.0, 1.06, e))
	, 0.0, 1.0, charge_t)
	tw.chain().tween_interval(0.05)
	tw.chain().tween_callback(func() -> void:
		if not is_instance_valid(plant) or not bool(plant.get("is_active")) or not plant.is_inside_tree():
			return
		if fire_cb.is_valid():
			fire_cb.call()
	)
	plant.set("_shoot_tween", tw)
	return true


static func play_shooter_heavy_recoil(plant: Node2D, focused: bool = false) -> bool:
	var intensity: float = get_effort_intensity(plant)
	if intensity <= 0.0 or not plant.is_inside_tree():
		return false
	var sp: AnimatedSprite2D = plant.get("anim_sprite") as AnimatedSprite2D
	if sp == null:
		return false
	var bs: float = _base_scale(plant)
	var mat: ShaderMaterial = _ensure_strain_material(plant, sp)
	_kill_prev_tween(plant)
	if plant.get_parent() != null:
		FeedbackFX.spawn_hit_spark(plant.get_parent(), plant.position + Vector2(-4.0, 26.0), Color(0.80, 0.72, 0.56))
	var f_start: float = float(mat.get_shader_parameter("flush_amount")) if mat != null else 0.0
	var whip_rot: float = 0.15 * intensity * (1.1 if focused else 1.0)
	_set_shader_params(mat, f_start, 0.0, 0.0)
	_apply_root_pinned_pose(sp, bs, whip_rot, 1.18, 0.91)
	var tw: Tween = plant.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(sp):
			return
		var e: float = 1.0 - pow(1.0 - t, 2.0)
		_set_shader_params(mat, lerpf(f_start, 0.0, clampf(t * 1.1, 0.0, 1.0)), 0.0, 0.0)
		_apply_root_pinned_pose(sp, bs, lerpf(whip_rot, 0.0, e), lerpf(1.18, 1.0, e), lerpf(0.91, 1.0, e))
	, 0.0, 1.0, 0.16)
	plant.set("_shoot_tween", tw)
	return true


static func play_lob_windup_strain(plant: Node2D) -> float:
	var intensity: float = get_effort_intensity(plant)
	if intensity <= 0.0 or not plant.is_inside_tree():
		return 0.0
	var sp: AnimatedSprite2D = plant.get("anim_sprite") as AnimatedSprite2D
	if sp == null:
		return 0.0
	var bs: float = _base_scale(plant)
	sp.speed_scale *= lerpf(0.84, 0.64, intensity)
	var mat: ShaderMaterial = _ensure_strain_material(plant, sp)
	_kill_prev_tween(plant)
	var tw: Tween = plant.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(sp):
			return
		var e: float = t * t * (3.0 - 2.0 * t)
		_set_shader_params(mat, e * 0.94, e * 0.78, e * 0.012)
		_apply_root_pinned_pose(sp, bs, lerpf(0.0, -0.10 * intensity, e), lerpf(1.0, 1.12, e), lerpf(1.0, 0.86, e))
	, 0.0, 1.0, 0.22)
	plant.set("_shoot_tween", tw)
	return intensity


static func play_lob_release_heave(plant: Node2D) -> void:
	var intensity: float = get_effort_intensity(plant)
	if intensity <= 0.0 or not plant.is_inside_tree():
		return
	var sp: AnimatedSprite2D = plant.get("anim_sprite") as AnimatedSprite2D
	if sp == null:
		return
	var bs: float = _base_scale(plant)
	var mat: ShaderMaterial = _ensure_strain_material(plant, sp)
	_kill_prev_tween(plant)
	if plant.get_parent() != null:
		FeedbackFX.spawn_hit_spark(plant.get_parent(), plant.position + Vector2(-4.0, 26.0), Color(0.80, 0.72, 0.56))
	var f_start: float = float(mat.get_shader_parameter("flush_amount")) if mat != null else 0.0
	_set_shader_params(mat, f_start, 0.0, 0.0)
	var tw: Tween = plant.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(sp):
			return
		_apply_root_pinned_pose(sp, bs, lerpf(-0.08 * intensity, 0.16 * intensity, t), lerpf(1.08, 0.88, t), lerpf(0.88, 1.16, t))
		_set_shader_params(mat, lerpf(f_start, 0.0, t * 0.5), 0.0, 0.0)
	, 0.0, 1.0, 0.08)
	tw.chain().tween_method(func(t: float) -> void:
		if not is_instance_valid(sp):
			return
		var e: float = t * t * (3.0 - 2.0 * t)
		_apply_root_pinned_pose(sp, bs, lerpf(0.16 * intensity, -0.04 * intensity, e), lerpf(0.88, 1.08, e), lerpf(1.16, 0.92, e))
		_set_shader_params(mat, lerpf(f_start * 0.5, 0.0, e), 0.0, 0.0)
	, 0.0, 1.0, 0.10)
	tw.chain().tween_method(func(t: float) -> void:
		if not is_instance_valid(sp):
			return
		_apply_root_pinned_pose(sp, bs, lerpf(-0.04 * intensity, 0.0, t), lerpf(1.08, 1.0, t), lerpf(0.92, 1.0, t))
	, 0.0, 1.0, 0.14)
	plant.set("_shoot_tween", tw)
