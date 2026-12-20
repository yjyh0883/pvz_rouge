extends RefCounted
class_name PlantDamageVisuals

## 全植物受损状态视觉辅助器（兼容 WallNut/外部专属受损序列帧 + 通用咬痕/蔫萎叠加层与飞散叶片粒子）

static var _tex_cache: Dictionary = {}


class _DebrisParticle extends Node2D:
	var vel: Vector2 = Vector2.ZERO
	var rot_spd: float = 0.0
	var tex: Texture2D = null
	var tint: Color = Color.WHITE
	var age: float = 0.0
	var max_age: float = 0.42

	func _ready() -> void:
		z_index = 5

	func _process(delta: float) -> void:
		age += delta
		vel.y += 420.0 * delta
		position += vel * delta
		rotation += rot_spd * delta
		modulate.a = clampf(1.0 - age / max_age, 0.0, 1.0)
		if age >= max_age:
			queue_free()

	func _draw() -> void:
		if tex != null:
			draw_texture_rect(tex, Rect2(-7, -7, 14, 14), false, tint)


static func get_overlay_texture(kind: String) -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind] as Texture2D
	var ext_path := "res://assets/plants/_damage/%s.png" % kind
	if ResourceLoader.exists(ext_path):
		var ext_tex := load(ext_path) as Texture2D
		if ext_tex != null:
			_tex_cache[kind] = ext_tex
			return ext_tex
	var tex := _build_overlay_texture(kind)
	_tex_cache[kind] = tex
	return tex


const MARKER_PLANT_IDS := ["wallnut", "tall_nut", "pumpkin", "garlic", "spikeweed"]


static func _uses_dedicated_damage_anims(plant: Node) -> bool:
	var anim := plant.get("anim_sprite") as AnimatedSprite2D
	return anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation("cracked1")


static func _plant_id(plant: Node) -> String:
	if plant == null:
		return ""
	var pd: Resource = plant.get("plant_data") as Resource
	return str(pd.get("plant_id")) if pd != null else ""


## 仅坚果/南瓜壳/大蒜/地刺使用血条与咬痕裂纹等受伤标记；其余植物改用表情反馈
static func uses_marker_damage_visuals(plant: Node) -> bool:
	if plant == null:
		return false
	if _uses_dedicated_damage_anims(plant):
		return true
	return _plant_id(plant) in MARKER_PLANT_IDS


static func get_rest_tint(plant: Node) -> Color:
	if plant == null:
		return Color.WHITE
	var base_col := Color(0.84, 0.86, 0.95, 1.0) if bool(plant.get("is_imitater_copy")) else Color.WHITE
	if uses_marker_damage_visuals(plant):
		var stage := int(plant.get("damage_stage"))
		if stage == 1:
			return base_col * Color(0.95, 0.92, 0.86, 1.0)
		if stage >= 2:
			return base_col * Color(0.86, 0.78, 0.70, 1.0)
	return base_col


static func _sync_expression_overlay(plant: Node, _stage: int, _trigger_pop: bool = false) -> void:
	# 融合版风格：非防护植物受伤不再挂头顶碎心/创可贴图标，仅靠本体蔫萎倾斜、变暗与掉叶反馈
	var ex := plant.get_node_or_null("ExpressionOverlay") as Sprite2D
	if ex != null:
		ex.visible = false


static func sync_damage_state(plant: Node, trigger_pop: bool = false) -> int:
	if plant == null:
		return 0
	var max_hp := float(plant.get("max_effective_health"))
	var cur_hp := float(plant.get("current_health"))
	if max_hp <= 0.0:
		return 0
	var prev_stage := int(plant.get("damage_stage"))
	var ratio := clampf(cur_hp / max_hp, 0.0, 1.0)
	var stage := 0 if ratio >= 0.66 else (1 if ratio >= 0.33 else 2)
	plant.set("damage_stage", stage)

	var anim := plant.get("anim_sprite") as AnimatedSprite2D
	var ov := plant.get_node_or_null("DamageOverlay") as Sprite2D
	if _uses_dedicated_damage_anims(plant):
		var target := "idle" if stage == 0 else ("cracked1" if stage == 1 else "cracked2")
		if anim.sprite_frames.has_animation(target) and anim.animation != target:
			anim.play(target)
		if ov:
			ov.visible = false
		_sync_expression_overlay(plant, 0)
		return stage

	var pid := _plant_id(plant)
	var tc := plant.get("tint_comp") as TintCompositor
	if not uses_marker_damage_visuals(plant):
		if ov:
			ov.visible = false
		PlantDamageFx.sync_body_wilt(plant, anim, prev_stage, stage, tc, get_rest_tint(plant))
		_sync_expression_overlay(plant, stage, trigger_pop or (stage > prev_stage))
		return stage
	_sync_expression_overlay(plant, 0)
	if stage == 0:
		if ov:
			ov.visible = false
		if anim:
			anim.rotation = 0.0
			if tc != null: tc.clear_factor("damage", anim)
			else: anim.modulate = get_rest_tint(plant)
		return 0

	if ov == null:
		ov = Sprite2D.new()
		ov.name = "DamageOverlay"
		ov.z_index = 0
		plant.add_child(ov)
	var ov_kind := "spike_worn" if pid == "spikeweed" else ("bite_light" if stage == 1 else "bite_heavy")
	ov.texture = get_overlay_texture(ov_kind)
	ov.position = Vector2(0, 16) if pid == "spikeweed" else Vector2(2, -4)
	ov.visible = true
	if anim:
		anim.rotation = -0.04 if stage == 1 else -0.085
		if tc != null: tc.set_factor("damage", Color(0.95, 0.92, 0.86, 1.0) if stage == 1 else Color(0.86, 0.78, 0.70, 1.0), anim)
		else: anim.modulate = get_rest_tint(plant)
	return stage


static func spawn_bite_debris(plant: Node) -> void:
	if plant == null or plant.get_parent() == null:
		return
	var pd: Resource = plant.get("plant_data") as Resource
	var pid := str(pd.get("plant_id")) if pd != null else ""
	var kind := "nut_debris" if pid in ["wallnut", "tall_nut"] else "leaf_debris"
	var tint := Color(0.84, 0.66, 0.38) if pid in ["wallnut", "tall_nut"] else (Color(0.68, 0.85, 0.96) if pid == "snow_pea" else (Color(1.0, 0.86, 0.32) if pid == "sunflower" else Color(0.45, 0.88, 0.36)))
	var tex := get_overlay_texture(kind)
	var pnode := plant.get_parent()
	for i: int in range(3):
		var d := _DebrisParticle.new()
		d.tex = tex; d.tint = tint
		d.position = plant.position + Vector2(randf_range(-10.0, 10.0), randf_range(-18.0, 4.0))
		d.vel = Vector2(randf_range(-70.0, 70.0), randf_range(-145.0, -75.0))
		d.rot_spd = randf_range(-9.0, 9.0)
		pnode.add_child(d)


static func _build_overlay_texture(kind: String) -> ImageTexture:
	var sz := 14 if ("debris" in kind) else 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if kind == "leaf_debris" or kind == "nut_debris":
		var col := Color(0.76, 0.56, 0.30) if kind == "nut_debris" else Color(0.92, 0.98, 0.88)
		for y: int in range(3, 11):
			for x: int in range(3, 11):
				if absf(float(x - 7)) + absf(float(y - 7)) <= 4.5:
					img.set_pixel(x, y, col)
		return ImageTexture.create_from_image(img)

	var heavy := kind == "bite_heavy"
	if kind == "spike_worn":
		_draw_notch(img, 18, 44, 6, Color(0.28, 0.16, 0.10, 0.72))
		_draw_notch(img, 42, 42, 7, Color(0.28, 0.16, 0.10, 0.72))
		return ImageTexture.create_from_image(img)

	_draw_notch(img, 42, 24, 9 if heavy else 6, Color(0.22, 0.14, 0.08, 0.76))
	_draw_crack_line(img, 24, 18, 38, 34, Color(0.28, 0.22, 0.10, 0.75))
	if heavy:
		_draw_notch(img, 20, 38, 8, Color(0.22, 0.14, 0.08, 0.78))
		_draw_crack_line(img, 44, 24, 26, 46, Color(0.32, 0.20, 0.08, 0.82))
		_draw_crack_line(img, 16, 22, 28, 30, Color(0.35, 0.25, 0.08, 0.75))
	return ImageTexture.create_from_image(img)


static func _draw_notch(img: Image, cx: int, cy: int, rad: int, col: Color) -> void:
	for y: int in range(maxi(0, cy - rad), mini(img.get_height(), cy + rad)):
		for x: int in range(maxi(0, cx - rad), mini(img.get_width(), cx + rad)):
			var d := Vector2(float(x - cx), float(y - cy)).length()
			if d <= float(rad):
				img.set_pixel(x, y, col if d > float(rad) * 0.6 else Color(0.45, 0.38, 0.16, 0.42))


static func _draw_crack_line(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	for i: int in range(28):
		var t := float(i) / 27.0
		var px := clampi(int(round(lerpf(float(x0), float(x1), t))), 0, img.get_width() - 1)
		var py := clampi(int(round(lerpf(float(y0), float(y1), t) + sin(t * 9.0) * 1.5)), 0, img.get_height() - 1)
		img.set_pixel(px, py, col)
		if px + 1 < img.get_width():
			img.set_pixel(px + 1, py, col)
