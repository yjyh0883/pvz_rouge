extends Area2D
class_name Sun

## 阳光掉落物
## 点击或自动收集后增加阳光

var sun_amount: int = 25
var fall_speed: float = 60.0
var lifetime: float = 8.0
var collected: bool = false

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	if collision_shape == null:
		var shape := CircleShape2D.new()
		shape.radius = 20.0
		collision_shape = CollisionShape2D.new()
		collision_shape.shape = shape
		add_child(collision_shape)
	input_event.connect(_on_input_event)


func _process(delta: float) -> void:
	if collected:
		return
	lifetime -= delta
	if lifetime <= 0:
		queue_free()
		return
	position.y += fall_speed * delta
	# 到达地面后停止下落
	if position.y > 600:
		position.y = 600
		fall_speed = 0


func _on_input_event(viewport: Node, event: InputEvent, shape_idx: int) -> void:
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
	# 飞向阳光计数器的动画
	var tween := create_tween()
	tween.tween_property(self, "position", Vector2(60, 30), 0.3)
	tween.tween_callback(queue_free)