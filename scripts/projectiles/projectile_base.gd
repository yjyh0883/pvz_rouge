extends Area2D
class_name ProjectileBase

## 子弹基类

var damage: float = 20.0
var speed: float = 300.0
var row: int = 0
var slow_effect: float = 0.0
var slow_duration: float = 3.0

@onready var sprite_rect: ColorRect = get_node_or_null("SpriteRect") as ColorRect


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_setup_visual()


func _setup_visual() -> void:
	"""子类重写以设置外观"""
	pass


func _process(delta: float) -> void:
	position.x += speed * delta
	# 同行僵尸碰撞命中检测（僵尸为 Node2D，不触发 Area2D 物理重叠）
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and zombie.is_active and zombie.get_row() == row:
			if absf(zombie.position.x - position.x) < 28.0:
				_hit_zombie(zombie)
				return
	# 超出屏幕范围后销毁
	if position.x > 1400 or position.x < -100:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("zombies"):
		_hit_zombie(body)


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("zombies"):
		_hit_zombie(area)


func _hit_zombie(zombie: Node) -> void:
	if not is_instance_valid(zombie):
		return
	zombie.take_damage(damage)
	if slow_effect > 0:
		zombie.apply_slow(slow_effect, slow_duration)
	queue_free()