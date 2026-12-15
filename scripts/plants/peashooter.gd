extends PlantBase
class_name Peashooter

## 射手植物基类（豌豆射手 / 双发射手 / 三线射手 / 小喷菇 / 寒冰射手）
## 支持连发、三线散射、近距射程限制、子弹时间专注加速与全图集火追踪

var projectile_scene: PackedScene


func _ready() -> void:
	super._ready()
	if plant_data != null:
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = get_effective_stat("attack_cooldown")


func _get_tactical() -> TacticalController:
	return get_tree().get_first_node_in_group("tactical_controller") as TacticalController


func _attack_process(delta: float) -> void:
	var tac := _get_tactical()
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	if not _has_zombies_in_row(tac):
		attack_timer = minf(attack_timer, 0.22)
		return

	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		var burst := maxi(1, plant_data.shots_per_burst)
		if plant_data.plant_id == "repeater":
			if star_level >= 3:
				burst += 1
			if star_level >= 4 and randf() < 0.35:
				burst += 1
		elif star_level >= 4 and randf() < 0.25:
			burst += 1
		burst += BuildCombatEngine.roll_extra_shots()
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


func _get_effective_range() -> float:
	var max_range: float = plant_data.attack_range if plant_data != null else 0.0
	if plant_data != null and plant_data.plant_id == "puff_shroom" and star_level >= 3 and max_range > 0.0:
		return max_range * 1.45
	return max_range


func _has_zombies_in_row(tac: TacticalController = null) -> bool:
	var max_range: float = _get_effective_range()
	if tac != null and tac.has_focus_enemies():
		var fpos := tac.get_focus_position()
		if max_range <= 0.0 or max_range >= 900.0 or position.distance_to(fpos) <= max_range + 120.0:
			return true
	var target_rows := _get_target_rows()
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("get_row"):
			if zombie.get_row() in target_rows and zombie.position.x > position.x:
				if max_range <= 0.0 or (zombie.position.x - position.x) <= max_range:
					return true
	return false


func _shoot() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var dmg := get_effective_stat("attack_damage")
	var max_range: float = _get_effective_range()
	var slow: float = plant_data.slow_effect if plant_data != null else 0.0
	var parent_node := get_parent()
	if parent_node == null:
		return
	var shot_sfx := "shoot_ice" if slow > 0.0 else ("shoot_spore" if (plant_data != null and plant_data.plant_id == "puff_shroom") else "shoot_pea")
	Sfx.play(shot_sfx, 0.10, -6.0)

	var tac := _get_tactical()
	var use_focus: bool = tac != null and tac.has_focus_enemies() and (max_range <= 0.0 or max_range >= 900.0 or position.distance_to(tac.get_focus_position()) <= max_range + 120.0)
	if use_focus:
		var pea := projectile_scene.instantiate() as ProjectileBase
		pea.position = position + Vector2(30, -10)
		pea.damage = dmg * TacticalController.FOCUS_DMG_MULT
		pea.row = grid_pos.y
		pea.slow_effect = slow
		_apply_tier_projectile_traits(pea)
		if max_range > 0.0 and max_range < 900.0:
			pea.max_travel = max_range + 140.0
		pea.set_focus_target(tac.get_focus_target_node(), tac.get_focus_position())
		parent_node.add_child(pea)
		return

	for target_row in _get_target_rows():
		var pea := projectile_scene.instantiate() as ProjectileBase
		pea.position = position + Vector2(30, -10)
		pea.damage = dmg
		pea.row = target_row
		pea.slow_effect = slow
		_apply_tier_projectile_traits(pea)
		if max_range > 0.0 and max_range < 900.0:
			pea.max_travel = max_range + 40.0
		parent_node.add_child(pea)

		if target_row != grid_pos.y:
			var target_y := GridManager.GRID_START_Y + target_row * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5 - 10.0
			var tw := pea.create_tween()
			tw.tween_property(pea, "position:y", target_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _apply_tier_projectile_traits(pea: ProjectileBase) -> void:
	if plant_data == null or star_level < 3:
		return
	match plant_data.plant_id:
		"peashooter", "puff_shroom":
			pea.pierce_remaining = 2 if star_level >= 4 else 1
		"threepeater":
			pea.splash_radius = 85.0 if star_level >= 4 else 70.0
			pea.splash_damage_ratio = 0.65 if star_level >= 4 else 0.45
		"snow_pea":
			pea.splash_radius = 105.0 if star_level >= 4 else 85.0
			pea.splash_damage_ratio = 0.55 if star_level >= 4 else 0.40
			pea.splash_slow = plant_data.slow_effect
			if star_level >= 4:
				pea.slow_duration = 4.2


func _shoot_delayed_burst(delay: float = 0.14) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(_shoot)
