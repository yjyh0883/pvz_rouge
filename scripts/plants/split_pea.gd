extends Peashooter
class_name SplitPea

## 裂荚射手：前方单发、后方双发豌豆（后射沿屋顶坡面同步 Y，不获得防空判定）

var _back_timer: float = 0.2


func _has_zombie_behind() -> bool:
	for zv in ZombieSpatialCache.get_in_row(get_tree(), grid_pos.y):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if IZombiePotionCombat.is_cloaked(z) or ZombieExtendedTraits.is_underground(z) or ZombieExtendedTraits.is_flying(z):
			continue
		if z.position.x < position.x:
			return true
	return false


func _attack_process(delta: float) -> void:
	super._attack_process(delta)
	var tac := _get_tactical()
	var eff_delta: float = delta * (tac.get_plant_speed_mult() if tac != null else 1.0)
	if not _has_zombie_behind():
		_back_timer = minf(_back_timer, 0.2)
		return
	_back_timer -= eff_delta
	if _back_timer <= 0.0:
		_fire_back_shot()
		var tw := create_tween()
		tw.tween_interval(0.14)
		tw.tween_callback(_fire_back_shot)
		if star_level >= 3:
			var tw2 := create_tween()
			tw2.tween_interval(0.28)
			tw2.tween_callback(_fire_back_shot)
		_back_timer = get_effective_stat("attack_cooldown")


func _fire_back_shot() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var parent_node := get_parent()
	if parent_node == null:
		return
	var pea := projectile_scene.instantiate() as ProjectileBase
	var muzzle: Vector2 = position + Vector2(-28.0, -10.0)
	pea.position = muzzle
	pea.damage = get_effective_stat("attack_damage")
	pea.row = grid_pos.y
	pea.custom_dir = Vector2.LEFT
	pea.set_meta("no_anti_air", true)
	pea.set_meta("source_plant_id", get_instance_id())
	CardInscriptionService.apply_to_projectile(self, pea)
	parent_node.add_child(pea)
	pea.play_muzzle_pop(Vector2.LEFT)
	Sfx.play("shoot_pea", 0.12, -7.0)
