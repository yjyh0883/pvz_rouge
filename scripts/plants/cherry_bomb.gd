extends PlantBase
class_name CherryBomb

## 一次性爆破植物（樱桃炸弹 / 火爆辣椒 / 寒冰菇）
## 放置后短暂蓄力并按 bomber_mode 触发范围爆破、整行烈焰（融化冰面）或全屏冰冻

var explosion_timer: float = 0.8
var has_exploded: bool = false


func _ready() -> void:
	super._ready()
	_start_flash_effect()


func _process(delta: float) -> void:
	if has_exploded:
		return
	explosion_timer -= delta
	if explosion_timer <= 0.0:
		_explode()


func _start_flash_effect() -> void:
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	if target == null:
		return
	var is_ice := plant_data != null and plant_data.bomber_mode == "global_freeze"
	var flash_col := Color(0.55, 1.15, 1.8, 1.0) if is_ice else Color(1.5, 0.55, 0.55, 1.0)
	var tween := create_tween().set_loops()
	tween.tween_property(target, "modulate", flash_col, 0.14)
	tween.tween_property(target, "modulate", Color.WHITE, 0.14)


func _explode() -> void:
	has_exploded = true
	var mode := plant_data.bomber_mode if plant_data != null else "area"
	var explosion_damage := get_effective_stat("explosion_damage")
	var zombies := get_tree().get_nodes_in_group("zombies")

	match mode:
		"row_flame":
			for zombie in zombies:
				if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("get_row"):
					if zombie.get_row() == grid_pos.y:
						zombie.take_damage(explosion_damage)
			var grid_ref := _get_grid_manager()
			if grid_ref:
				grid_ref.melt_ice_in_row(grid_pos.y)
			_show_row_flame_effect()
		"global_freeze":
			var freeze_dur := 4.5 + float(star_level - 1) * 0.6
			var slow_amt := plant_data.slow_effect if plant_data != null else 0.85
			for zombie in zombies:
				if is_instance_valid(zombie) and zombie.is_active:
					zombie.take_damage(explosion_damage)
					if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("apply_slow"):
						zombie.apply_slow(slow_amt, freeze_dur)
			_show_freeze_flash_effect()
		_:
			var explosion_range := plant_data.explosion_range if plant_data != null else 150.0
			for zombie in zombies:
				if is_instance_valid(zombie) and position.distance_to(zombie.position) <= explosion_range:
					zombie.take_damage(explosion_damage)
			_show_explosion_effect(explosion_range)

	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x)
	queue_free()


func _show_explosion_effect(explosion_range: float) -> void:
	var boom := Sprite2D.new()
	boom.texture = VisualAssets.get_texture("res://assets/effects/boom.png")
	boom.position = position
	var base_scale: float = maxf(1.0, explosion_range / 110.0)
	boom.scale = Vector2(base_scale * 0.4, base_scale * 0.4)
	get_parent().add_child(boom)

	var tween := boom.create_tween()
	tween.tween_property(boom, "scale", Vector2(base_scale * 1.25, base_scale * 1.25), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(boom, "modulate:a", 0.0, 0.35)
	tween.tween_callback(boom.queue_free)


func _show_row_flame_effect() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var row_y := GridManager.GRID_START_Y + grid_pos.y * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	var center_x := GridManager.GRID_START_X + GridManager.COLS * GridManager.CELL_SIZE.x * 0.5
	var frames := VisualAssets.get_effect_frames("jalapeno_explode", 14.0, false)
	var flame := AnimatedSprite2D.new()
	flame.sprite_frames = frames
	flame.position = Vector2(center_x, row_y - 12.0)
	flame.scale = Vector2(1.18, 0.92)
	flame.z_index = 6
	parent_node.add_child(flame)
	flame.play("play")
	var tw := flame.create_tween()
	tw.tween_interval(0.38)
	tw.tween_property(flame, "modulate:a", 0.0, 0.24)
	tw.tween_callback(flame.queue_free)


func _show_freeze_flash_effect() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var overlay := ColorRect.new()
	overlay.position = Vector2.ZERO
	overlay.size = Vector2(1280, 720)
	overlay.color = Color(0.42, 0.80, 1.0, 0.42)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 8
	parent_node.add_child(overlay)
	var tw := overlay.create_tween()
	tw.tween_property(overlay, "color:a", 0.0, 0.55)
	tw.tween_callback(overlay.queue_free)
