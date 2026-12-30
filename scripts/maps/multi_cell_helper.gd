extends RefCounted
class_name MultiCellHelper




static func get_footprint(pd: PlantData) -> Vector2i:
	if pd == null:
		return Vector2i(1, 1)
	var fp: Vector2i = pd.footprint
	return Vector2i(maxi(1, fp.x), maxi(1, fp.y))


static func get_plant_footprint(plant: Node) -> Vector2i:
	if plant == null or not is_instance_valid(plant):
		return Vector2i(1, 1)
	if bool(plant.get_meta("bowling_mode", false)):
		return Vector2i(1, 1)
	return get_footprint(plant.get("plant_data") as PlantData)


static func is_multi_cell(pd: PlantData) -> bool:
	return pd != null and pd.occupies_multiple_cells()


static func is_multi_cell_plant(plant: Node) -> bool:
	return PlantData.node_occupies_multiple_cells(plant)


static func normalize_anchor(grid_pos: Vector2i, pd: PlantData) -> Vector2i:
	var fp: = get_footprint(pd)
	var max_col: = maxi(0, GridManager.COLS - fp.x)
	var max_row: = maxi(0, GridManager.ROWS - fp.y)
	return Vector2i(clampi(grid_pos.x, 0, max_col), clampi(grid_pos.y, 0, max_row))


static func get_occupied_coords(anchor: Vector2i, pd: PlantData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var fp: = get_footprint(pd)
	for dy: int in range(fp.y):
		for dx: int in range(fp.x):
			out.append(Vector2i(anchor.x + dx, anchor.y + dy))
	return out


static func compute_world_center(grid: Node, anchor: Vector2i, pd: PlantData) -> Vector2:
	var fp: = get_footprint(pd)
	var p0: Vector2 = grid.call("grid_to_world", anchor.y, anchor.x) as Vector2 if (grid != null and grid.has_method("grid_to_world")) else Vector2.ZERO
	if fp.x <= 1 and fp.y <= 1:
		return p0
	var p1: Vector2 = grid.call("grid_to_world", anchor.y + fp.y - 1, anchor.x + fp.x - 1) as Vector2 if (grid != null and grid.has_method("grid_to_world")) else p0
	return (p0 + p1) * 0.5


static func can_place_footprint(grid: Node, row: int, col: int, pd: PlantData, env_ctrl: Node = null, bypass_upgrade: bool = false, ignore_plant: Node = null) -> Dictionary:
	var anchor: = normalize_anchor(Vector2i(col, row), pd)
	if grid == null or pd == null or not grid.has_method("get_cell"):
		return {"ok": false, "anchor": anchor, "reason": "该地形无法种植！"}
	var coords: = get_occupied_coords(anchor, pd)
	var multi: = is_multi_cell(pd)
	for gp: Vector2i in coords:
		var cell: = grid.call("get_cell", gp.y, gp.x) as Node
		if cell == null:
			return {"ok": false, "anchor": anchor, "reason": "超出草坪范围！"}
		var cell_ok: bool = bool(cell.call("can_place_plant", pd))
		if not cell_ok and bypass_upgrade:
			var cp: Node = cell.get("current_plant") as Node
			cell_ok = bool(cell.get("is_available")) and (not bool(cell.get("is_occupied")) or cp == ignore_plant) and (int(cell.get("terrain_type")) != TerrainRule.TerrainType.WATER or bool(cell.call("has_carrier")) or ("aquatic" in pd.tags)) and (int(cell.get("terrain_type")) != TerrainRule.TerrainType.LAVA_TILE or bool(cell.call("has_carrier")))
		if not cell_ok:
			var reason: = CellSlotHelper.get_placement_reject_reason(cell, pd)
			if multi:
				reason = "需要连续 %d×%d 空位：%s" % [get_footprint(pd).x, get_footprint(pd).y, reason]
			return {"ok": false, "anchor": anchor, "reason": reason}
		if env_ctrl != null and env_ctrl.has_method("can_place_plant_eco"):
			var eco: Dictionary = env_ctrl.call("can_place_plant_eco", gp.y, gp.x, pd) as Dictionary
			if not bool(eco.get("ok", true)):
				return {"ok": false, "anchor": anchor, "reason": str(eco.get("reason", "土壤积水过深！"))}
	return {"ok": true, "anchor": anchor, "coords": coords, "reason": ""}


static func _pick_best_terrain(grid: Node, coords: Array[Vector2i]) -> int:
	var base: = TerrainRule.TerrainType.GRASS
	for gp: Vector2i in coords:
		var c: = grid.call("get_cell", gp.y, gp.x) as Node
		if c == null:
			continue
		var t: = int(c.get("terrain_type"))
		if t == TerrainRule.TerrainType.POWER_TILE:
			return t
		if t == TerrainRule.TerrainType.SUN_TILE and base != TerrainRule.TerrainType.POWER_TILE:
			base = t
		elif base == TerrainRule.TerrainType.GRASS:
			base = t
	return base


static func place_plant(grid: Node, plant: Node, row: int, col: int) -> bool:
	if grid == null or plant == null:
		return false
	var pd: = plant.get("plant_data") as PlantData
	var bypass_upg: = bool(plant.get_meta("bypass_upgrade_req", false))
	var multi: = is_multi_cell(pd) and not bool(plant.get_meta("bowling_mode", false))
	if not multi:
		var cell: = grid.call("get_cell", row, col) as Node
		if cell == null:
			return false
		if not bypass_upg and not bool(cell.call("can_place_plant", pd)):
			return false
		if bypass_upg and bool(cell.get("is_occupied")):
			return false
		if not bypass_upg and CellSlotHelper.is_upgrade_card(pd):
			var old_p: = CellSlotHelper.get_upgrade_target(cell, pd.upgrade_from)
			if old_p != null:
				remove_plant(grid, row, col, old_p)
				old_p.queue_free()
		if pd != null and pd.cell_slot == "overlay":
			plant.set("grid_pos", Vector2i(col, row))
			if plant is Node2D:
				(plant as Node2D).position = compute_world_center(grid, Vector2i(col, row), pd) + Vector2(0.0, -14.0)
			LawnPotionService.on_cell_plant_entered(cell as Cell, plant)
			return true
		if CellSlotHelper.is_shell_plant(plant):
			cell.call("place_shell", plant)
		elif CarrierHelper.is_carrier_plant(plant):
			cell.call("place_carrier", plant)
		else:
			cell.call("place_plant", plant)
		_emit_placed(grid, plant, Vector2i(col, row))
		return true

	var chk: = can_place_footprint(grid, row, col, pd, null, bypass_upg)
	if not bool(chk["ok"]):
		return false
	var anchor: = chk["anchor"] as Vector2i
	var coords: = get_occupied_coords(anchor, pd)
	var has_car: = false
	for gp: Vector2i in coords:
		var c: = grid.call("get_cell", gp.y, gp.x) as Node
		if not bypass_upg and CellSlotHelper.is_upgrade_card(pd):
			var old_p: = CellSlotHelper.get_upgrade_target(c, pd.upgrade_from)
			if old_p != null and old_p != plant:
				remove_plant(grid, gp.y, gp.x, old_p)
				old_p.queue_free()
		c.set("current_plant", plant)
		c.set("is_occupied", true)
		if bool(c.call("has_carrier")):
			has_car = true
		CellStackPlate.sync_cell(c)
	plant.set("grid_pos", anchor)
	plant.set("cell_terrain", _pick_best_terrain(grid, coords))
	var c0: = grid.call("get_cell", anchor.y, anchor.x) as Node
	if c0 != null:
		plant.set("carrier_id", str(c0.call("get_carrier_id")))
	if plant is Node2D:
		(plant as Node2D).position = compute_world_center(grid, anchor, pd) + Vector2(0.0, -10.0 if has_car else 0.0)
		(plant as Node2D).z_index = 0
	for gp: Vector2i in coords:
		LawnPotionService.on_cell_plant_entered(grid.call("get_cell", gp.y, gp.x) as Cell, plant)
	_emit_placed(grid, plant, anchor)
	return true


static func sync_multi_cell_position(cell: Node, plant: Node) -> void :
	if cell == null or plant == null or not is_instance_valid(plant):
		return
	var grid: = cell.get_parent()
	var pd: = plant.get("plant_data") as PlantData
	var anchor: Vector2i = plant.get("grid_pos") as Vector2i
	var on_car: = bool(cell.call("has_carrier"))
	if plant is Node2D:
		(plant as Node2D).position = compute_world_center(grid, anchor, pd) + Vector2(0.0, -10.0 if on_car else 0.0)
		(plant as Node2D).z_index = 0
	plant.set("carrier_id", str(cell.call("get_carrier_id")))


static func remove_plant(grid: Node, row: int, col: int, specific_plant: Node = null) -> void :
	if grid == null:
		return
	var cell: = grid.call("get_cell", row, col) as Node
	if cell == null:
		return
	var target: Node = specific_plant
	if target == null:
		if bool(cell.get("is_occupied")):
			target = cell.get("current_plant") as Node
		elif bool(cell.call("has_shell")):
			cell.call("remove_shell");return
		elif bool(cell.call("has_carrier")):
			cell.call("remove_carrier");return
	if target != null and is_instance_valid(target) and is_multi_cell_plant(target):
		var anchor: Vector2i = target.get("grid_pos") as Vector2i
		for gp: Vector2i in get_occupied_coords(anchor, target.get("plant_data") as PlantData):
			var c: = grid.call("get_cell", gp.y, gp.x) as Node
			if c != null and c.get("current_plant") == target:
				c.call("remove_plant")
				CellStackPlate.sync_cell(c)
		return
	if specific_plant != null:
		if specific_plant == cell.get("carrier_plant"): cell.call("remove_carrier")
		elif specific_plant == cell.get("shell_plant"): cell.call("remove_shell")
		elif specific_plant == cell.get("current_plant"): cell.call("remove_plant")
	elif bool(cell.get("is_occupied")):
		cell.call("remove_plant")


static func dedup_append(arr: Array, node: Node) -> void :
	if node != null and is_instance_valid(node) and not (node in arr):
		arr.append(node)


static func is_in_bite_range(zombie_pos: Vector2, plant: Node, base_dist: float) -> bool:
	if plant == null or not is_instance_valid(plant) or not (plant is Node2D):
		return false
	var p2d: = plant as Node2D
	if not is_multi_cell_plant(plant):
		return zombie_pos.distance_to(p2d.position) < base_dist
	var fp: = get_plant_footprint(plant)
	var extra_x: = float(fp.x - 1) * GridManager.CELL_SIZE.x * 0.5
	return absf(zombie_pos.y - p2d.position.y) <= 64.0 and absf(zombie_pos.x - p2d.position.x) < (base_dist + extra_x)


static func _emit_placed(grid: Node, plant: Node, gp: Vector2i) -> void :
	var tree: = grid.get_tree() if grid.is_inside_tree() else null
	var eb: = tree.root.get_node_or_null("EventBus") if tree != null else null
	if eb != null:
		eb.plant_placed.emit(plant, gp)
