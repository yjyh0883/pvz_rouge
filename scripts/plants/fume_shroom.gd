extends Peashooter
class_name FumeShroom

## 大喷菇：穿透并绕过铁栅门护甲，3阶附带减速，4阶额外破甲增伤


func _get_effective_range() -> float:
	var max_r: float = plant_data.attack_range if plant_data != null else 420.0
	if star_level >= 4:
		max_r *= 1.35
	elif star_level >= 3:
		max_r *= 1.25
	return max_r * WeatherAdaptability.get_range_mult(self)


func _shoot() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var parent_node := get_parent()
	if parent_node == null:
		return
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		if not anim_sprite.animation_finished.is_connected(_on_attack_anim_done):
			anim_sprite.animation_finished.connect(_on_attack_anim_done, CONNECT_ONE_SHOT)
	Sfx.play("fume_shoot", 0.08, -4.0)

	var dmg := get_effective_stat("attack_damage")
	var eff_range := _get_effective_range()
	var tac := _get_tactical()
	var use_focus := tac != null and tac.has_focus_enemies() and _is_focus_in_range(tac)
	var muzzle := get_muzzle_world_pos(0)
	var aim_dir := Vector2.RIGHT
	var proj := projectile_scene.instantiate() as ProjectileBase
	proj.position = muzzle
	proj.damage = dmg * (BrainTraitService.get_focus_dmg_mult() if use_focus else 1.0)
	proj.row = grid_pos.y
	proj.pierce_remaining = 99
	proj.pierce_damage_mult = 1.0
	proj.damage_type_override = "fume"
	proj.max_travel = eff_range + 35.0
	if star_level >= 3:
		proj.slow_effect = 0.30 if star_level >= 4 else 0.20
		proj.slow_duration = 2.2 if star_level >= 4 else 1.8
	if star_level >= 4:
		proj.armor_damage_mult = 1.45
	if use_focus:
		proj.modulate = Color(1.28, 0.92, 1.08, 1.0)
	CardInscriptionService.apply_to_projectile(self, proj)
	parent_node.add_child(proj)
	proj.play_muzzle_pop(aim_dir)
	_play_shoot_mouth_fx(muzzle, aim_dir, true, use_focus)


func _on_attack_anim_done() -> void:
	if is_instance_valid(self) and anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
		anim_sprite.play("idle")
