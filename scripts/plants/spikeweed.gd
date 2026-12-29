extends PlantBase
class_name Spikeweed

## 地刺（地面陷阱）
## 僵尸踩踏时不会停下啃食，而是持续受到穿刺伤害（支持暴击与飘字）


func _ready() -> void:
	super._ready()
	if plant_data != null:
		attack_timer = 0.05


func _setup_visuals() -> void:
	super._setup_visuals()
	z_index = 0
	if shadow_sprite:
		shadow_sprite.visible = false
	if anim_sprite:
		anim_sprite.position = Vector2(0, 22)
	if star_label:
		star_label.position = Vector2(-34, 30)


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
		var is_crit := StatPipeline.roll_crit(WeatherTrinketHelper.get_target_crit_bonus(zombie) + EcoAuraCombatHelper.get_plantern_crit_bonus(self) + MinimalistCombatHelper.get_plant_stack_crit_bonus(self))
		var armor_mult := 1.0
		if star_level >= 3 and float(zombie.get("current_armor_health")) > 0.0:
			armor_mult = 1.75 if star_level >= 4 else 1.40
		var final_dmg := base_dmg * armor_mult * (BrainTraitService.get_crit_dmg_mult(is_crit) + ((EcoAuraCombatHelper.get_carrier_crit_dmg_bonus(self) + MinimalistCombatHelper.get_plant_stack_crit_dmg_bonus(self)) if is_crit else 0.0))
		var zb_r := zombie as ZombieBase
		if zb_r != null and ZombieFrostRoller.consume_spike_on_hit(zb_r, self, final_dmg):
			_spawn_damage_popup(zombie.position + Vector2(0, -40), int(round(final_dmg)), is_crit)
			return
		zombie.take_damage(final_dmg, "trap")
		if is_crit: BrainTraitService.on_crit_hit(self, zombie)
		BrainTraitModifiers.apply_bipolar_blue_slow(zombie)
		if is_instance_valid(zombie) and zombie.is_active:
			if star_level >= 3 and zombie.has_method("apply_slow"):
				zombie.apply_slow(0.35 if star_level >= 4 else 0.25, 2.0 if star_level >= 4 else 1.5, "spike")
			if bool(zombie.get("is_slowed")) or bool(zombie.get("is_stunned")):
				BuildCombatEngine.try_proc_butter(zombie, true, get_parent())
		_spawn_damage_popup(zombie.position + Vector2(0, -40), int(round(final_dmg)), is_crit)

	_hit_flash()
	Sfx.play("spike_stab", 0.10, -4.0)
	attack_timer = get_effective_stat("attack_cooldown")


func _find_overlapping_zombies() -> Array[Node]:
	var list: Array[Node] = []
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("get_row") and not ZombieExtendedTraits.is_flying(zombie) and not ZombiePansidongRappler.is_airborne(zombie) and not ZombieAcrobatTraits.is_on_stilts(zombie):
			if zombie.get_row() == grid_pos.y and absf(zombie.position.x - position.x) <= 56.0:
				list.append(zombie)
	return list


func _spawn_damage_popup(pos: Vector2, dmg_val: int, is_crit: bool) -> void:
	BattleToastHelper.spawn_damage_popup(get_parent(), pos, dmg_val, is_crit, false)
