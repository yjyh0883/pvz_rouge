extends WallNut
class_name TallNut

## 高坚果：超高生命值并阻拦撑杆跳；3阶受击触发反震击退，4阶持续再生回血

var _wave_dmg_acc: float = 0.0
var _tall_regen_timer: float = 3.5


func _setup_visuals() -> void:
	super._setup_visuals()
	if anim_sprite != null:
		anim_sprite.position = Vector2(0, -10)
	if health_bar != null:
		health_bar.position = Vector2(-30, -64)


func _attack_process(delta: float) -> void:
	if star_level < 4 or current_health >= max_effective_health:
		return
	_tall_regen_timer -= delta
	if _tall_regen_timer <= 0.0:
		_tall_regen_timer = 3.5
		current_health = minf(max_effective_health, current_health + max_effective_health * 0.07)
		_update_health_bar()
		_update_damage_appearance()


func take_damage(amount: float, attacker: Node = null) -> void:
	super.take_damage(amount, attacker)
	if health_bar != null:
		health_bar.position = Vector2(-30, -64)
	if star_level < 3 or not is_active:
		return
	if attacker != null and is_instance_valid(attacker) and attacker.is_active:
		var dmg_pct := float(StatPipeline.get_total_stats().get("damage_pct", 0.0))
		var thorn_dmg := (60.0 if star_level >= 4 else 38.0) * (1.0 + dmg_pct) * (imitater_bonus_mult if is_imitater_copy else 1.0)
		attacker.take_damage(thorn_dmg)
		if is_instance_valid(attacker) and attacker.is_active and attacker.has_method("apply_slow"):
			attacker.apply_slow(0.35, 1.4, "wallnut")
	_wave_dmg_acc += amount
	if _wave_dmg_acc >= 600.0:
		_wave_dmg_acc -= 600.0
		_knockback_nearby_zombies()


func _knockback_nearby_zombies() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.is_active and z.has_method("get_row") and z.get_row() == grid_pos.y:
			if z.position.distance_to(position) <= 115.0:
				ZombieCCResistanceService.apply_knockback(z, 18.0, "regular", 1220.0)
	if get_parent():
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.95, 0.78, 0.28, 0.85), 92.0, 0.24)
