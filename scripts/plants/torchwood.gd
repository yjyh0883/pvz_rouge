extends PlantBase
class_name Torchwood

## 火炬树桩：点燃经过的豌豆为溅射火球；被啃或阵亡时反灼周围僵尸


func _ready() -> void:
	super._ready()
	FlameFXHelper.attach_torchwood_flame(self, star_level)


func _attack_process(_delta: float) -> void:
	for p_v in get_tree().get_nodes_in_group("projectiles"):
		var proj := p_v as ProjectileBase
		if proj == null or not is_instance_valid(proj) or proj.is_queued_for_deletion() or bool(proj.get_meta("torch_handled", false)) or bool(proj.get_meta("element_scorched", false)):
			continue
		if proj.is_focused or proj.is_lobbed or proj.custom_dir != Vector2.ZERO:
			if proj.position.distance_to(position) > 42.0:
				continue
		elif proj.row != grid_pos.y or absf(proj.position.x - position.x) > 28.0:
			continue
		if proj is IcePea:
			proj.set_meta("torch_handled", true)
			_handle_ice_pea(proj)
		elif proj is Pea:
			proj.set_meta("torch_handled", true)
			_ignite_pea(proj)
		else:
			ElementStatusHelper.ignite_other(proj, WeatherAdaptability.get_torch_fire_mult(self))


func _ignite_pea(proj: ProjectileBase) -> void:
	var mult := (2.50 if star_level >= 4 else (2.25 if star_level >= 3 else 2.00)) * WeatherAdaptability.get_torch_fire_mult(self)
	proj.damage *= mult
	proj.damage_type_override = "burn"
	proj.set_meta("is_fire_pea", true)
	proj.splash_radius = maxf(proj.splash_radius, 78.0 if star_level >= 3 else 68.0)
	proj.splash_damage_ratio = maxf(proj.splash_damage_ratio, 0.50 if star_level >= 4 else (0.42 if star_level >= 3 else 0.33))
	var sp := proj.get_node_or_null("Sprite2D") as Sprite2D
	if sp != null:
		var ftex := VisualAssets.get_texture("res://assets/effects/fireball.png")
		if ftex != null:
			sp.texture = ftex
			sp.scale = Vector2(1.15, 1.15)
	FlameFXHelper.attach_fireball_trail(proj, star_level)
	if get_parent():
		FeedbackFX.spawn_hit_spark(get_parent(), proj.position, Color(1.0, 0.52, 0.16))
	Sfx.play("fire_ignite", 0.08, -4.0)
	EndingBattleFX.burn_webs_in_row_ahead(self, grid_pos)


func _handle_ice_pea(proj: ProjectileBase) -> void:
	if star_level >= 4:
		proj.damage *= 1.35
		proj.splash_radius = maxf(proj.splash_radius, 64.0)
		proj.splash_damage_ratio = maxf(proj.splash_damage_ratio, 0.35)
		proj.modulate = Color(0.85, 0.96, 1.25, 1.0)
		return
	ElementStatusHelper.steam(proj)
	if get_parent() != null:
		FlameFXHelper.spawn_steam_burst(get_parent(), proj.position, 46.0)


func take_damage(amount: float, attacker: Node = null) -> void:
	super.take_damage(amount, attacker)
	if is_active and attacker != null and is_instance_valid(attacker) and bool(attacker.get("is_active")):
		var burn := 65.0 if star_level >= 4 else (42.0 if star_level >= 3 else 22.0)
		attacker.call("take_damage", burn, "burn")


func die() -> void:
	if is_active and is_inside_tree():
		var fl_g := _get_grid_manager()
		if fl_g != null: FrozenLakeService.on_area_flame(fl_g, grid_pos.y, grid_pos.x, 1, 45.0)
		var burst_dmg := 120.0 * float(star_level)
		for z_v in get_tree().get_nodes_in_group("zombies"):
			var z := z_v as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(position) <= 125.0:
				z.call("take_damage", burst_dmg, "burn")
		if get_parent():
			FeedbackFX.spawn_ring_burst(get_parent(), position, Color(1.0, 0.45, 0.14, 0.92), 115.0, 0.30)
	super.die()
