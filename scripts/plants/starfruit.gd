extends PlantBase
class_name Starfruit



const STAR_DIRS: Array[Vector2] = [
	Vector2(0.0, -1.0), 
	Vector2(0.0, 1.0), 
	Vector2(-1.0, 0.0), 
	Vector2(0.88, -0.47), 
	Vector2(0.88, 0.47), 
]

var projectile_scene: PackedScene = null


func _ready() -> void :
	super._ready()
	if plant_data != null and plant_data.projectile_scene != "":
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = get_effective_stat("attack_cooldown")


func _get_tactical() -> TacticalController:
	return get_tree().get_first_node_in_group("tactical_controller") as TacticalController


func _attack_process(delta: float) -> void :
	var tac: = _get_tactical()
	var eff_delta: = delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	if not _has_any_target(tac):
		attack_timer = minf(attack_timer, 0.2)
		return
	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		var volleys: = 1
		if star_level >= 4 and randf() < 0.3:
			volleys += 1
		_fire_star_volley(tac)
		for i in range(1, volleys):
			var tw: = create_tween()
			tw.tween_interval(0.14 * float(i))
			tw.tween_callback(_fire_star_volley.bind(tac))
		var extra: = BuildCombatEngine.roll_extra_shots()
		for j in range(extra):
			var tw_ex: = create_tween()
			tw_ex.tween_interval(0.08 * float(j + 1))
			tw_ex.tween_callback(_fire_bonus_homing_stars.bind(2, tac))
		attack_timer = get_effective_stat("attack_cooldown")


func _has_any_target(tac: TacticalController) -> bool:
	if tac != null and tac.has_focus_enemies() and FocusFireHelper.can_plant_support_focus(self, tac.get_focus_position(), tac.get_focus_row()):
		return true
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.is_active and not IZombiePotionCombat.is_cloaked(z) and not (ZombossBattleController.is_zomboss(z) and not ZombossBattleController.is_head_exposed(z)) and z.position.distance_to(position) <= 1100.0:
			return true
	return false


func _fire_star_volley(tac: TacticalController = null) -> void :
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var parent_node: = get_parent()
	if parent_node == null:
		return
	Sfx.play("shoot_pea", 0.12, -5.0)
	var dmg: = get_effective_stat("attack_damage")
	var use_focus: = tac != null and tac.has_focus_enemies() and FocusFireHelper.can_plant_support_focus(self, tac.get_focus_position(), tac.get_focus_row())
	var focus_dir_idx: int = -1
	var fpos: = tac.get_focus_position() if use_focus else Vector2.ZERO
	if use_focus:
		var fdir: = (fpos - position).normalized() if (fpos - position).length_squared() > 1.0 else Vector2.RIGHT
		var best_dot: = -2.0
		for j in range(STAR_DIRS.size()):
			var d: = STAR_DIRS[j].normalized().dot(fdir)
			if d > best_dot:
				best_dot = d
				focus_dir_idx = j
	for i in range(STAR_DIRS.size()):
		var star: = projectile_scene.instantiate() as ProjectileBase
		star.position = position + STAR_DIRS[i] * 24.0
		star.damage = dmg
		star.row = grid_pos.y
		star.custom_dir = STAR_DIRS[i].normalized()
		star.max_travel = 1100.0
		if star_level >= 3:
			star.pierce_remaining = 1
			star.speed = 430.0
		if star_level >= 4:
			star.splash_radius = 65.0
			star.splash_damage_ratio = 0.45
		if use_focus and i == focus_dir_idx:
			star.damage = dmg * BrainTraitService.get_focus_dmg_mult()
			star.set_focus_curve(tac.get_focus_target_node(), fpos, 0, STAR_DIRS[i])
		CardInscriptionService.apply_to_projectile(self, star)
		parent_node.add_child(star)


func _fire_bonus_homing_stars(count: int, tac: TacticalController = null) -> void :
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var parent_node: = get_parent()
	if parent_node == null:
		return
	var cands: Array[Node2D] = []
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z: = zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and not IZombiePotionCombat.is_cloaked(z) and not (ZombossBattleController.is_zomboss(z) and not ZombossBattleController.is_head_exposed(z)) and z.position.distance_to(position) <= 1100.0:
			cands.append(z)
	if cands.is_empty():
		return
	cands.sort_custom( func(a: Node2D, b: Node2D) -> bool: return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
	if tac != null and tac.has_focus_enemies():
		var ft: = tac.get_focus_target_node() as Node2D
		if ft != null and is_instance_valid(ft) and (ft in cands):
			cands.erase(ft);cands.push_front(ft)
	var dmg: = get_effective_stat("attack_damage")
	for i in range(count):
		var target: Node2D = cands[i % cands.size()]
		var dir: = (target.position - position).normalized() if (target.position - position).length_squared() > 1.0 else Vector2.RIGHT
		var star: = projectile_scene.instantiate() as ProjectileBase
		star.position = position + dir * 24.0
		star.damage = dmg
		star.row = grid_pos.y
		star.max_travel = 1100.0
		if star_level >= 3:
			star.pierce_remaining = 1;star.speed = 430.0
		if star_level >= 4:
			star.splash_radius = 65.0;star.splash_damage_ratio = 0.45
		var t_row: = int(target.call("get_row")) if target.has_method("get_row") else grid_pos.y
		star.set_focus_curve(target, target.position, t_row - grid_pos.y, dir)
		CardInscriptionService.apply_to_projectile(self, star)
		parent_node.add_child(star)
