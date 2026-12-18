extends PlantBase
class_name Cattail

## 猫尾草（全图追踪射手）：可直接水坑/水面种植并享加速；3阶双连射，4阶命中水区减速并+20%增伤

var projectile_scene: PackedScene = null
var _shoot_tween: Tween = null
var _volley_count: int = 0


func _ready() -> void:
	super._ready()
	if plant_data != null and plant_data.projectile_scene != "":
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = get_effective_stat("attack_cooldown") * 0.5


func _get_tactical() -> TacticalController:
	return get_tree().get_first_node_in_group("tactical_controller") as TacticalController


func _attack_process(delta: float) -> void:
	var tac := _get_tactical()
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	var target := _pick_target(tac)
	if target == null:
		attack_timer = minf(attack_timer, 0.20)
		return
	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		_volley_count += 1
		var extra_t3 := star_level >= 3 and _volley_count % 3 == 0
		var shots := 2 + (1 if extra_t3 else 0) + BuildCombatEngine.roll_extra_shots()
		_fire_spike(target, tac != null and tac.has_focus_enemies() and target == tac.get_focus_target_node(), false)
		for i in range(1, shots):
			var is_bonus := extra_t3 and i == 2
			var tw := create_tween()
			tw.tween_interval(0.14 * float(i))
			tw.tween_callback(_fire_delayed.bind(tac, is_bonus))
		attack_timer = get_effective_stat("attack_cooldown")


func _fire_delayed(tac: TacticalController, is_bonus: bool = false) -> void:
	if not is_active or not is_inside_tree():
		return
	var target := _pick_target(tac)
	if target != null:
		_fire_spike(target, tac != null and tac.has_focus_enemies() and target == tac.get_focus_target_node(), is_bonus)


func _pick_target(tac: TacticalController) -> Node2D:
	if tac != null and tac.has_focus_enemies():
		var ft := tac.get_focus_target_node() as Node2D
		if ft != null and is_instance_valid(ft) and bool(ft.get("is_active")):
			return ft
	var env := get_tree().get_first_node_in_group("environment_controller")
	var best: Node2D = null
	var best_score := 1e9
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or ZombieExtendedTraits.is_underground(z):
			continue
		if not ZombieExtendedTraits.is_flying(z) and env != null and env.has_method("get_fog_visibility_at"):
			if float(env.call("get_fog_visibility_at", z.position)) < 0.20:
				continue
		var fly_prio := -220.0 if ZombieExtendedTraits.is_flying(z) else 0.0
		var score := z.position.x + fly_prio - (60.0 if float(z.get("current_armor_health")) > 0.0 else 0.0)
		if score < best_score:
			best_score = score
			best = z
	return best


func _fire_spike(target: Node2D, is_tac_focus: bool, is_bonus: bool = false) -> void:
	if not is_active or projectile_scene == null or target == null or not is_inside_tree():
		return
	var parent_node := get_parent()
	if parent_node == null:
		return
	var sp_pos := anim_sprite.position if anim_sprite != null else Vector2(0.0, 2.0)
	var sp_sc := anim_sprite.scale if anim_sprite != null else Vector2.ONE
	var muzzle := position + sp_pos + Vector2(-15.0, -21.0) * sp_sc
	var launch_dir := Vector2(0.38, -0.92)
	var spike := projectile_scene.instantiate() as ProjectileBase
	spike.position = muzzle
	var dmg := get_effective_stat("attack_damage")
	if is_tac_focus:
		dmg *= BrainTraitService.get_focus_dmg_mult()
	if is_bonus:
		spike.armor_damage_mult = maxf(spike.armor_damage_mult, 1.35)
		if ZombieExtendedTraits.is_flying(target):
			dmg *= 1.35
	spike.damage = dmg
	spike.row = grid_pos.y
	if "wet_bonus_4star" in spike:
		spike.set("wet_bonus_4star", star_level >= 4)
	var t_row := int(target.call("get_row")) if target.has_method("get_row") else grid_pos.y
	spike.set_focus_curve(target, target.position, t_row - grid_pos.y, launch_dir)
	CardInscriptionService.apply_to_projectile(self, spike)
	parent_node.add_child(spike)
	spike.play_muzzle_pop(launch_dir)
	Sfx.play("shoot_pea", 0.10, -5.0)
	FeedbackFX.spawn_muzzle_puff(parent_node, muzzle, launch_dir, Color(1.0, 0.56, 0.42))
	if anim_sprite != null:
		var base_s := 1.06 + float(star_level - 1) * 0.04
		if _shoot_tween != null and _shoot_tween.is_valid():
			_shoot_tween.kill()
		anim_sprite.scale = Vector2(base_s * 1.12, base_s * 0.90)
		_shoot_tween = create_tween()
		_shoot_tween.tween_property(anim_sprite, "scale", Vector2(base_s, base_s), 0.11)
