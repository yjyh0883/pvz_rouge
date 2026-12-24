extends RefCounted
class_name ZombieCustomDeathFX

## 自定义/DLC/新机制僵尸自身贴图死亡、焦灰塌缩、护甲碎片与布屑受击特效（零 Autoload 静态引用）


class _SelfCollapseCorpse extends Sprite2D:
	var dir_x: float = -1.0
	var age: float = 0.0
	var stagger_dur: float = 0.13
	var fall_dur: float = 0.34
	var bounce_dur: float = 0.08
	var hold_dur: float = 0.30
	var fade_dur: float = 0.34
	var base_pos: Vector2 = Vector2.ZERO
	var base_scale: Vector2 = Vector2.ONE
	var foot_h: float = 48.0
	var fall_angle: float = 1.48
	var dust_spawned: bool = false

	func _process(delta: float) -> void:
		age += delta
		var t_fall_end := stagger_dur + fall_dur
		var t_bounce_end := t_fall_end + bounce_dur
		var t_hold_end := t_bounce_end + hold_dur
		if age <= stagger_dur:
			var t := clampf(age / maxf(0.01, stagger_dur), 0.0, 1.0)
			var rot := -dir_x * 0.16 * t
			_apply_foot_pivot(rot, Vector2(-dir_x * 6.0 * t, 0.0), 1.0, 1.0)
		elif age <= t_fall_end:
			var t := clampf((age - stagger_dur) / maxf(0.01, fall_dur), 0.0, 1.0)
			var ease_in := t * t
			var rot := lerpf(-dir_x * 0.16, -dir_x * fall_angle, ease_in)
			_apply_foot_pivot(rot, Vector2(-dir_x * (6.0 + 10.0 * ease_in), 10.0 * ease_in), 1.0, 1.0)
		elif age <= t_bounce_end:
			if not dust_spawned:
				dust_spawned = true
				if get_parent() != null and DisplayServer.get_name() != "headless":
					FeedbackFX.spawn_ring_burst(get_parent(), position + Vector2(-dir_x * 10.0, 8.0), Color(0.76, 0.72, 0.62, 0.52), 34.0, 0.24)
			var bt := clampf((age - t_fall_end) / maxf(0.01, bounce_dur), 0.0, 1.0)
			var sy_m := lerpf(0.92, 1.0, bt)
			var sx_m := lerpf(1.06, 1.0, bt)
			_apply_foot_pivot(-dir_x * fall_angle, Vector2(-dir_x * 16.0, 10.0), sx_m, sy_m)
		elif age >= t_hold_end:
			var ft := (age - t_hold_end) / maxf(0.05, fade_dur)
			modulate.a = clampf(1.0 - ft, 0.0, 1.0)
			if ft >= 1.0:
				queue_free()

	func _apply_foot_pivot(rot: float, extra_off: Vector2, sx_m: float, sy_m: float) -> void:
		var sx := base_scale.x * sx_m
		var sy := base_scale.y * sy_m
		var rest_foot := Vector2(0.0, foot_h)
		var now_foot := Vector2(-sin(rot) * foot_h * sy_m, cos(rot) * foot_h * sy_m)
		rotation = rot
		scale = Vector2(sx, sy)
		position = base_pos + (rest_foot - now_foot) + extra_off


class _AshCrumbleCorpse extends Sprite2D:
	var age: float = 0.0
	var tremble_dur: float = 0.16
	var crumble_dur: float = 0.34
	var hold_dur: float = 0.24
	var fade_dur: float = 0.32
	var base_pos: Vector2 = Vector2.ZERO
	var base_scale: Vector2 = Vector2.ONE
	var foot_h: float = 48.0

	func _process(delta: float) -> void:
		age += delta
		var t_crumble_end := tremble_dur + crumble_dur
		var t_hold_end := t_crumble_end + hold_dur
		if age <= tremble_dur:
			if age < 0.05:
				modulate = Color(1.9, 1.25, 0.55, 1.0)
			else:
				modulate = Color(0.11, 0.10, 0.12, 0.98)
			position = base_pos + Vector2(sin(age * 70.0) * 2.4, 0.0)
		elif age <= t_crumble_end:
			modulate = Color(0.11, 0.10, 0.12, 0.98)
			var t := clampf((age - tremble_dur) / maxf(0.01, crumble_dur), 0.0, 1.0)
			var sy_m := lerpf(1.0, 0.16, t * t)
			var sx_m := lerpf(1.0, 1.18, t)
			scale = Vector2(base_scale.x * sx_m, base_scale.y * sy_m)
			position = base_pos + Vector2(0.0, (1.0 - sy_m) * foot_h)
		elif age >= t_hold_end:
			var ft := (age - t_hold_end) / maxf(0.05, fade_dur)
			modulate.a = clampf(1.0 - ft, 0.0, 1.0)
			if ft >= 1.0:
				queue_free()


class _ShardDebris extends Node2D:
	var vel: Vector2 = Vector2.ZERO
	var rot_spd: float = 0.0
	var ground_y: float = 0.0
	var bounces_left: int = 1
	var age: float = 0.0
	var max_age: float = 0.65
	var col: Color = Color.WHITE
	var poly: PackedVector2Array = PackedVector2Array()

	func _ready() -> void:
		z_index = 7

	func _process(delta: float) -> void:
		age += delta
		vel.y += 540.0 * delta
		position += vel * delta
		rotation += rot_spd * delta
		if position.y >= ground_y:
			position.y = ground_y
			if bounces_left > 0:
				bounces_left -= 1
				vel.y = -absf(vel.y) * 0.36
				vel.x *= 0.58
				rot_spd *= 0.5
			else:
				vel = Vector2.ZERO
				rot_spd = 0.0
		if age >= max_age * 0.55:
			modulate.a = clampf(1.0 - (age - max_age * 0.55) / (max_age * 0.45), 0.0, 1.0)
		if age >= max_age:
			queue_free()

	func _draw() -> void:
		if poly.size() >= 3:
			draw_colored_polygon(poly, col)


static func spawn_self_collapse_death(parent: Node, world_pos: Vector2, frame_tex: Texture2D, tint: Color, z_scale: Vector2, sprite_pos: Vector2, sprite_scale: Vector2, flip_h: bool, is_ice: bool, is_ash: bool = false, zombie_id: String = "") -> void:
	if parent == null or zombie_id == "dr_zomboss":
		return
	var use_tex := frame_tex
	if use_tex == null and zombie_id != "":
		use_tex = ZombieVisualAssets.get_zombie_portrait(zombie_id)
	var eff_scale := sprite_scale * z_scale
	var sp_adj := Vector2(-sprite_pos.x if flip_h else sprite_pos.x, sprite_pos.y)
	var spawn_pos := world_pos + sp_adj * z_scale
	var tex_h := float(use_tex.get_height()) if use_tex != null else 140.0
	var foot_h := (84.0 if zombie_id in ZombieCanalCombatVisuals.BAKED_IDS else tex_h * 0.44) * absf(eff_scale.y)
	if use_tex != null:
		if is_ash:
			var ash := _AshCrumbleCorpse.new()
			ash.z_index = 4
			ash.texture = use_tex
			ash.flip_h = flip_h
			ash.base_scale = eff_scale
			ash.scale = eff_scale
			ash.base_pos = spawn_pos
			ash.position = spawn_pos
			ash.foot_h = foot_h
			ash.modulate = Color(1.9, 1.25, 0.55, 1.0)
			parent.add_child(ash)
		else:
			var corpse := _SelfCollapseCorpse.new()
			corpse.z_index = 4
			corpse.texture = use_tex
			corpse.flip_h = flip_h
			corpse.dir_x = 1.0 if flip_h else -1.0
			corpse.base_scale = eff_scale
			corpse.scale = eff_scale
			corpse.base_pos = spawn_pos
			corpse.position = spawn_pos
			corpse.foot_h = foot_h
			corpse.modulate = tint
			parent.add_child(corpse)
	if DisplayServer.get_name() == "headless":
		return
	if is_ash:
		FeedbackFX.spawn_ring_burst(parent, world_pos + Vector2(0.0, 6.0), Color(0.32, 0.28, 0.26, 0.78), 52.0, 0.30)
		_spawn_ash_motes(parent, world_pos + Vector2(0.0, -8.0), z_scale)
	elif is_ice:
		FeedbackFX.spawn_ring_burst(parent, world_pos + Vector2(0.0, 6.0), Color(0.50, 0.92, 1.0, 0.90), 46.0, 0.30)
	else:
		FeedbackFX.spawn_ring_burst(parent, world_pos + Vector2(0.0, 6.0), Color(0.76, 0.72, 0.62, 0.62), 36.0, 0.26)


static func _spawn_ash_motes(parent: Node, origin: Vector2, z_scale: Vector2) -> void:
	for i in range(7):
		var m := ColorRect.new()
		var sz := randf_range(3.5, 6.5)
		m.size = Vector2(sz, sz)
		m.color = Color(1.0, 0.52, 0.16, 0.92) if i < 2 else Color(0.18, 0.16, 0.18, 0.85)
		m.position = origin + Vector2(randf_range(-18.0, 18.0), randf_range(-24.0, 18.0)) * z_scale
		m.z_index = 8
		parent.add_child(m)
		var dur := randf_range(0.42, 0.60)
		var tw := m.create_tween().set_parallel(true)
		tw.tween_property(m, "position", m.position + Vector2(randf_range(-22.0, 22.0), randf_range(-52.0, -24.0)), dur)
		tw.tween_property(m, "modulate:a", 0.0, dur)
		tw.chain().tween_callback(m.queue_free)


static func spawn_custom_armor_shatter(parent: Node, world_pos: Vector2, armor_id: String, z_scale: Vector2) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var col := Color(0.72, 0.76, 0.82, 0.95)
	if armor_id == "mirror_magician":
		col = Color(0.62, 0.92, 1.0, 0.95)
	elif armor_id == "cleanser_monk":
		col = Color(0.95, 0.76, 0.34, 0.95)
	elif armor_id == "lightning_rod":
		col = Color(0.56, 0.66, 0.82, 0.95)
	for i in range(7):
		var sh := _ShardDebris.new()
		var r := randf_range(4.5, 8.5) * absf(z_scale.x)
		sh.poly = PackedVector2Array([Vector2(-r, -r * 0.4), Vector2(r * 0.8, -r * 0.7), Vector2(r, r * 0.5), Vector2(-r * 0.4, r * 0.8)])
		sh.col = col.lightened(randf_range(-0.12, 0.14))
		sh.position = world_pos + Vector2(randf_range(-10.0, 10.0), randf_range(-42.0, -18.0)) * z_scale
		sh.ground_y = world_pos.y + 34.0 * absf(z_scale.y)
		sh.vel = Vector2(randf_range(-85.0, 105.0), randf_range(-215.0, -110.0))
		sh.rot_spd = randf_range(-12.0, 12.0)
		sh.max_age = randf_range(0.55, 0.82)
		parent.add_child(sh)


static func spawn_cloth_hit_puff(parent: Node, world_pos: Vector2, tint: Color, z_scale: Vector2) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var base_col := Color(0.68, 0.66, 0.58, 0.86) * tint
	for i in range(5):
		var p := ColorRect.new()
		var sz := randf_range(4.0, 7.0) * absf(z_scale.x)
		p.size = Vector2(sz, sz)
		p.color = base_col
		p.position = world_pos + Vector2(randf_range(-10.0, 6.0), randf_range(-24.0, -4.0)) * z_scale
		p.z_index = 7
		parent.add_child(p)
		var tw := p.create_tween().set_parallel(true)
		tw.tween_property(p, "position", p.position + Vector2(randf_range(16.0, 48.0), randf_range(-28.0, 18.0)), 0.34)
		tw.tween_property(p, "modulate:a", 0.0, 0.34)
		tw.chain().tween_callback(p.queue_free)
