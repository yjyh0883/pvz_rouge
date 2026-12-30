extends PlantBase
class_name GloomShroom

## 忧郁蘑菇（曾哥）：由大喷菇升级进化，3×3 全向高频 4~5 段穿透孢子连喷，无视铁门


const FIRE_FRAME := 2
const FALLBACK_WINDUP_SEC := 0.45

var _attack_pending: bool = false
var _attack_fallback_t: float = 0.0


func _ready() -> void:
	super._ready()
	if plant_data != null:
		attack_timer = get_effective_stat("attack_cooldown") * 0.45


func _get_effective_range() -> float:
	var base := plant_data.attack_range if plant_data != null else 175.0
	if star_level >= 3:
		base *= 1.20
	return LawnPotionPlantFx.adjust_effective_range(self, base * WeatherAdaptability.get_range_mult(self))


func _attack_process(delta: float) -> void:
	if _attack_pending:
		_attack_fallback_t -= delta
		var ready_f := anim_sprite != null and anim_sprite.animation == "attack" and anim_sprite.frame >= FIRE_FRAME
		var done_f := anim_sprite == null or anim_sprite.animation != "attack"
		if ready_f or done_f or _attack_fallback_t <= 0.0:
			_attack_pending = false
			_emit_pulse_sequence()
		return
	var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	if _find_targets_in_3x3().is_empty():
		attack_timer = minf(attack_timer, 0.25)
		return
	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		_fire_pulse_burst()
		attack_timer = get_effective_stat("attack_cooldown")


func _find_targets_in_3x3() -> Array[Node2D]:
	var eff_r := _get_effective_range()
	var env := get_tree().get_first_node_in_group("environment_controller")
	var out: Array[Node2D] = []
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or not z.has_method("get_row"):
			continue
		if absi(int(z.call("get_row")) - grid_pos.y) <= 1 and absf(z.position.x - position.x) <= eff_r:
			if WeatherAdaptability.can_plant_detect_zombie(self, z, env):
				out.append(z)
	return out


func _fire_pulse_burst() -> void:
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.frame = 0
		anim_sprite.play("attack")
		if not anim_sprite.animation_finished.is_connected(_on_attack_anim_done):
			anim_sprite.animation_finished.connect(_on_attack_anim_done, CONNECT_ONE_SHOT)
		_attack_pending = true
		_attack_fallback_t = FALLBACK_WINDUP_SEC
	else:
		_emit_pulse_sequence()


func _emit_pulse_sequence() -> void:
	var pulses := 5 if star_level >= 4 else 4
	_pulse_hit(false)
	for i in range(1, pulses):
		var is_last := (i == pulses - 1)
		var tw := create_tween()
		tw.tween_interval(0.13 * float(i))
		tw.tween_callback(func() -> void:
			if is_active and is_inside_tree(): _pulse_hit(is_last)
		)


func _pulse_hit(is_final: bool = true) -> void:
	var targets := _find_targets_in_3x3()
	if targets.is_empty():
		return
	var base_dmg := get_effective_stat("attack_damage")
	var eff_r := _get_effective_range()
	Sfx.play("fume_shoot", 0.10, -5.0)
	if get_parent() != null:
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.68, 0.32, 0.96, 0.72), eff_r * 0.85, 0.20)
	for z in targets:
		if not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		var is_crit := StatPipeline.roll_crit(WeatherTrinketHelper.get_target_crit_bonus(z) + EcoAuraCombatHelper.get_plantern_crit_bonus(self) + MinimalistCombatHelper.get_plant_stack_crit_bonus(self))
		var dmg := base_dmg * (BrainTraitService.get_crit_dmg_mult(is_crit) + ((EcoAuraCombatHelper.get_carrier_crit_dmg_bonus(self) + MinimalistCombatHelper.get_plant_stack_crit_dmg_bonus(self)) if is_crit else 0.0))
		if star_level >= 3 and float(z.get("current_armor_health")) > 0.0:
			dmg *= 1.20
		if star_level >= 4:
			var zd := z.get("zombie_data") as ZombieData
			var max_hp := (zd.max_health if zd != null else 100.0) * float(z.get("custom_hp_mult"))
			if max_hp > 0.0 and float(z.get("current_health")) <= max_hp * 0.35:
				dmg *= 1.30
		z.call("take_damage", dmg, "fume")
		if is_crit:
			BrainTraitService.on_crit_hit(self, z)
		BrainTraitModifiers.apply_bipolar_blue_slow(z)
		if star_level >= 3 and is_instance_valid(z) and bool(z.get("is_active")) and z.has_method("apply_slow"):
			z.call("apply_slow", 0.25, 1.6, "fume")
		if is_final:
			BuildCombatEngine.try_spore_execute(z, get_parent())


func _on_attack_anim_done() -> void:
	if is_instance_valid(self) and anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
		anim_sprite.play("idle")
