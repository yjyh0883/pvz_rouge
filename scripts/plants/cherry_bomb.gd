extends PlantBase
class_name CherryBomb

## 樱桃炸弹
## 放置后短暂蓄力膨胀并爆炸，消灭范围内所有僵尸

var explosion_timer: float = 0.8
var has_exploded: bool = false


func _ready() -> void:
	super._ready()
	_start_flash_effect()


func _process(delta: float) -> void:
	if has_exploded:
		return
	explosion_timer -= delta
	if explosion_timer <= 0:
		_explode()


func _start_flash_effect() -> void:
	"""闪烁与蓄力膨胀提示即将爆炸"""
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	if target == null:
		return
	var tween := create_tween().set_loops()
	tween.tween_property(target, "modulate", Color(1.5, 0.55, 0.55, 1.0), 0.14)
	tween.tween_property(target, "modulate", Color.WHITE, 0.14)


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

	_show_explosion_effect(explosion_range)
	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x)
	queue_free()


func _show_explosion_effect(explosion_range: float) -> void:
	"""显示原版 Boom 爆炸视觉特效"""
	var boom := Sprite2D.new()
	boom.texture = VisualAssets.get_texture("res://assets/effects/boom.png")
	boom.position = position
	var base_scale: float = max(1.0, explosion_range / 110.0)
	boom.scale = Vector2(base_scale * 0.4, base_scale * 0.4)
	get_parent().add_child(boom)

	var tween := boom.create_tween()
	tween.tween_property(boom, "scale", Vector2(base_scale * 1.25, base_scale * 1.25), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(boom, "modulate:a", 0.0, 0.35)
	tween.tween_callback(boom.queue_free)
