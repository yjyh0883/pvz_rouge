extends Spikeweed
class_name Spikerock

## 地刺王（紫卡进化）：20×2 双段重刺（约 47 DPS），9 层耐久硬抗冰车/投篮车/巨人重击

const MAX_CHARGES: int = 9

var charges: int = MAX_CHARGES


func _ready() -> void:
	super._ready()
	charges = MAX_CHARGES


func consume_heavy_hit(amount: int = 1) -> bool:
	charges = maxi(0, charges - maxi(1, amount))
	current_health = maxf(0.0, max_effective_health * (float(charges) / float(MAX_CHARGES)))
	_sync_charge_visual()
	_update_health_bar()
	if charges <= 0:
		die()
		return true
	return false


func take_damage(amount: float, source_zombie: Node = null) -> void:
	if not is_active:
		return
	var is_heavy: bool = source_zombie != null and is_instance_valid(source_zombie) and (bool(source_zombie.get("is_boss")) or amount >= max_effective_health * 0.18)
	if is_heavy:
		consume_heavy_hit(1)
		return
	super.take_damage(amount, source_zombie)
	if is_active:
		charges = clampi(int(ceilf((current_health / maxf(1.0, max_effective_health)) * float(MAX_CHARGES))), 1, MAX_CHARGES)
		_sync_charge_visual()


func _sync_charge_visual() -> void:
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return
	var want: String = "cracked2" if charges <= 3 else ("cracked1" if charges <= 6 else "idle")
	if anim_sprite.sprite_frames.has_animation(want) and anim_sprite.animation != want:
		anim_sprite.play(want)


func _attack_process(delta: float) -> void:
	if eco_status == "submerged":
		return
	var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	attack_timer -= delta * (tac.get_plant_speed_mult() if tac != null else 1.0)
	if attack_timer > 0.0:
		return
	var targets := _find_overlapping_zombies()
	if targets.is_empty():
		attack_timer = 0.08
		return
	var base_dmg := get_effective_stat("attack_damage")
	for zombie in targets:
		for _hit_i in range(2):
			if not is_instance_valid(zombie) or not zombie.is_active:
				break
			var is_crit := StatPipeline.roll_crit(WeatherTrinketHelper.get_target_crit_bonus(zombie) + EcoAuraCombatHelper.get_plantern_crit_bonus(self) + MinimalistCombatHelper.get_plant_stack_crit_bonus(self))
			var armor_mult := 1.0
			if star_level >= 3 and float(zombie.get("current_armor_health")) > 0.0:
				armor_mult = 1.65 if star_level >= 4 else 1.35
			var final_dmg := base_dmg * armor_mult * (BrainTraitService.get_crit_dmg_mult(is_crit) + ((EcoAuraCombatHelper.get_carrier_crit_dmg_bonus(self) + MinimalistCombatHelper.get_plant_stack_crit_dmg_bonus(self)) if is_crit else 0.0))
			var zb_r := zombie as ZombieBase
			if zb_r != null and ZombieFrostRoller.consume_spike_on_hit(zb_r, self, final_dmg):
				_spawn_damage_popup(zombie.position + Vector2(0, -40), int(round(final_dmg)), is_crit)
				return
			zombie.take_damage(final_dmg, "trap")
			if is_crit: BrainTraitService.on_crit_hit(self, zombie)
			BrainTraitModifiers.apply_bipolar_blue_slow(zombie)
			if is_instance_valid(zombie) and zombie.is_active and star_level >= 3 and zombie.has_method("apply_slow"):
				zombie.apply_slow(0.35 if star_level >= 4 else 0.25, 2.0 if star_level >= 4 else 1.5, "spike")
			_spawn_damage_popup(zombie.position + Vector2(0, -40), int(round(final_dmg)), is_crit)
	_hit_flash()
	Sfx.play("spike_stab", 0.10, -3.0)
	attack_timer = get_effective_stat("attack_cooldown")
