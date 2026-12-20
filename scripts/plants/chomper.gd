extends PlantBase
class_name Chomper

## 大嘴花：吞噬普通僵尸并消化；对首领/冰车改为咬伤定身；3/4阶大幅缩冷并消化回血产阳

var is_chewing: bool = false
var chew_timer: float = 0.0


func take_damage(amount: float, attacker: Node = null) -> void:
	super.take_damage(amount * 0.65 if is_chewing else amount, attacker)


func _attack_process(delta: float) -> void:
	var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0)
	if is_chewing:
		chew_timer -= eff_delta
		if chew_timer <= 0.0:
			_finish_chewing()
		return

	var target := _find_closest_target()
	if target != null:
		_chomp(target)


func _find_closest_target() -> Node2D:
	var best: Node2D = null
	var best_x := 99999.0
	var max_r := plant_data.attack_range if plant_data != null else 135.0
	for z_v in get_tree().get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or ZombieExtendedTraits.is_flying(z) or ZombieExtendedTraits.is_underground(z):
			continue
		if z.has_method("get_row") and int(z.call("get_row")) == grid_pos.y:
			if z.position.x >= position.x - 18.0 and z.position.x <= position.x + max_r:
				if z.position.x < best_x:
					best_x = z.position.x
					best = z
	return best


func _chomp(target: Node2D) -> void:
	Sfx.play("chomper_bite", 0.06, 0.0)
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
	var base_cd := get_effective_stat("attack_cooldown")
	var cd_scale := 0.50 if star_level >= 4 else (0.65 if star_level >= 3 else 1.0)
	var zd: ZombieData = target.get("zombie_data") as ZombieData
	var is_huge := bool(target.get("is_boss")) or (zd != null and zd.trait_id in ["ice_crusher", "gargantuar_smash", "catapult_siege"])
	if is_huge:
		var bite_dmg := get_effective_stat("attack_damage")
		target.call("take_damage", bite_dmg, "normal")
		if is_instance_valid(target) and bool(target.get("is_active")) and target.has_method("apply_stun"):
			target.call("apply_stun", 1.2, "chomp")
		chew_timer = 3.8 * cd_scale
	else:
		target.set("current_armor_health", 0.0)
		target.call("take_damage", float(target.get("current_health")) + 9999.0, "normal")
		if get_parent():
			FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -42), "一口吞!", Color(0.86, 0.56, 1.0), 15)
		chew_timer = maxf(2.5, minf(9.0, base_cd) * cd_scale)
		if star_level >= 4:
			_bite_splash(target)

	is_chewing = true
	var tw := create_tween()
	tw.tween_interval(0.45)
	tw.tween_callback(func() -> void:
		if is_instance_valid(self) and is_chewing and anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("digest"):
			anim_sprite.play("digest")
	)


func _bite_splash(primary: Node2D) -> void:
	var dmg := get_effective_stat("attack_damage") * 0.9
	for z_v in get_tree().get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z != null and is_instance_valid(z) and z != primary and bool(z.get("is_active")):
			if z.position.distance_to(position) <= 95.0:
				z.call("take_damage", dmg, "normal")


func _finish_chewing() -> void:
	is_chewing = false
	Sfx.play("chomper_gulp", 0.05, -2.0)
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
		anim_sprite.play("idle")
	if star_level >= 3:
		var heal_pct := 0.45 if star_level >= 4 else 0.30
		current_health = minf(max_effective_health, current_health + max_effective_health * heal_pct)
		refresh_damage_visuals()
		_update_health_bar()
		var sun_gain := 35 if star_level >= 4 else 25
		if not IZombieMode.is_active():
			EventBus.sun_collected.emit(sun_gain)
			if get_parent():
				FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -36), "+%d☀" % sun_gain, Color(1.0, 0.92, 0.35), 14)
