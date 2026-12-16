extends RefCounted
class_name ZombieGadgetHelper

## 扩展僵尸道具视觉与地形感知辅助器（气球击落、搭梯叠加、雪橇板与冰水判定）


static func start_vault(zb: ZombieBase, end_x: float, dur: float, arc: float, anim: String, sfx: String) -> void:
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


static func place_ladder_on_cell(zb: ZombieBase, plant: Node) -> void:
	var cell := get_plant_cell(zb, plant)
	if cell != null:
		cell.set_meta("has_ladder", true)
		if cell.get_node_or_null("LadderOverlay") == null:
			var sp := Sprite2D.new()
			sp.name = "LadderOverlay"
			var p := "res://assets/zombies/parts/ladder_prop.png"
			if ResourceLoader.exists(p):
				sp.texture = VisualAssets.get_texture(p)
			sp.position = Vector2(20.0, -6.0)
			sp.scale = Vector2(0.75, 0.75)
			sp.z_index = 2
			cell.add_child(sp)
	zb.current_armor_health = 0.0
	zb.armor_broken = true
	zb.trait_state["ladder_placed"] = true
	zb.trait_state["place_ladder_t"] = 0.36
	Sfx.play("ladder_zombie", 0.06, -2.0)
	if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("place_ladder"):
		zb.anim_sprite.play("place_ladder")
	start_vault(zb, (plant as Node2D).position.x - 54.0, 0.42, 30.0, "", "")


static func get_plant_cell(zb: ZombieBase, plant: Node) -> Cell:
	var grid := zb._get_grid_manager()
	if grid == null or plant == null or plant.get("grid_pos") == null:
		return null
	var gp := plant.get("grid_pos") as Vector2i
	return grid.get_cell(gp.y, gp.x)


static func attach_sled_sprite(zb: ZombieBase) -> void:
	if zb.get_node_or_null("SledSprite") != null:
		return
	var p := "res://assets/zombies/parts/bobsled_sled1.png"
	if not ResourceLoader.exists(p):
		return
	var sp := Sprite2D.new()
	sp.name = "SledSprite"
	sp.texture = VisualAssets.get_texture(p)
	sp.position = Vector2(-12.0, 22.0)
	sp.scale = Vector2(0.40, 0.40)
	sp.z_index = 1
	zb.add_child(sp)


static func sync_bobsled_sled(zb: ZombieBase) -> void:
	var on_ice := is_on_ice(zb)
	zb.speed_factors.set_factor("bobsled_ice", 1.55 if (zb.current_armor_health > 0.0 and on_ice) else 1.0)
	var sp := zb.get_node_or_null("SledSprite") as Sprite2D
	if sp == null or zb.zombie_data == null or zb.zombie_data.armor_health <= 0.0:
		return
	var ratio := zb.current_armor_health / (zb.zombie_data.armor_health * zb.custom_hp_mult)
	var p := "res://assets/zombies/parts/bobsled_sled2.png" if ratio < 0.55 else "res://assets/zombies/parts/bobsled_sled1.png"
	if ResourceLoader.exists(p):
		sp.texture = VisualAssets.get_texture(p)


static func is_on_ice(zb: ZombieBase) -> bool:
	var grid := zb._get_grid_manager()
	if grid == null:
		return false
	var col := clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	return grid.get_terrain_at(zb.row, col) == TerrainRule.TerrainType.ICE


static func is_on_water_or_puddle(zb: ZombieBase) -> bool:
	var grid := zb._get_grid_manager()
	if grid == null:
		return false
	var col := clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	if grid.get_terrain_at(zb.row, col) == TerrainRule.TerrainType.WATER:
		return true
	var env := zb.get_tree().get_first_node_in_group("environment_controller")
	if env != null and env.has_method("get_cell_eco"):
		var eco := env.call("get_cell_eco", zb.row, col) as Dictionary
		return int(eco.get("puddle_level", 0)) >= 1
	return false
