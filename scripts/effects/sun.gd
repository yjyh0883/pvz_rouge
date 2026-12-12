extends Area2D
class_name Sun

## 阳光掉落物（鼠标悬停自动收取，无需点击，z_index=45 确保迷雾/黑屏中清晰）

var sun_amount: int = 25
var fall_speed: float = 55.0
var lifetime: float = 10.0
var collected: bool = false
var _hover_delay: float = 0.16

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var anim_sprite: AnimatedSprite2D = $AnimSprite


func _ready() -> void:
	z_index = 45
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


func _input(event: InputEvent) -> void:
	if collected or _hover_delay > 0.0:
		return
	if event is InputEventMouseMotion:
		var mpos: Vector2 = (event as InputEventMouseMotion).position
		if mpos.distance_to(global_position) <= 72.0:
			collect()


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

	position.y += fall_speed * delta
	if position.y > 630.0:
		position.y = 630.0
		fall_speed = 0.0

	if _hover_delay <= 0.0:
		var mpos: Vector2 = get_global_mouse_position()
		if mpos.length_squared() > 4.0:
			var dist := mpos.distance_to(global_position)
			if dist <= 72.0:
				collect()
			elif dist <= 115.0:
				scale = scale.lerp(Vector2(1.16, 1.16), minf(1.0, real_dt * 14.0))
				modulate = Color(1.18, 1.15, 0.95, 1.0)
			else:
				scale = scale.lerp(Vector2.ONE, minf(1.0, real_dt * 10.0))
				if lifetime >= 2.2:
					modulate = Color.WHITE


func collect() -> void:
	if collected:
		return
	collected = true
	EventBus.sun_collected.emit(sun_amount)
	if get_parent():
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(1.0, 0.92, 0.28, 0.88), 44.0, 0.22)
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -18), "+%d☀" % sun_amount, Color(1.0, 0.94, 0.35), 17, 56)
	var tween := create_tween().set_parallel(true)
	tween.set_speed_scale(1.0 / maxf(0.05, Engine.time_scale))
	tween.tween_property(self, "position", Vector2(54, 48), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2(0.42, 0.42), 0.30)
	tween.tween_property(self, "modulate:a", 0.3, 0.30)
	tween.chain().tween_callback(queue_free)
