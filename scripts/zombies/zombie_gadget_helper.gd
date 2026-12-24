extends RefCounted
class_name ZombieGadgetHelper




static func start_vault(zb: ZombieBase, end_x: float, dur: float, arc: float, anim: String, sfx: String, mark_vaulted: bool = true) -> void :
	if mark_vaulted:
		zb.trait_state["vaulted"] = true
	zb.trait_state["vaulting"] = true
	zb.trait_state["vault_timer"] = dur
	zb.trait_state["vault_dur"] = dur
	zb.trait_state["vault_arc"] = arc
	zb.trait_state["vault_start_x"] = zb.position.x
	zb.trait_state["vault_end_x"] = maxf(80.0, end_x)
	if anim != "" and zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation(anim):
		zb.anim_sprite.play(anim)
	if sfx != "":
		Sfx.play(sfx, 0.06, -2.0)


static func is_defensive_ladder_target(pd: PlantData) -> bool:
	if pd == null or pd.plant_type == "trap" or pd.plant_id == "giant_wallnut":
		return false
	return ("defender" in pd.tags) and ("hardy" in pd.tags)


static func is_cell_ladder_valid(cell: Cell) -> bool:
	if cell == null or not bool(cell.get_meta("has_ladder", false)):
		return false
	var pid: = int(cell.get_meta("ladder_plant_id", 0))
	if pid == 0:
		var fallback_ok: = cell.is_occupied or cell.has_shell()
		if not fallback_ok:
			cell.set_meta("has_ladder", false)
		return fallback_ok
	var obj: = instance_from_id(pid)
	if obj == null or not is_instance_valid(obj) or not bool(obj.get("is_active")):
		cell.set_meta("has_ladder", false)
		cell.remove_meta("ladder_plant_id")
		return false
	return true


static func place_ladder_on_cell(zb: ZombieBase, plant: Node) -> void :
	if plant == null or not is_instance_valid(plant):
		return
	var pd_chk: = plant.get("plant_data") as PlantData
	if pd_chk != null and pd_chk.plant_id == "explode_o_nut" and plant.has_method("detonate_on_ladder"):
		plant.call("detonate_on_ladder", zb)
		return
	var cell: = get_plant_cell(zb, plant)
	var plant_id_num: = plant.get_instance_id()
	if cell != null:
		cell.set_meta("has_ladder", true)
		cell.set_meta("ladder_plant_id", plant_id_num)
		if not plant.is_connected("tree_exiting", _on_laddered_plant_exiting):
			plant.tree_exiting.connect(_on_laddered_plant_exiting.bind(cell, plant_id_num), CONNECT_ONE_SHOT)
	if plant.get_node_or_null("LadderOverlay") == null:
		var sp: = Sprite2D.new()
		sp.name = "LadderOverlay"
		var p: = "res://assets/zombies/parts/ladder_prop.png"
		if ResourceLoader.exists(p):
			sp.texture = VisualAssets.get_texture(p)
		var pd: = plant.get("plant_data") as PlantData
		var pid: = pd.plant_id if pd != null else ""
		if pid == "tall_nut":
			sp.position = Vector2(22.0, -12.0)
			sp.scale = Vector2(0.84, 0.9)
		elif pid == "pumpkin":
			sp.position = Vector2(20.0, 10.0)
			sp.scale = Vector2(0.66, 0.56)
		else:
			sp.position = Vector2(18.0, 2.0)
			sp.scale = Vector2(0.68, 0.68)
		sp.z_index = 3
		plant.add_child(sp)
	zb.current_armor_health = 0.0
	zb.armor_broken = true
	zb.trait_state["ladder_placed"] = true
	zb.speed = 21.0 * zb.custom_speed_mult
	zb.trait_state["place_ladder_t"] = 0.36
	Sfx.play("ladder_zombie", 0.06, -2.0)
	if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("place_ladder"):
		zb.anim_sprite.play("place_ladder")
	start_vault(zb, (plant as Node2D).position.x - 54.0, 0.42, 30.0, "", "")


static func _on_laddered_plant_exiting(cell: Cell, plant_id_num: int) -> void :
	if cell == null or not is_instance_valid(cell):
		return
	if int(cell.get_meta("ladder_plant_id", 0)) == plant_id_num:
		cell.set_meta("has_ladder", false)
		cell.remove_meta("ladder_plant_id")


static func get_plant_cell(zb: ZombieBase, plant: Node) -> Cell:
	var grid: = zb._get_grid_manager()
	if grid == null or plant == null or plant.get("grid_pos") == null:
		return null
	var gp: = plant.get("grid_pos") as Vector2i
	return grid.get_cell(gp.y, gp.x)


static func attach_sled_sprite(zb: ZombieBase) -> void :
	if zb.get_node_or_null("SledSprite") != null:
		return
	var p: = "res://assets/zombies/parts/bobsled_sled1.png"
	if not ResourceLoader.exists(p):
		return
	var sp: = Sprite2D.new()
	sp.name = "SledSprite"
	sp.texture = VisualAssets.get_texture(p)
	sp.position = Vector2(-12.0, 22.0)
	sp.scale = Vector2(0.4, 0.4)
	sp.z_index = 1
	zb.add_child(sp)


static func remove_sled_sprite(zb: ZombieBase) -> void :
	if zb == null:
		return
	var sp: = zb.get_node_or_null("SledSprite") as Sprite2D
	if sp != null:
		sp.visible = false
		zb.remove_child(sp)
		sp.queue_free()


static func sync_bobsled_sled(zb: ZombieBase) -> void :
	var on_ice: = is_on_ice(zb)
	if on_ice:
		zb.trait_state["bobsled_saw_ice"] = true
	var sled_broken: = zb.current_armor_health <= 0.0 or zb.armor_broken
	if not sled_broken and bool(zb.trait_state.get("bobsled_saw_ice", false)) and not on_ice:
		zb.current_armor_health = 0.0
		zb.armor_broken = true
		sled_broken = true
		zb.speed = 21.0 * zb.custom_speed_mult
		if not zb.is_hidden_in_fog():
			ZombieDeathFX.spawn_armor_pop(zb.get_parent(), zb.position, "bobsled", zb._get_base_tint(), zb.scale)
	if sled_broken:
		zb.speed_factors.set_factor("bobsled_ice", 1.0)
		remove_sled_sprite(zb)
		if zb.anim_sprite != null and zb.anim_sprite.animation == "walk":
			ZombieDamageVisuals.play_preserve_progress(zb.anim_sprite, ZombieDamageVisuals.get_anim_name(zb, "eat" if zb.is_eating else "walk_alt"))
		return
	zb.speed_factors.set_factor("bobsled_ice", 1.55 if on_ice else 1.0)
	var sp: = zb.get_node_or_null("SledSprite") as Sprite2D
	if sp == null or zb.zombie_data == null or zb.zombie_data.armor_health <= 0.0:
		return
	var ratio: = zb.current_armor_health / (zb.zombie_data.armor_health * zb.custom_hp_mult)
	var p: = "res://assets/zombies/parts/bobsled_sled2.png" if ratio < 0.55 else "res://assets/zombies/parts/bobsled_sled1.png"
	if ResourceLoader.exists(p):
		sp.texture = VisualAssets.get_texture(p)


static func is_on_ice(zb: ZombieBase) -> bool:
	var grid: = zb._get_grid_manager()
	if grid == null:
		return false
	var col: = clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	return grid.get_terrain_at(zb.row, col) == TerrainRule.TerrainType.ICE


static func is_on_water_or_puddle(zb: ZombieBase) -> bool:
	var grid: = zb._get_grid_manager()
	if grid == null:
		return false
	var col: int = int(floor((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x))
	if col < 0 or col >= GridManager.COLS:
		return false
	if grid.get_terrain_at(zb.row, col) == TerrainRule.TerrainType.WATER:
		return true
	var env: = zb.get_tree().get_first_node_in_group("environment_controller")
	if env != null and env.has_method("get_cell_eco"):
		var eco: = env.call("get_cell_eco", zb.row, col) as Dictionary
		return int(eco.get("puddle_level", 0)) >= 1
	return false


static func begin_balloon_pop(zb: ZombieBase) -> void :
	var pop_dur: float = 1.0
	if zb.anim_sprite != null:
		var sf: SpriteFrames = zb.anim_sprite.sprite_frames
		if sf != null and sf.has_animation("pop"):
			pop_dur = float(sf.get_frame_count("pop")) / maxf(1.0, sf.get_animation_speed("pop"))
			zb.anim_sprite.frame = 0
			zb.anim_sprite.play("pop")
		zb.anim_sprite.position = zb._base_sprite_pos
	zb.trait_state["popping_t"] = pop_dur
	zb.trait_state.erase("popping_wait")


static func tick_balloon_pop(zb: ZombieBase, delta: float) -> bool:
	var pt: float = float(zb.trait_state.get("popping_t", 0.0))
	if pt <= 0.0:
		return false
	var sp_m: float = maxf(0.0, zb.anim_sprite.speed_scale) if zb.anim_sprite != null else 1.0
	pt = maxf(0.0, pt - delta * sp_m)
	var wait_t: float = float(zb.trait_state.get("popping_wait", 0.0))
	var still_playing: bool = zb.anim_sprite != null and zb.anim_sprite.animation == "pop" and zb.anim_sprite.is_playing() and wait_t < 0.25
	if pt <= 0.0 and still_playing:
		zb.trait_state["popping_wait"] = wait_t + delta
		zb.trait_state["popping_t"] = 0.001
		return true
	zb.trait_state["popping_t"] = pt
	if pt <= 0.0:
		zb.trait_state.erase("popping_wait")
		if zb.anim_sprite != null:
			zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, "walk_alt"))
	return true
