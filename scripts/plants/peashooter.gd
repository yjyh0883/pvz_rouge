extends PlantBase
class_name Peashooter

## 射手植物基类（豌豆射手 / 双发射手 / 三线射手 / 小喷菇）
## 支持连发、三线散射、近距孢子射程限制，以及 4★ 金卡概率额外连发

var projectile_scene: PackedScene


func _ready() -> void:
	super._ready()
	if plant_data != null:
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = get_effective_stat("attack_cooldown")


func _attack_process(delta: float) -> void:
	if not _has_zombies_in_row():
		attack_timer = minf(attack_timer, 0.25)
		return

	attack_timer -= delta
	if attack_timer <= 0.0:
		var burst := maxi(1, plant_data.shots_per_burst)
		if star_level >= 4 and randf() < 0.25:
			burst += 1
		_shoot()
		for i in range(1, burst):
			_shoot_delayed_burst(0.14 * float(i))
		attack_timer = get_effective_stat("attack_cooldown")


func _get_target_rows() -> Array[int]:
	var rows: Array[int] = []
	if plant_data != null and plant_data.multi_lane:
		for dr: int in [-1, 0, 1]:
			var r: int = grid_pos.y + dr
			if r >= 0 and r < GridManager.ROWS:
				rows.append(r)
	else:
		rows.append(grid_pos.y)
	return rows


func _has_zombies_in_row() -> bool:
	var target_rows := _get_target_rows()
	var max_range: float = plant_data.attack_range if plant_data != null else 0.0
	var zombies := get_tree().get_nodes_in_group("zombies")
	for zombie in zombies:
		if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("get_row"):
			if zombie.get_row() in target_rows and zombie.position.x > position.x:
				if max_range <= 0.0 or (zombie.position.x - position.x) <= max_range:
					return true
	return false


func _shoot() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var dmg := get_effective_stat("attack_damage")
	var max_range: float = plant_data.attack_range if plant_data != null else 0.0
	var slow: float = plant_data.slow_effect if plant_data != null else 0.0
	var parent_node := get_parent()
	if parent_node == null:
		return

	for target_row in _get_target_rows():
		var pea := projectile_scene.instantiate() as ProjectileBase
		pea.position = position + Vector2(30, -10)
		pea.damage = dmg
		pea.row = target_row
		pea.slow_effect = slow
		if max_range > 0.0 and max_range < 900.0:
			pea.max_travel = max_range + 40.0
		parent_node.add_child(pea)

		if target_row != grid_pos.y:
			var target_y := GridManager.GRID_START_Y + target_row * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5 - 10.0
			var tw := pea.create_tween()
			tw.tween_property(pea, "position:y", target_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _shoot_delayed_burst(delay: float = 0.14) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(_shoot)
