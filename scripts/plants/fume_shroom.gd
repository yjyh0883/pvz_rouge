extends Peashooter
class_name FumeShroom

## 大喷菇：穿透并绕过铁栅门护甲，3阶附带减速，4阶额外破甲增伤；严格在 attack 第 6 帧喷口前伸到位时发烟

const FIRE_FRAME := 6
const FALLBACK_WINDUP_SEC := 0.65

var _attack_pending: bool = false
var _attack_fallback_t: float = 0.0
var _pending_burst: int = 1


func _attack_process(delta: float) -> void:
	var tac := _get_tactical()
	_update_focus_state(tac)
	if _attack_pending:
		_attack_fallback_t -= delta
		var anim_ready := anim_sprite != null and anim_sprite.animation == "attack" and anim_sprite.frame >= FIRE_FRAME
		var anim_done := anim_sprite == null or anim_sprite.animation != "attack"
		if anim_ready or anim_done or _attack_fallback_t <= 0.0:
			_attack_pending = false
			var b := _pending_burst
			_pending_burst = 1
			_fire_fume_wave()
			for i in range(1, b):
				_shoot_delayed_burst(0.14 * float(i))
		return
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	if not _has_zombies_in_row(tac):
		attack_timer = minf(attack_timer, 0.22)
		return
	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		var burst := maxi(1, plant_data.shots_per_burst if plant_data != null else 1)
		if star_level >= 4 and randf() < 0.25: burst += 1
		burst += BuildCombatEngine.roll_extra_shots()
		_begin_fume_attack(burst)
		attack_timer = get_effective_stat("attack_cooldown")


func _begin_fume_attack(burst: int) -> void:
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		var cd := maxf(0.45, get_effective_stat("attack_cooldown"))
		anim_sprite.speed_scale = clampf(1.65 / cd, 1.0, 2.2)
		anim_sprite.frame = 0
		anim_sprite.play("attack")
		if not anim_sprite.animation_finished.is_connected(_on_attack_anim_done):
			anim_sprite.animation_finished.connect(_on_attack_anim_done, CONNECT_ONE_SHOT)
		_attack_pending = true
		_attack_fallback_t = FALLBACK_WINDUP_SEC
		_pending_burst = burst
	else:
		_fire_fume_wave()
		for i in range(1, burst):
			_shoot_delayed_burst(0.14 * float(i))


func _shoot() -> void:
	_fire_fume_wave()


func _get_effective_range() -> float:
	var max_r: float = plant_data.attack_range if plant_data != null else 420.0
	if star_level >= 4:
		max_r *= 1.35
	elif star_level >= 3:
		max_r *= 1.25
	return LawnPotionPlantFx.adjust_effective_range(self, max_r * WeatherAdaptability.get_range_mult(self))


func _fire_fume_wave() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var parent_node := get_parent()
	if parent_node == null:
		return
	Sfx.play("fume_shoot", 0.08, -4.0)

	var dmg := get_effective_stat("attack_damage")
	var eff_range := _get_effective_range()
	var tac := _get_tactical()
	var use_focus := tac != null and tac.has_focus_enemies() and _is_focus_in_range(tac)
	var mouth_global := anim_sprite.to_global(Vector2(53.0, -9.0) + anim_sprite.offset) if is_instance_valid(anim_sprite) else to_global(Vector2(53.0, -7.0))
	var muzzle := (parent_node as Node2D).to_local(mouth_global) if parent_node is Node2D else mouth_global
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
	_play_shoot_mouth_fx(muzzle, aim_dir, false, use_focus)


func _on_attack_anim_done() -> void:
	if not is_instance_valid(self) or anim_sprite == null:
		return
	anim_sprite.speed_scale = 1.0
	if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
		anim_sprite.play("idle")
