extends RefCounted
class_name ZombieDeathFX

## 原版 PVZ 风格僵尸受损与死亡视觉特效工厂
## 包含：半血掉臂、护甲击碎飞落、普通/寒霜死亡掉头倒地、爆破烈焰焦黑化灰


class _PhysicsDebris extends Node2D:
	var vel: Vector2 = Vector2.ZERO
	var rot_spd: float = 0.0
	var ground_y: float = 0.0
	var bounces_left: int = 1
	var age: float = 0.0
	var max_age: float = 0.95
	var tex: Texture2D = null
	var tint: Color = Color.WHITE
	var sprite_scale: Vector2 = Vector2.ONE
	var kind: String = "arm"
	var armor_id: String = "cone"

	func _ready() -> void:
		z_index = 6

	func _process(delta: float) -> void:
		age += delta
		vel.y += 560.0 * delta
		position += vel * delta
		rotation += rot_spd * delta
		if position.y >= ground_y:
			position.y = ground_y
			if bounces_left > 0:
				bounces_left -= 1
				vel.y = -absf(vel.y) * 0.36
				vel.x *= 0.60
				rot_spd *= 0.45
			else:
				vel = Vector2.ZERO
				rot_spd = 0.0
		if age >= max_age * 0.62:
			modulate.a = clampf(1.0 - (age - max_age * 0.62) / (max_age * 0.38), 0.0, 1.0)
		if age >= max_age:
			queue_free()
		elif tex == null:
			queue_redraw()

	func _draw() -> void:
		if tex != null:
			var sz := tex.get_size() * sprite_scale
			draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, tint)
			return
		match kind:
			"arm":
				draw_rect(Rect2(-12, -4, 14, 8), Color(0.36, 0.24, 0.16))
				draw_rect(Rect2(2, -3, 12, 7), Color(0.55, 0.68, 0.45) * tint)
				draw_circle(Vector2(14, 0), 4.2, Color(0.50, 0.64, 0.42) * tint)
			"head":
				draw_circle(Vector2.ZERO, 13.0, Color(0.54, 0.68, 0.44) * tint)
				draw_circle(Vector2(-4, -3), 3.2, Color(0.95, 0.96, 0.85))
				draw_circle(Vector2(-5, -3), 1.4, Color(0.12, 0.12, 0.12))
			"armor":
				if "bucket" in armor_id:
					var c := Color(0.55, 0.82, 0.96) if "frost" in armor_id else Color(0.68, 0.72, 0.76)
					draw_rect(Rect2(-11, -11, 22, 20), c)
					draw_rect(Rect2(-13, -12, 26, 4), c.lightened(0.2))
				elif armor_id == "newspaper":
					draw_rect(Rect2(-13, -9, 26, 18), Color(0.92, 0.90, 0.82))
					draw_line(Vector2(-9, -4), Vector2(9, -4), Color(0.3, 0.3, 0.3), 2.0)
					draw_line(Vector2(-9, 2), Vector2(7, 2), Color(0.3, 0.3, 0.3), 2.0)
				else:
					var cc := Color(0.45, 0.82, 1.0) if "frost" in armor_id else Color(0.95, 0.52, 0.15)
					draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(-12, 10), Vector2(12, 10)]), cc)


class _ToppleBody extends Node2D:
	var tex: Texture2D = null
	var tint: Color = Color.WHITE
	var sprite_scale: Vector2 = Vector2.ONE
	var age: float = 0.0
	var stagger_dur: float = 0.15
	var fall_dur: float = 0.36
	var hold_dur: float = 0.55

	func _ready() -> void:
		z_index = 4

	func _process(delta: float) -> void:
		age += delta
		if age < stagger_dur:
			position.x += 18.0 * delta
		elif age < stagger_dur + fall_dur:
			var t := (age - stagger_dur) / fall_dur
			rotation = lerpf(0.0, 1.52, t * t)
		elif age > stagger_dur + fall_dur + hold_dur:
			queue_free()
			return
		else:
			rotation = 1.52
			var fade_t := (age - stagger_dur - fall_dur) / hold_dur
			modulate.a = clampf(1.0 - fade_t, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		if tex != null:
			var sz := tex.get_size() * sprite_scale
			draw_texture_rect(tex, Rect2(-sz.x * 0.5, -sz.y, sz.x, sz.y), false, tint)
		else:
			draw_rect(Rect2(-14, -46, 28, 46), Color(0.38, 0.26, 0.18) * tint)


class _AshDeathNode extends Node2D:
	var tex: Texture2D = null
	var sprite_scale: Vector2 = Vector2.ONE
	var age: float = 0.0
	var embers: Array[Dictionary] = []

	func _ready() -> void:
		z_index = 6
		for _i in range(20):
			embers.append({
				"p": Vector2(randf_range(-16, 16), randf_range(-62, -6)),
				"v": Vector2(randf_range(-42, 42), randf_range(-78, -28)),
				"r": randf_range(2.2, 5.0),
				"hot": randf() < 0.35,
			})

	func _process(delta: float) -> void:
		age += delta
		for e in embers:
			e["p"] = (e["p"] as Vector2) + (e["v"] as Vector2) * delta
			e["v"] = Vector2(float((e["v"] as Vector2).x) * 0.96, float((e["v"] as Vector2).y) + 32.0 * delta)
		if age >= 1.15:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if age < 0.78:
			var collapse := 1.0 if age < 0.28 else clampf(1.0 - (age - 0.28) / 0.34, 0.10, 1.0)
			var alpha := 1.0 if age < 0.58 else clampf(1.0 - (age - 0.58) / 0.20, 0.0, 1.0)
			if tex != null:
				var sz := tex.get_size() * sprite_scale
				var h := sz.y * collapse
				draw_texture_rect(tex, Rect2(-sz.x * 0.5, -h, sz.x, h), false, Color(0.05, 0.05, 0.06, alpha))
			else:
				draw_rect(Rect2(-16, -64.0 * collapse, 32, 64.0 * collapse), Color(0.06, 0.06, 0.07, alpha))
			if age < 0.30:
				draw_circle(Vector2(-7, -56), 4.2, Color(1.0, 1.0, 0.95, alpha))
				draw_circle(Vector2(2, -56), 4.2, Color(1.0, 1.0, 0.95, alpha))
				draw_circle(Vector2(-8, -56), 1.6, Color(0.05, 0.05, 0.05, alpha))
				draw_circle(Vector2(1, -56), 1.6, Color(0.05, 0.05, 0.05, alpha))
		if age >= 0.22:
			var ash_a := clampf(1.0 - (age - 0.22) / 0.93, 0.0, 1.0)
			draw_circle(Vector2(0, -2), 18.0 * clampf((age - 0.22) * 3.0, 0.2, 1.0), Color(0.12, 0.11, 0.12, ash_a * 0.78))
			for e in embers:
				var c := Color(1.0, 0.48, 0.12, ash_a) if bool(e["hot"]) else Color(0.18, 0.18, 0.20, ash_a)
				draw_circle(e["p"] as Vector2, float(e["r"]), c)


static func spawn_arm_drop(parent: Node, world_pos: Vector2, tint: Color = Color.WHITE) -> void:
	if parent == null: return
	var d := _PhysicsDebris.new()
	d.kind = "arm"; d.tex = ZombieDamageVisuals.get_part_texture("arm_debris"); d.sprite_scale = Vector2(0.85, 0.85)
	d.tint = tint; d.position = world_pos + Vector2(-6, -18)
	d.ground_y = world_pos.y + 36.0; d.vel = Vector2(randf_range(44.0, 82.0), randf_range(-170.0, -135.0))
	d.rot_spd = randf_range(6.0, 10.0); d.max_age = 0.92
	parent.add_child(d)


static func spawn_armor_pop(parent: Node, world_pos: Vector2, armor_id: String) -> void:
	if parent == null: return
	var d := _PhysicsDebris.new()
	d.kind = "armor"; d.armor_id = armor_id; d.tex = ZombieDamageVisuals.get_broken_armor_texture(armor_id); d.sprite_scale = Vector2(0.95, 0.95)
	d.position = world_pos + Vector2(0, -48)
	d.ground_y = world_pos.y + 36.0; d.vel = Vector2(randf_range(35.0, 95.0), randf_range(-210.0, -165.0))
	d.rot_spd = randf_range(-11.0, 11.0); d.max_age = 0.88
	parent.add_child(d)


static func spawn_normal_death(parent: Node, world_pos: Vector2, frame_tex: Texture2D, tint: Color, z_scale: Vector2, is_ice: bool = false, zombie_frames: SpriteFrames = null) -> void:
	if parent == null: return
	if zombie_frames != null and zombie_frames.has_animation("die"):
		var sp := AnimatedSprite2D.new()
		sp.sprite_frames = zombie_frames; sp.position = world_pos + Vector2(-12, -16); sp.scale = z_scale * 0.78; sp.modulate = tint; sp.z_index = 4
		parent.add_child(sp); sp.play("die")
		sp.animation_finished.connect(func() -> void:
			if is_instance_valid(sp):
				var tw := sp.create_tween(); tw.tween_property(sp, "modulate:a", 0.0, 0.35); tw.tween_callback(sp.queue_free)
		)
		if is_ice:
			FeedbackFX.spawn_ring_burst(parent, world_pos + Vector2(0, -14), Color(0.50, 0.92, 1.0, 0.92), 54.0, 0.32)
		return
	var eff_scale := z_scale * 0.76
	var head_tex: Texture2D = null
	var body_tex: Texture2D = null
	if frame_tex != null:
		var fw := frame_tex.get_width(); var fh := frame_tex.get_height()
		var split_y := int(round(float(fh) * 0.42))
		var h_atl := AtlasTexture.new(); h_atl.atlas = frame_tex; h_atl.region = Rect2(0, 0, fw, split_y)
		var b_atl := AtlasTexture.new(); b_atl.atlas = frame_tex; b_atl.region = Rect2(0, split_y, fw, fh - split_y)
		head_tex = h_atl; body_tex = b_atl
	else:
		head_tex = ZombieDamageVisuals.get_part_texture("head_debris")

	var head := _PhysicsDebris.new()
	head.kind = "head"; head.tex = head_tex; head.tint = tint; head.sprite_scale = eff_scale if frame_tex != null else Vector2(0.85, 0.85)
	head.position = world_pos + Vector2(-8, -46); head.ground_y = world_pos.y + 34.0
	head.vel = Vector2(randf_range(42.0, 88.0), randf_range(-195.0, -155.0))
	head.rot_spd = randf_range(7.0, 11.5); head.bounces_left = 2; head.max_age = 1.15
	parent.add_child(head)

	var body := _ToppleBody.new()
	body.tex = body_tex; body.tint = tint; body.sprite_scale = eff_scale
	body.position = world_pos + Vector2(-8, 34)
	parent.add_child(body)

	if is_ice:
		FeedbackFX.spawn_ring_burst(parent, world_pos + Vector2(0, -14), Color(0.50, 0.92, 1.0, 0.92), 54.0, 0.32)


static func spawn_ash_death(parent: Node, world_pos: Vector2, frame_tex: Texture2D, z_scale: Vector2, zombie_frames: SpriteFrames = null) -> void:
	if parent == null: return
	Sfx.play("zombie_ash", 0.08, -3.0)
	if zombie_frames != null and zombie_frames.has_animation("boom_die"):
		var sp := AnimatedSprite2D.new()
		sp.sprite_frames = zombie_frames; sp.position = world_pos + Vector2(-12, -16); sp.scale = z_scale * 0.78; sp.z_index = 6
		parent.add_child(sp); sp.play("boom_die")
		sp.animation_finished.connect(func() -> void:
			if is_instance_valid(sp):
				var tw := sp.create_tween(); tw.tween_property(sp, "modulate:a", 0.0, 0.35); tw.tween_callback(sp.queue_free)
		)
		return
	var ash := _AshDeathNode.new()
	ash.tex = frame_tex; ash.sprite_scale = z_scale * 0.78
	ash.position = world_pos + Vector2(-10, 36)
	parent.add_child(ash)
