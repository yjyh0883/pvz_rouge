extends Area2D
class_name Sun

## 阳光掉落物
## 点击后飞向左上角阳光槽并结算阳光

var sun_amount: int = 25
var fall_speed: float = 55.0
var lifetime: float = 9.0
var collected: bool = false

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var anim_sprite: AnimatedSprite2D = $AnimSprite


func _ready() -> void:
	if collision_shape == null:
		var shape := CircleShape2D.new()
		shape.radius = 34.0
		collision_shape = CollisionShape2D.new()
		collision_shape.shape = shape
		add_child(collision_shape)
	if anim_sprite:
		anim_sprite.sprite_frames = VisualAssets.get_sun_frames()
		anim_sprite.play("idle")
	input_event.connect(_on_input_event)


func _process(delta: float) -> void:
	if collected:
		return
	lifetime -= delta
	if lifetime <= 0:
		queue_free()
		return
	position.y += fall_speed * delta
	if position.y > 630.0:
		position.y = 630.0
		fall_speed = 0.0


func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if collected:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		collect()


func collect() -> void:
	"""收集阳光"""
	if collected:
		return
	collected = true
	EventBus.sun_collected.emit(sun_amount)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position", Vector2(54, 48), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2(0.45, 0.45), 0.35)
	tween.tween_property(self, "modulate:a", 0.3, 0.35)
	tween.chain().tween_callback(queue_free)
