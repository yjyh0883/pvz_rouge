extends Area2D
class_name Sun

## 阳光掉落物（鼠标悬停自动收取，无需点击，z_index=45 确保迷雾/黑屏中清晰）

var sun_amount: int = 25
var fall_speed: float = 55.0
var lifetime: float = 10.0
var collected: bool = false
var _hover_delay: float = 0.16
var base_scale: float = 1.0
var _use_pop_arc: bool = false
var _vel: Vector2 = Vector2.ZERO
var _ground_y: float = 630.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var anim_sprite: AnimatedSprite2D = $AnimSprite


func _ready() -> void:
	z_index = 45
	add_to_group("suns")
	if collision_shape == null:
		var shape := CircleShape2D.new()
		shape.radius = 48.0
		collision_shape = CollisionShape2D.new()
		collision_shape.shape = shape
		add_child(collision_shape)
	elif collision_shape.shape is CircleShape2D:
		(collision_shape.shape as CircleShape2D).radius = 48.0
	if anim_sprite:
		anim_sprite.sprite_frames = VisualAssets.get_sun_frames()
		anim_sprite.play("idle")


func setup_pop_drop(origin: Vector2, ground_y: float = -1.0, visual_scale: float = 1.0, life_sec: float = 12.0, hover_delay: float = 0.24) -> void:
	position = Vector2(clampf(origin.x, 140.0, 1180.0), clampf(origin.y, 110.0, 610.0))
	_use_pop_arc = true
	fall_speed = 0.0
	_ground_y = clampf(ground_y if ground_y > 0.0 else (position.y + randf_range(16.0, 32.0)), 150.0, 625.0)
	_vel = Vector2(randf_range(-46.0, 46.0), randf_range(-160.0, -110.0))
	base_scale = clampf(visual_scale, 0.65, 1.35)
	scale = Vector2.ONE * base_scale
	lifetime = life_sec
	_hover_delay = hover_delay


func _try_collect_screen_pos(screen_pos: Vector2) -> bool:
	var wpos: Vector2 = get_canvas_transform().affine_inverse() * screen_pos
	if wpos.distance_to(global_position) <= PlatformProfile.get_pickup_radius(72.0):
		collect()
		MobileTouchHelper.mark_pickup_consumed()
		return true
	return false


func _input(event: InputEvent) -> void:
	if collected or _hover_delay > 0.0:
		return
	if event is InputEventMouseMotion:
		var mpos: Vector2 = get_global_mouse_position()
		if mpos.length_squared() > 4.0 and mpos.distance_to(global_position) <= PlatformProfile.get_pickup_radius(72.0):
			collect()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		if _try_collect_screen_pos((event as InputEventScreenTouch).position) and PlatformProfile.is_mobile():
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_try_collect_screen_pos((event as InputEventScreenDrag).position)


func _process(delta: float) -> void:
	var real_dt := delta / maxf(0.05, Engine.time_scale)
	if collected:
		return
	_hover_delay = maxf(0.0, _hover_delay - real_dt)
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if lifetime < 2.2:
		modulate.a = 0.55 + 0.45 * absf(sin(lifetime * 9.0))

	if _use_pop_arc:
		if position.y < _ground_y or _vel.y < 0.0:
			_vel.y += 420.0 * delta
			position += _vel * delta
			position.x = clampf(position.x, 120.0, 1200.0)
			if position.y >= _ground_y and _vel.y > 0.0:
				position.y = _ground_y
				_vel = Vector2(_vel.x * 0.35, -_vel.y * 0.30 if absf(_vel.y) > 45.0 else 0.0)
	else:
		position.y += fall_speed * delta
		if position.y > 630.0:
			position.y = 630.0
			fall_speed = 0.0

	if _hover_delay <= 0.0:
		var mpos: Vector2 = get_global_mouse_position()
		if mpos.length_squared() > 4.0:
			var dist := mpos.distance_to(global_position)
			var pickup_r := PlatformProfile.get_pickup_radius(72.0)
			if dist <= pickup_r:
				collect()
			elif dist <= pickup_r + 43.0:
				scale = scale.lerp(Vector2.ONE * (base_scale * 1.16), minf(1.0, real_dt * 14.0))
				modulate = Color(1.18, 1.15, 0.95, 1.0)
			else:
				scale = scale.lerp(Vector2.ONE * base_scale, minf(1.0, real_dt * 10.0))
				if lifetime >= 2.2:
					modulate = Color.WHITE


func collect() -> void:
	if collected:
		return
	collected = true
	EventBus.sun_collected.emit(sun_amount)
	if get_parent():
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(1.0, 0.92, 0.28, 0.88), 44.0, 0.22)
	var tween := create_tween().set_parallel(true)
	tween.set_speed_scale(1.0 / maxf(0.05, Engine.time_scale))
	tween.tween_property(self, "position", Vector2(54, 48), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2(0.42, 0.42), 0.30)
	tween.tween_property(self, "modulate:a", 0.3, 0.30)
	tween.chain().tween_callback(queue_free)
