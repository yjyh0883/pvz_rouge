extends RefCounted
class_name ZombieCanalWaterDeathFX

## Water-only death presentation. Do not keep a zombie/collision or change kill accounting.
const IDS := ["canal_lifeguard", "canal_sailor", "canal_diver", "canal_netter", "canal_harpooner"]

class WaterCorpse extends Node2D:
	var sprite: Sprite2D
	var head: Sprite2D
	var strip: SpriteFrames
	var anim: String
	var start_pos: Vector2
	var start_offset := 0.0
	var direction := -1.0
	var age := 0.0
	var sink_delay := 0.28
	var sink_duration := 0.70
	var factor := 1.0
	var baked := false
	var surface_y := 0.0
	var splash_x := 0.0
	var lifetime := 1.60

	func _process(delta: float) -> void:
		age += delta
		var t := clampf((age - sink_delay) / sink_duration, 0.0, 1.0)
		var fall := smoothstep(0.10, 0.82, age)
		if baked:
			sprite.texture = strip.get_frame_texture(anim, mini(9, int(age * 10.0)))
		else:
			# The fishing units use their shipped, headless single-arm poses.
			sprite.rotation = direction * 0.68 * fall
			if head != null:
				var q := clampf(age / 0.62, 0.0, 1.0)
				head.position = start_pos + Vector2(direction * (13.0 + q * 62.0), -22.0 + start_offset - sin(q * PI) * 12.0 + q*q*95.0) * factor
				head.rotation = direction * q * 2.1
				head.visible = q < 1.0
		sprite.position = start_pos + Vector2(direction * 15.0 * fall, (start_offset + 126.0 * t * t) * factor)
		if t >= 1.0: sprite.visible = false
		queue_redraw()
		if age >= lifetime: queue_free()

	func _draw() -> void:
		# Fixed surface: the sprite sinks through it, never a land corpse on
		# the pool. Stagger the head/torso splash and the final bubbles.
		var hit := age - 0.38
		for k in range(2):
			var q := clampf((hit - k * 0.17) / 0.56, 0.0, 1.0)
			if hit < k * 0.17 or q >= 1.0: continue
			var c := Color(0.88, 0.98, 1.0, (1.0-q)*0.95)
			var impact_x := direction * (62.0 if k == 0 else 20.0)*factor
			draw_set_transform(Vector2(impact_x, surface_y), 0.0, Vector2(1.0, 0.29))
			draw_arc(Vector2.ZERO, (11.0 + q * 45.0)*factor, 0.0, TAU, 32, Color(0.08, 0.47, 0.69, (1.0-q)*0.58), 4.4, true)
			draw_arc(Vector2.ZERO, (11.0 + q * 45.0)*factor, 0.0, TAU, 32, c, 2.5, true)
		draw_set_transform(Vector2.ZERO)
		var p := hit / 0.49
		if p >= 0.0 and p < 1.0:
			for i in range(8):
				var spread := float(i-3.5) * 9.0 * p * factor
				var rise := -sin(p*PI) * (23.0 + float(i%3)*10.0)*factor
				draw_circle(Vector2(direction * 62.0 * factor + spread, surface_y + rise), 1.5 + float(i%3)*0.65, Color(0.78, 0.95, 1.0, 1.0-p), true, -1.0, true)
		for i in range(4):
			var q := (age - 0.68 - i*0.10) / 0.48
			if q < 0.0 or q >= 1.0: continue
			var at := Vector2(splash_x + sin(i*4.0)*15.0*factor + sin(q*5.0)*3.0, surface_y - 18.0*q*factor)
			draw_arc(at, 2.0 + q*2.0, 0.0, TAU, 12, Color(0.79, 0.95, 1.0, 0.78*(1.0-q)), 1.4, true)

static func on_pool_cell(zb: Node2D) -> bool:
	var grid := zb.call("_get_grid_manager") as Node
	if grid == null: return false
	var first: Vector2 = grid.call("grid_to_world", 0, 0)
	var next: Vector2 = grid.call("grid_to_world", 0, 1)
	var width := next.x-first.x
	if width <= 0.0: return false
	var col := int(floor((zb.position.x-first.x+width*0.5)/width))
	# Do not clamp the dry spawn road to the last pool cell. Puddles aren't pools.
	return col >= 0 and grid.call("get_cell", int(zb.get("row")), col) != null and int(grid.call("get_terrain_at", int(zb.get("row")), col)) == TerrainRule.TerrainType.WATER

static func spawn_death(zb: Node2D, id: String, strip: SpriteFrames, anim: String) -> bool:
	if id not in IDS or not on_pool_cell(zb): return false
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if sp == null or sp.sprite_frames == null: return false
	var fx := WaterCorpse.new()
	fx.name = "CanalWaterDeath"
	fx.set_meta("canal_water_death_id", id)
	fx.set_meta("canal_water_death_state", anim if strip != null else "head_drop_sink")
	fx.baked = strip != null
	fx.strip = strip
	fx.anim = anim
	fx.direction = 1.0 if sp.flip_h else -1.0
	fx.factor = zb.scale.y
	fx.surface_y = BodyShaderHelper.WATER_LINE_OFFSET_Y
	fx.splash_x = fx.direction * 22.0
	fx.z_index = 7
	fx.position = zb.position
	fx.start_pos = zb.get("_base_sprite_pos") * zb.scale
	if sp.flip_h: fx.start_pos.x *= -1.0
	var s := Sprite2D.new()
	s.name = "SubmergingBody"
	if strip != null:
		s.texture = strip.get_frame_texture(anim, 0)
	else:
		s.texture = load("res://assets/zombies/%s/lost_head_walk/frame_00.png" % id) as Texture2D
		var h := Sprite2D.new()
		h.name = "DetachedHead"
		h.texture = load("res://assets/zombies/parts/%s_head.png" % id) as Texture2D
		if h.texture == null:
			fx.free(); s.free(); h.free(); return false
		h.flip_h = sp.flip_h
		h.scale = sp.scale * zb.scale
		h.modulate = zb.call("_get_base_tint")
		h.z_index = -1
		fx.head = h
		fx.add_child(h)
	if s.texture == null:
		fx.free(); s.free(); return false
	s.z_index = -1
	s.flip_h = sp.flip_h
	s.scale = sp.scale * zb.scale
	s.modulate = zb.call("_get_base_tint")
	fx.sprite = s
	match id:
		"canal_lifeguard": fx.sink_delay = 0.42; fx.sink_duration = 0.68
		"canal_sailor": fx.sink_delay = 0.22; fx.sink_duration = 0.68
		"canal_diver":
			fx.sink_delay = 0.20; fx.sink_duration = 0.66
			# Dive loops already sit lower; do not pop up to a dry walk pose.
			var st := zb.get("trait_state") as Dictionary
			var phase := str(st.get("canal_dive_phase", ""))
			var progress := clampf(float(st.get("canal_dive_t",0.0))/0.67,0.0,1.0)
			fx.start_offset = 12.0 * (1.0 if phase == "dive_loop" else (progress if phase == "dive_enter" else (1.0-progress if phase == "dive_exit" else 0.0)))
		_: fx.sink_delay = 0.31; fx.sink_duration = 0.75
	if bool(zb.get("is_eating")): fx.start_offset = maxf(fx.start_offset, float(zb.get_meta("_water_sink_offset",0.0)))
	fx.add_child(s)
	zb.get_parent().add_child(fx)
	s.position = fx.start_pos + Vector2(0.0, fx.start_offset*fx.factor)
	BodyShaderHelper.apply_body_clip(s, fx.global_position.y + fx.surface_y, 3.0, false, 6.0)
	if fx.head != null:
		fx.head.position = fx.start_pos + Vector2(fx.direction*13.0, -22.0+fx.start_offset)*fx.factor
		BodyShaderHelper.apply_body_clip(fx.head, fx.global_position.y + fx.surface_y, 3.0, false, 6.0)
	zb.set("arm_dropped", true)
	# A lethal anchor break must not launch the anchor onto an imaginary lawn.
	var state := zb.get("trait_state") as Dictionary
	if id == "canal_sailor": state["canal_anchor_pop"] = false
	return true

