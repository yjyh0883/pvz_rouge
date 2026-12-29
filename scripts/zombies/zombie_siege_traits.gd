extends RefCounted
class_name ZombieSiegeTraits





static func emit_zombie_died(zb: Node) -> void :
	var tree: = zb.get_tree() if zb != null else null
	var eb: = tree.root.get_node_or_null("EventBus") if tree != null else null
	if eb != null:
		eb.zombie_died.emit(zb)


static func _get_data_registry(zb: Node) -> Node:
	var tree: = zb.get_tree() if zb != null else null
	return tree.root.get_node_or_null("DataRegistry") if tree != null else null


static func on_spawn(zb: ZombieBase, tr: String) -> void :
	if tr == "gargantuar_smash":
		zb.trait_state["imp_thrown"] = false
		zb.trait_state["throwing"] = false
		zb.trait_state["smashing"] = false
		Sfx.play("heavy_groan", 0.06, -2.0)
	elif tr == "digger_tunnel":
		ZombieDiggerTraits.on_spawn(zb)
	elif tr == "catapult_siege":
		zb.trait_state["ammo"] = 20
		zb.trait_state["shoot_cd"] = 2.0
		zb.trait_state["shooting"] = false


static func get_walk_anim(zb: ZombieBase, tr: String) -> String:
	if tr == "gargantuar_smash" and bool(zb.trait_state.get("imp_thrown", false)):
		return "walk_alt"
	if tr == "digger_tunnel":
		return ZombieDiggerTraits.get_walk_anim(zb)
	return "walk"


static func on_damaged(zb: ZombieBase, tr: String, _dmg_type: String) -> void :
	if tr != "gargantuar_smash" or bool(zb.trait_state.get("imp_thrown", false)):
		return
	var max_hp: = zb.zombie_data.max_health * zb.custom_hp_mult
	if zb.current_health > 0.0 and zb.current_health <= max_hp * 0.5 and zb.position.x > 420.0:
		zb.trait_state["imp_thrown"] = true
		zb.trait_state["throwing"] = true
		zb.trait_state["throw_timer"] = 0.45
		zb.trait_state["imp_spawned"] = false
		zb.is_eating = false
		if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("throw"):
			zb.anim_sprite.play("throw")


static func on_before_bite(zb: ZombieBase, plant: Node, tr: String) -> Variant:
	if tr == "gargantuar_smash":
		if bool(zb.trait_state.get("smashing", false)) or bool(zb.trait_state.get("throwing", false)):
			return true
		zb.trait_state["smashing"] = true
		zb.trait_state["smash_timer"] = 0.55
		zb.trait_state["smash_hit"] = false
		zb.trait_state["smash_target"] = plant.get_instance_id()
		var aname: = "smash_alt" if bool(zb.trait_state.get("imp_thrown", false)) else "smash"
		if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation(aname):
			zb.anim_sprite.play(aname)
		return true
	if tr == "digger_tunnel" and ZombieDiggerTraits.is_underground(zb):
		return true
	if tr == "catapult_siege":
		var pd: PlantData = plant.get("plant_data") as PlantData
		if pd != null and pd.plant_id == "spikeweed":
			_puncture_catapult(zb, plant)
			return true
		zb.set_meta("_is_melee_crush", true); plant.call("take_damage", HeavyOrdnanceService.cap_defender_crush_damage(plant, 9999.0), zb)
		if is_instance_valid(zb): zb.remove_meta("_is_melee_crush")
		Sfx.play("zomboni_crush", 0.08, -2.0)
		return true
	return null


static func process_state(zb: ZombieBase, delta: float, tr: String) -> Variant:
	if tr == "gargantuar_smash":
		return _process_gargantuar(zb, delta)
	if tr == "digger_tunnel":
		return ZombieDiggerTraits.process_digger(zb, delta)
	if tr == "catapult_siege":
		return _process_catapult(zb, delta)
	return null


static func _process_gargantuar(zb: ZombieBase, delta: float) -> Variant:
	if bool(zb.trait_state.get("throwing", false)):
		var tt: = float(zb.trait_state.get("throw_timer", 0.0)) - delta
		zb.trait_state["throw_timer"] = tt
		if tt <= 0.18 and not bool(zb.trait_state.get("imp_spawned", false)):
			zb.trait_state["imp_spawned"] = true
			_spawn_thrown_imp(zb)
		if tt <= 0.0:
			zb.trait_state["throwing"] = false
			if zb.anim_sprite != null:
				zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, get_walk_anim(zb, "gargantuar_smash")))
		return true
	if bool(zb.trait_state.get("smashing", false)):
		var st: = float(zb.trait_state.get("smash_timer", 0.0)) - delta
		zb.trait_state["smash_timer"] = st
		if st <= 0.16 and not bool(zb.trait_state.get("smash_hit", false)):
			zb.trait_state["smash_hit"] = true
			_execute_smash(zb)
		if st <= 0.0:
			zb.trait_state["smashing"] = false
			if zb.anim_sprite != null:
				zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, get_walk_anim(zb, "gargantuar_smash")))
		return true
	return null


static func _execute_smash(zb: ZombieBase) -> void :
	Sfx.play("gargantuar_thump", 0.06, -1.0)
	var fl_g := zb._get_grid_manager()
	if fl_g != null: FrozenLakeService.on_heavy_impact(fl_g, zb.row, clampi(int((zb.position.x - 24.0 - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1), 65.0)
	if zb.get_parent() != null:
		FeedbackFX.shake_node(zb.get_parent(), 5.0, 0.22)
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(-24, 16), Color(0.85, 0.65, 0.35, 0.8), 64.0, 0.22)
	var target_obj: = instance_from_id(int(zb.trait_state.get("smash_target", 0)))
	if target_obj == null or not is_instance_valid(target_obj) or not bool(target_obj.get("is_active")):
		var grid: = zb._get_grid_manager()
		if grid != null:
			var col: = clampi(int((zb.position.x - 24.0 - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
			target_obj = grid.get_bite_target_at(zb.row, col)
	if target_obj != null and is_instance_valid(target_obj) and bool(target_obj.get("is_active")):
		var pd: PlantData = target_obj.get("plant_data") as PlantData
		var is_titan: = pd != null and pd.plant_id == "giant_wallnut"
		var max_hp: = float(target_obj.get("max_effective_health"))
		var dmg: = maxf(900.0, max_hp * 0.65) if is_titan else maxf(9999.0, (max_hp + 1000.0) * 3.0)
		zb.set_meta("_is_melee_crush", true); target_obj.call("take_damage", HeavyOrdnanceService.cap_defender_crush_damage(target_obj, dmg), zb)
		if is_instance_valid(zb): zb.remove_meta("_is_melee_crush")


static func _spawn_thrown_imp(zb: ZombieBase) -> void :
	var parent: = zb.get_parent()
	var dr: = _get_data_registry(zb)
	var zd: ZombieData = dr.call("get_zombie", "imp") as ZombieData if dr != null else null
	var ps: = load("res://scenes/zombies/imp.tscn") as PackedScene
	if parent == null or zd == null or ps == null:
		return
	var imp: = ps.instantiate() as ZombieBase
	imp.custom_hp_mult = zb.custom_hp_mult * 0.9
	imp.custom_speed_mult = zb.custom_speed_mult
	imp.custom_dmg_mult = zb.custom_dmg_mult
	imp.setup(zd)
	imp.row = zb.row
	var start_p: = zb.position + Vector2(-12.0, -56.0)
	var end_x: = clampf(zb.position.x - 270.0, GridManager.GRID_START_X + 70.0, 920.0)
	var end_p: = Vector2(end_x, zb.position.y)
	imp.position = end_p
	parent.add_child(imp)
	Sfx.play("imp_voice", 0.08, -2.0)
	if imp.anim_sprite != null:
		imp.position = start_p
		var tw: = imp.create_tween()
		tw.tween_method( func(t: float) -> void :
			if is_instance_valid(imp):
				imp.position = start_p.lerp(end_p, t) + Vector2(0.0, - sin(t * PI) * 85.0)
		, 0.0, 1.0, 0.55)
	var sp: = zb.get_tree().get_first_node_in_group("zombie_spawner")
	if sp != null and sp.get("total_spawn_count") != null:
		sp.set("total_spawn_count", int(sp.get("total_spawn_count")) + 1)
		sp.set("spawned_count", int(sp.get("spawned_count")) + 1)
	var eb: = zb.get_tree().root.get_node_or_null("EventBus")
	if eb != null:
		eb.zombie_spawned.emit(imp)


const CATAPULT_SHOOT_DURATION: float = 1.15
const CATAPULT_RELEASE_DELAY: float = 0.64
const CATAPULT_BASKET_OFFSET: Vector2 = Vector2(77.0, -68.0)


static func _process_catapult(zb: ZombieBase, delta: float) -> bool:
	var grid: = zb._get_grid_manager()
	if grid == null:
		return false
	var spike: = _find_row_spikeweed(zb, grid)
	if spike != null:
		_puncture_catapult(zb, spike)
		return true
	var ammo: = int(zb.trait_state.get("ammo", 0))
	if bool(zb.trait_state.get("shooting", false)):
		if not bool(zb.trait_state.get("shoot_fired", false)):
			var rel_t: = float(zb.trait_state.get("shoot_release_t", 0.0)) - delta
			zb.trait_state["shoot_release_t"] = rel_t
			if rel_t <= 0.0:
				zb.trait_state["shoot_fired"] = true
				_fire_catapult_ball(zb, grid)
		var anim_t: = float(zb.trait_state.get("shoot_anim_t", 0.0)) - delta
		zb.trait_state["shoot_anim_t"] = anim_t
		if anim_t <= 0.0:
			zb.trait_state["shooting"] = false
			if zb.anim_sprite != null: zb.anim_sprite.play("eat")
		return true
	var target_info: = _find_leftmost_row_plant(zb.row, grid)
	if ammo <= 0 or target_info.is_empty():
		if zb.anim_sprite != null and zb.anim_sprite.animation != "walk":
			zb.anim_sprite.play("walk")
		return false
	if zb.position.x > 1030.0:
		return false
	if zb.anim_sprite != null and zb.anim_sprite.animation != "eat":
		zb.anim_sprite.play("eat")
	var cd: = float(zb.trait_state.get("shoot_cd", 2.0)) - delta
	zb.trait_state["shoot_cd"] = cd
	if cd <= 0.0:
		zb.trait_state["shoot_cd"] = 4.25 if zb.has_meta("iz_bucket_catapult") else 3.4
		zb.trait_state["ammo"] = ammo - 1
		zb.trait_state["shooting"] = true
		zb.trait_state["shoot_fired"] = false
		zb.trait_state["shoot_release_t"] = CATAPULT_RELEASE_DELAY
		zb.trait_state["shoot_anim_t"] = CATAPULT_SHOOT_DURATION
		zb.trait_state["shoot_target_pos"] = (target_info["node"] as Node2D).position
		zb.trait_state["shoot_target_gp"] = target_info["gp"] as Vector2i
		if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("shoot"):
			zb.anim_sprite.play("shoot")
	return true


static func _fire_catapult_ball(zb: ZombieBase, grid: GridManager) -> void :
	if zb.get_parent() == null:
		return
	var target_info: = _find_leftmost_row_plant(zb.row, grid)
	var dest_pos: Vector2 = zb.trait_state.get("shoot_target_pos", zb.position + Vector2(-280.0, 0.0)) as Vector2
	var dest_gp: Vector2i = zb.trait_state.get("shoot_target_gp", Vector2i(0, zb.row)) as Vector2i
	if not target_info.is_empty():
		dest_pos = (target_info["node"] as Node2D).position
		dest_gp = target_info["gp"] as Vector2i
	var flip_sign: = -1.0 if (zb.anim_sprite != null and zb.anim_sprite.flip_h) else 1.0
	var launch_off: = Vector2(CATAPULT_BASKET_OFFSET.x * flip_sign, CATAPULT_BASKET_OFFSET.y) * zb.scale
	var ball: = ZombieBasketball.new()
	ball.setup(zb.position + launch_off, dest_pos, dest_gp, 75.0 * zb.custom_dmg_mult)
	zb.get_parent().add_child(ball)


static func _find_leftmost_row_plant(row: int, grid: GridManager) -> Dictionary:
	for c in range(GridManager.COLS):
		var target: = grid.get_bite_target_at(row, c)
		if target != null and is_instance_valid(target) and bool(target.get("is_active")):
			var pd: = target.get("plant_data") as PlantData
			if pd == null or pd.plant_type != "trap":
				return {"node": target, "gp": Vector2i(c, row)}
	return {}


static func _find_row_spikeweed(zb: ZombieBase, grid: GridManager) -> Node:
	for p_v in grid.get_plants_in_row(zb.row):
		var p: = p_v as Node2D
		if p != null and is_instance_valid(p) and bool(p.get("is_active")):
			var pd: PlantData = p.get("plant_data") as PlantData
			if pd != null and pd.plant_id == "spikeweed" and absf(p.position.x - zb.position.x) <= 50.0:
				return p
	return null


static func _puncture_catapult(zb: ZombieBase, spike: Node) -> void :
	if not zb.is_active:
		return
	Sfx.play("zomboni_pop", 0.06, 0.0)
	if zb.is_boss:
		spike.call("die")
		var ref_hp: = (zb.zombie_data.max_health * zb.custom_hp_mult) if zb.zombie_data != null else zb.current_health
		zb.take_damage(maxf(280.0, (ref_hp + zb.current_armor_health) * 0.2), "normal")
		return
	if int(spike.get("star_level")) < 3:
		spike.call("die")
	else:
		spike.call("take_damage", float(spike.get("max_effective_health")) * 0.55, zb)
	zb.current_armor_health = 0.0
	zb.set("_last_damage_type", "trap")
	zb.take_damage(zb.current_health + 9999.0, "trap")
