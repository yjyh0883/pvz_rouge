extends PlantBase
class_name CherryBomb

## 樱桃炸弹
## 放置后立即爆炸，消灭范围内所有僵尸

var explosion_timer: float = 0.8
var has_exploded: bool = false


func _ready() -> void:
	super._ready()
	# 樱桃炸弹显示闪烁效果
	_start_flash_effect()


func _process(delta: float) -> void:
	if has_exploded:
		return
	explosion_timer -= delta
	if explosion_timer <= 0:
		_explode()


func _start_flash_effect() -> void:
	"""闪烁效果提示即将爆炸"""
	var tween := create_tween()
	tween.set_loops()
	tween.tween_property(sprite_rect, "modulate", Color(1, 0.3, 0.3, 0.5), 0.15)
	tween.tween_property(sprite_rect, "modulate", Color(1, 1, 1, 1), 0.15)


func _explode() -> void:
	"""爆炸，对范围内所有僵尸造成伤害"""
	has_exploded = true
	var explosion_range := plant_data.explosion_range
	var explosion_damage := plant_data.explosion_damage

	var zombies := get_tree().get_nodes_in_group("zombies")
	for zombie in zombies:
		if not is_instance_valid(zombie):
			continue
		var dist := position.distance_to(zombie.position)
		if dist <= explosion_range:
			zombie.take_damage(explosion_damage)

	# 视觉爆炸效果
	_show_explosion_effect(explosion_range)
	EventBus.plant_died.emit(self)
	queue_free()


func _show_explosion_effect(explosion_range: float) -> void:
	"""显示爆炸视觉特效"""
	var effect := ColorRect.new()
	effect.size = Vector2(explosion_range * 2, explosion_range * 2)
	effect.position = position - Vector2(explosion_range, explosion_range)
	effect.color = Color(1, 0.3, 0, 0.6)
	get_parent().add_child(effect)

	var tween := create_tween()
	tween.tween_property(effect, "color:a", 0.0, 0.5)
	tween.tween_callback(effect.queue_free)