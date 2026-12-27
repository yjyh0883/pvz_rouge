extends RefCounted
class_name CarrierHelper



const CARRIER_IDS: = ["lily_pad", "flower_pot"]


static func is_carrier_data(pd: PlantData) -> bool:
	return pd != null and (pd.plant_id in CARRIER_IDS or pd.plant_type == "carrier")


static func is_carrier_plant(p: Node) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	return is_carrier_data(p.get("plant_data") as PlantData)


static func can_place_in_cell(cell: Node, pd: PlantData = null) -> bool:
	if cell == null or not bool(cell.get("is_available")):
		return false
	var occupied: bool = bool(cell.get("is_occupied"))
	if pd == null:
		return not occupied
	var terrain: int = int(cell.get("terrain_type"))
	if terrain == TerrainRule.TerrainType.GRAVE:
		return false
	var has_car: bool = bool(cell.call("has_carrier"))
	var car_id: String = str(cell.call("get_carrier_id"))

	if pd.plant_id == "lily_pad":
		if has_car or terrain in [TerrainRule.TerrainType.GRAVE, TerrainRule.TerrainType.LAVA_TILE] or (RoofLayoutHelper.is_roof_active(cell.get_parent()) and terrain != TerrainRule.TerrainType.WATER):
			return false
		if occupied:
			return _can_lift_existing_plant(cell.get("current_plant") as Node, false)
		return true

	if pd.plant_id == "flower_pot":
		if has_car or terrain == TerrainRule.TerrainType.WATER:
			return false
		if occupied:
			return _can_lift_existing_plant(cell.get("current_plant") as Node, true)
		return true

	if occupied:
		return false
	if RoofLayoutHelper.is_roof_active(cell.get_parent()) and terrain != TerrainRule.TerrainType.WATER:
		return car_id == "flower_pot"
	if pd.plant_id in ["cattail", "blover"]:
		return true
	if pd.plant_id == "sea_shroom":
		return not has_car and not (terrain in [TerrainRule.TerrainType.GRAVE, TerrainRule.TerrainType.LAVA_TILE])
	if terrain == TerrainRule.TerrainType.WATER:
		return car_id == "lily_pad" or ("aquatic" in pd.tags)
	return TerrainRule.can_place_plant(terrain, pd)


static func _can_lift_existing_plant(top: Node, for_pot: bool) -> bool:
	if top == null or not is_instance_valid(top):
		return false
	var top_pd: = top.get("plant_data") as PlantData
	if top_pd == null or is_carrier_data(top_pd) or top_pd.plant_type == "bomber" or top_pd.occupies_multiple_cells():
		return false
	if top_pd.plant_id in ["sea_shroom", "cattail"]:
		return false
	if for_pot and ("aquatic" in top_pd.tags):
		return false
	return true


static func is_under_lift_hover(grid: Node, gpos: Vector2i, pd: PlantData) -> bool:
	if grid == null or not is_carrier_data(pd):
		return false
	var cell: = grid.call("get_cell", gpos.y, gpos.x) as Node
	return cell != null and bool(cell.get("is_occupied")) and not bool(cell.call("has_carrier")) and can_place_in_cell(cell, pd)


static func get_cell_carrier(grid: Node, gp: Vector2i) -> Node:
	if grid == null or not grid.has_method("get_cell"):
		return null
	var cell: = grid.call("get_cell", gp.y, gp.x) as Node
	return cell.get("carrier_plant") as Node if cell != null else null


static func get_carried_stat_mult(plant: Node, stat: String) -> float:
	if plant == null or not plant.is_inside_tree():
		return 1.0
	var cid: String = str(plant.get("carrier_id"))
	if cid == "":
		return 1.0
	var grid: = plant.get_tree().get_first_node_in_group("grid_manager")
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var carrier: = get_cell_carrier(grid, gp)
	if carrier != null and is_instance_valid(carrier) and EnvAdaptItemEffects.is_temp_carrier(carrier):
		return 1.0
	var c_star: = int(carrier.get("star_level")) if (carrier != null and is_instance_valid(carrier)) else 1
	var terrain: int = int(plant.get("cell_terrain"))

	if cid == "lily_pad":
		if stat == "attack_cooldown":
			var tier_spd: = 1.18 if c_star >= 3 else (1.10 if c_star == 2 else 1.0)
			var is_water_home: = (terrain == TerrainRule.TerrainType.WATER)
			if not is_water_home:
				var env: = plant.get_tree().get_first_node_in_group("environment_controller")
				if env != null and env.has_method("get_cell_eco") and int((env.call("get_cell_eco", gp.y, gp.x) as Dictionary).get("puddle_level", 0)) >= 1:
					is_water_home = true
			var home_spd: = 1.08 if is_water_home else 1.0
			return 1.0 / (tier_spd * home_spd)
		return 1.0
	if cid == "flower_pot":
		var m: = 1.0
		if stat == "max_health" and terrain == TerrainRule.TerrainType.LAVA_TILE:
			m *= 1.25
		if stat == "attack_cooldown" and terrain == TerrainRule.TerrainType.ICE:
			m *= 0.9
		if stat in ["attack_damage", "explosion_damage"]:
			var gm: = plant.get_tree().get_first_node_in_group("game_manager")
			var is_roof_home: = (terrain == TerrainRule.TerrainType.LAVA_TILE) or (gm != null and str(gm.get_meta("active_terrain_preset", "")) in ["roof", "scorch_roof"])
			if is_roof_home:
				m *= (1.22 if c_star >= 3 else (1.18 if c_star == 2 else 1.15))
			else:
				m *= (1.16 if c_star >= 3 else (1.10 if c_star == 2 else 1.06))
		return m
	return 1.0


static func absorb_carrier_shield(plant: Node, amount: float) -> Dictionary:
	if plant == null or amount <= 0.0 or not plant.is_inside_tree():
		return {"remaining": amount, "absorbed": 0.0}
	if str(plant.get("carrier_id")) != "lily_pad":
		return {"remaining": amount, "absorbed": 0.0}
	var grid: = plant.get_tree().get_first_node_in_group("grid_manager")
	var carrier: = get_cell_carrier(grid, plant.get("grid_pos") as Vector2i)
	if carrier == null or not is_instance_valid(carrier) or not bool(carrier.get("is_active")):
		return {"remaining": amount, "absorbed": 0.0}
	var shield: float = float(carrier.get("carrier_shield_hp")) if carrier.get("carrier_shield_hp") != null else 0.0
	if shield <= 0.0:
		return {"remaining": amount, "absorbed": 0.0}
	var absorbed: = minf(amount, shield)
	carrier.set("carrier_shield_hp", shield - absorbed)
	if absorbed > 0.0:
		carrier.set_meta("_shield_hit_ms", BattleClock.now_ms())
	return {"remaining": amount - absorbed, "absorbed": absorbed}


static func move_plant_with_carrier(grid: Node, moved: Node, from_gp: Vector2i, to_gp: Vector2i) -> bool:
	if grid == null or moved == null:
		return false
	var pd: PlantData = moved.get("plant_data") as PlantData
	if MultiCellHelper.is_multi_cell_plant(moved):
		var chk: Dictionary = MultiCellHelper.can_place_footprint(grid, to_gp.y, to_gp.x, pd, null, bool(moved.get_meta("bypass_upgrade_req", false)), moved)
		if not bool(chk.get("ok", false)):
			return false
		var target_anchor: Vector2i = chk["anchor"] as Vector2i
		grid.call("remove_plant", from_gp.y, from_gp.x, moved)
		if bool(grid.call("place_plant", moved, target_anchor.y, target_anchor.x)):
			return true
		grid.call("place_plant", moved, from_gp.y, from_gp.x)
		return false
	var to_cell: = grid.call("get_cell", to_gp.y, to_gp.x) as Node
	if to_cell == null or not bool(to_cell.call("can_place_plant", pd)):
		return false
	grid.call("remove_plant", from_gp.y, from_gp.x, moved)
	moved.set("cell_terrain", int(to_cell.get("terrain_type")))
	return bool(grid.call("place_plant", moved, to_gp.y, to_gp.x))
