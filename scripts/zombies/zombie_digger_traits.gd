extends RefCounted
class_name ZombieDiggerTraits




static func on_spawn(zb: ZombieBase) -> void :
	zb.trait_state["digger_phase"] = "tunnel"
	zb.trait_state["has_pickaxe"] = true
	zb.trait_state["dizzy_timer"] = 0.0
	zb.speed_factors.set_factor("digger", 1.45)
	Sfx.play("digger_zombie", 0.06, -4.0)
	if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("dig"):
		zb.anim_sprite.play("dig")


static func is_underground(zb: Node) -> bool:
	if zb == null:
		return false
	var st: Variant = zb.get("trait_state")
	return st is Dictionary and str((st as Dictionary).get("digger_phase", "")) == "tunnel"


static func _nopick_suffix(zb: ZombieBase) -> String:
	return "_nopick" if not bool(zb.trait_state.get("has_pickaxe", true)) else ""


static func _play_digger_anim(zb: ZombieBase, base: String) -> void :
	if zb.anim_sprite == null or zb.anim_sprite.sprite_frames == null:
		return
	var target: = base + _nopick_suffix(zb)
	if not zb.anim_sprite.sprite_frames.has_animation(target):
		target = base
	zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, target))


static func get_walk_anim(zb: ZombieBase) -> String:
	var ph: = str(zb.trait_state.get("digger_phase", "tunnel"))
	var suf: = _nopick_suffix(zb)
	if ph == "tunnel":
		return "dig"
	if ph == "dizzy":
		return "dizzy" + suf
	return "walk" + suf


static func get_eat_anim(zb: ZombieBase) -> String:
	return "eat" + _nopick_suffix(zb)


static func _apply_facing(zb: ZombieBase, face_right: bool) -> void :
	if zb.anim_sprite == null:
		return
	zb.anim_sprite.flip_h = face_right
	zb.anim_sprite.position.x = - zb._base_sprite_pos.x if face_right else zb._base_sprite_pos.x


static func begin_emerge(zb: ZombieBase, early: bool) -> void :
	zb.trait_state["digger_phase"] = "emerge"
	zb.trait_state["emerge_timer"] = 0.45
	zb.trait_state["early_emerge"] = early
	zb.trait_state["has_pickaxe"] = false
	zb.modulate.a = 1.0
	Sfx.play("dirt_rise", 0.06, -2.0)
	if IZombieMode.is_active(): IZombieCombatHooks.on_digger_emerge(zb)
	if zb.anim_sprite != null:
		zb.anim_sprite.position.y = zb._base_sprite_pos.y
		_apply_facing(zb, not early)
		_play_digger_anim(zb, "emerge")


static func process_digger(zb: ZombieBase, delta: float) -> bool:
	var ph: = str(zb.trait_state.get("digger_phase", "tunnel"))
	if ph == "tunnel":
		if zb.anim_sprite != null:
			zb.anim_sprite.position.y = zb._base_sprite_pos.y + 18.0
		zb.modulate.a = 0.72
		zb.position.x -= zb.speed * zb.speed_factors.get_product() * delta
		_check_underground_traps(zb, delta)
		if zb.is_active and zb.position.x <= GridManager.GRID_START_X + 28.0:
			begin_emerge(zb, false)
		return true
	if ph == "emerge":
		var et: = float(zb.trait_state.get("emerge_timer", 0.0)) - delta
		zb.trait_state["emerge_timer"] = et
		var face_r: = not bool(zb.trait_state.get("early_emerge", false))
		_apply_facing(zb, face_r)
		if et <= 0.0:
			zb.trait_state["digger_phase"] = "dizzy"
			zb.trait_state["dizzy_timer"] = 1.5
			zb.modulate.a = 1.0
			if zb.anim_sprite != null:
				zb.anim_sprite.position.y = zb._base_sprite_pos.y
				_apply_facing(zb, face_r)
				_play_digger_anim(zb, "dizzy")
		return true
	if ph == "dizzy":
		var face_r: = not bool(zb.trait_state.get("early_emerge", false))
		_apply_facing(zb, face_r)
		var dt: = float(zb.trait_state.get("dizzy_timer", 0.0)) - delta
		zb.trait_state["dizzy_timer"] = dt
		if dt <= 0.0:
			if bool(zb.trait_state.get("early_emerge", false)):
				zb.trait_state["digger_phase"] = "surface_left"
				zb.speed_factors.clear_factor("digger")
				_apply_facing(zb, false)
			else:
				zb.trait_state["digger_phase"] = "reverse_walk"
				zb.speed_factors.set_factor("digger", 0.25)
				_apply_facing(zb, true)
			_play_digger_anim(zb, "walk")
		return true
	if ph == "reverse_walk":
		_apply_facing(zb, true)
		_process_reverse_walk(zb, delta)
		return true
	return false


static func _check_underground_traps(zb: ZombieBase, delta: float) -> void :
	var grid: = zb._get_grid_manager()
	if grid == null:
		return
	var col: = clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var cell: = grid.get_cell(zb.row, col)
	if cell == null or not cell.is_occupied or not is_instance_valid(cell.current_plant):
		return
	var p: = cell.current_plant as Node2D
	var pd: PlantData = p.get("plant_data") as PlantData
	if pd == null or absf(p.position.x - zb.position.x) > 44.0:
		return
	if pd.plant_id == "potato_mine" and bool(p.get("is_armed")):
		p.call("_detonate")
	elif pd.plant_id == "spikeweed":
		zb.take_damage(32.0 * delta, "spike")


static func _process_reverse_walk(zb: ZombieBase, delta: float) -> void :
	var t_obj: = instance_from_id(int(zb.trait_state.get("rev_target_id", 0)))
	if t_obj != null and is_instance_valid(t_obj) and bool(t_obj.get("is_active")) and zb.position.distance_to((t_obj as Node2D).position) <= 72.0:
		zb.attack_timer -= delta * IZombiePotionCombat.bite_speed(zb)
		if zb.attack_timer <= 0.0:
			zb.attack_timer = ZombieTraits.get_bite_cooldown(zb)
			Sfx.play("zombie_chomp", 0.12, -3.0)
			IZombiePotionCombat.bite_plant(zb, t_obj, zb.zombie_data.attack_damage * zb.custom_dmg_mult * BrainTraitService.get_zombie_bite_mult())
		return
	if zb.anim_sprite != null and zb.anim_sprite.animation != ZombieDamageVisuals.get_anim_name(zb, "walk" + _nopick_suffix(zb)):
		_play_digger_anim(zb, "walk")
	zb.position.x += zb.speed * zb.speed_factors.get_product() * delta
	if zb.position.x > 1220.0:
		zb.is_active = false
		ZombieSiegeTraits.emit_zombie_died(zb)
		zb.queue_free()
		return
	var grid: = zb._get_grid_manager()
	if grid != null:
		var col: = int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x)
		var plant: = grid.get_bite_target_at(zb.row, col)
		if plant != null and is_instance_valid(plant) and bool(plant.get("is_active")):
			var pd: = plant.get("plant_data") as PlantData
			if (pd == null or pd.plant_type != "trap") and zb.position.distance_to((plant as Node2D).position) < 50.0:
				zb.trait_state["rev_target_id"] = plant.get_instance_id()
				IZombiePotionCombat.reveal(zb)
				zb.attack_timer = ZombieTraits.get_bite_cooldown(zb)
				_play_digger_anim(zb, "eat")
