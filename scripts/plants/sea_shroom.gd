extends PlantBase
class_name SeaShroom

## 水兵菇（水生夜战菌菇）：享黑夜+积水双加成，水坑干涸进入15秒脱水倒计时（4阶30秒）

var projectile_scene: PackedScene = null
var dehydrate_timer: float = -1.0
var is_dry: bool = false
var _dry_toast_cd: float = 0.0


func _ready() -> void:
	super._ready()
	if plant_data != null and plant_data.projectile_scene != "":
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = get_effective_stat("attack_cooldown") * 0.5


func _get_tactical() -> TacticalController:
	return get_tree().get_first_node_in_group("tactical_controller") as TacticalController


func _attack_process(delta: float) -> void:
	_tick_dehydration(delta)
	if not is_active:
		return
	var tac := _get_tactical()
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager()) * (0.75 if is_dry else 1.0)
	if not _has_target(tac):
		attack_timer = minf(attack_timer, 0.22)
		return
	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		var burst := 1 + BuildCombatEngine.roll_extra_shots()
		_shoot(tac)
		for i in range(1, burst):
			var tw := create_tween()
			tw.tween_interval(0.14 * float(i))
			tw.tween_callback(_shoot.bind(tac))
		attack_timer = get_effective_stat("attack_cooldown")


func _tick_dehydration(delta: float) -> void:
	if cell_terrain == TerrainRule.TerrainType.WATER:
		_clear_dry_state()
		return
	var env := get_tree().get_first_node_in_group("environment_controller")
	var plv := 0
	if env != null and env.has_method("get_cell_eco"):
		plv = int((env.call("get_cell_eco", grid_pos.y, grid_pos.x) as Dictionary).get("puddle_level", 0))
	if plv >= 1:
		_clear_dry_state()
		return
	var first_dry := not is_dry
	is_dry = true
	dehydrate_timer = -1.0
	_dry_toast_cd -= delta
	set_eco_status("dehydrated")
	if (first_dry or _dry_toast_cd <= 0.0) and get_parent() != null:
		_dry_toast_cd = 6.0
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -36), "☀ 缺水(-25%速/-15%程)", Color(1.0, 0.78, 0.28), 13)


func _clear_dry_state() -> void:
	is_dry = false
	dehydrate_timer = -1.0
	if eco_status == "dehydrated":
		set_eco_status("")


func _effective_range() -> float:
	var base_r := plant_data.attack_range if plant_data != null else 320.0
	if star_level >= 3:
		base_r *= 1.40
	return base_r * WeatherAdaptability.get_range_mult(self) * (0.85 if is_dry else 1.0)


func _has_target(tac: TacticalController) -> bool:
	if tac != null and tac.has_focus_enemies() and FocusFireHelper.can_plant_support_focus(self, tac.get_focus_position(), tac.get_focus_row()):
		return true
	var max_r := _effective_range()
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.has_method("get_row"):
			if int(z.call("get_row")) == grid_pos.y and z.position.x > position.x and (z.position.x - position.x) <= max_r:
				return true
	return false


func _shoot(tac: TacticalController) -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var parent_node := get_parent()
	if parent_node == null:
		return
	var muzzle := position + Vector2(20.0, 2.0)
	var pea := projectile_scene.instantiate() as ProjectileBase
	pea.position = muzzle
	pea.damage = get_effective_stat("attack_damage")
	pea.row = grid_pos.y
	pea.max_travel = _effective_range() + 35.0
	pea.modulate = Color(0.55, 0.96, 0.88)
	if star_level >= 3:
		pea.pierce_remaining = 1
	if tac != null and tac.has_focus_enemies() and FocusFireHelper.can_plant_support_focus(self, tac.get_focus_position(), tac.get_focus_row()):
		pea.damage *= BrainTraitService.get_focus_dmg_mult()
		pea.set_focus_curve(tac.get_focus_target_node(), tac.get_focus_position(), tac.get_focus_row() - grid_pos.y, Vector2.RIGHT)
	CardInscriptionService.apply_to_projectile(self, pea)
	parent_node.add_child(pea)
	pea.play_muzzle_pop(Vector2.RIGHT)
	Sfx.play("shoot_spore", 0.10, -6.0)
	FeedbackFX.spawn_muzzle_puff(parent_node, muzzle, Vector2.RIGHT, Color(0.45, 0.95, 0.85))
