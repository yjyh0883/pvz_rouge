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
	attack_timer -= delta
	if attack_timer > 0.0:
		return

	var targets := _find_overlapping_zombies()
	if targets.is_empty():
		attack_timer = 0.08
		return

	var base_dmg := get_effective_stat("attack_damage")
	for zombie in targets:
		var is_crit := StatPipeline.roll_crit(WeatherTrinketHelper.get_target_crit_bonus(zombie))
		var armor_mult := 1.10 if float(zombie.get("current_armor_health")) <= 0.0 else 1.0
		if star_level >= 3 and float(zombie.get("current_armor_health")) > 0.0:
			armor_mult = 1.75 if star_level >= 4 else 1.40
		var final_dmg := base_dmg * armor_mult * BrainTraitService.get_crit_dmg_mult(is_crit)
		zombie.take_damage(final_dmg, "trap")
		if is_crit: BrainTraitService.on_crit_hit(self, zombie)
		if is_instance_valid(zombie) and zombie.is_active:
			if star_level >= 3 and zombie.has_method("apply_slow"):
				zombie.apply_slow(0.35 if star_level >= 4 else 0.25, 2.0 if star_level >= 4 else 1.5)
			if bool(zombie.get("is_slowed")) or bool(zombie.get("is_stunned")):
				BuildCombatEngine.try_proc_butter(zombie, true, get_parent())
		_spawn_damage_popup(zombie.position + Vector2(0, -40), int(round(final_dmg)), is_crit)

	_hit_flash()
	Sfx.play("spike_stab", 0.10, -4.0)
	attack_timer = get_effective_stat("attack_cooldown")


func _find_overlapping_zombies() -> Array[Node]:
	var list: Array[Node] = []
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("get_row"):
			if zombie.get_row() == grid_pos.y and absf(zombie.position.x - position.x) <= 56.0:
				list.append(zombie)
	return list


func _spawn_damage_popup(pos: Vector2, dmg_val: int, is_crit: bool) -> void:
	var p := get_parent()
	if p == null:
		return
	var lbl := Label.new()
	lbl.position = pos + Vector2(randf_range(-8, 8), 0)
	lbl.text = "%d!" % dmg_val if is_crit else str(dmg_val)
	lbl.add_theme_font_size_override("font_size", 18 if is_crit else 13)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.22) if is_crit else Color(0.95, 0.88, 0.72))
	lbl.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.02))
	lbl.add_theme_constant_override("outline_size", 3)
	p.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 22.0, 0.36)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.36)
	tw.chain().tween_callback(lbl.queue_free)
