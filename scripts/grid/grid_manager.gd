extends Node2D
class_name GridManager

const ROWS: int = 5
const COLS: int = 9
const CELL_SIZE: Vector2 = Vector2(100, 114)
const GRID_START_X: float = 160.0
const GRID_START_Y: float = 104.0


var cells: Array = []
var water_lane_layer: WaterLaneLayer = null
var ice_trail_layer: IceTrailLayer = null; var lawn_calm_layer: LawnCalmOverlay = null
var is_roof_layout: bool = false

@onready var cell_scene: PackedScene = preload("res://scenes/grid/cell.tscn")

func _ready() -> void :
	add_to_group("grid_manager")
	water_lane_layer = WaterLaneLayer.new()
	water_lane_layer.name = "WaterLaneLayer"
	add_child(water_lane_layer)
	water_lane_layer.setup(self)
	ice_trail_layer = IceTrailLayer.new()
	ice_trail_layer.name = "IceTrailLayer"
	add_child(ice_trail_layer)
	ice_trail_layer.setup(self); lawn_calm_layer = LawnCalmOverlay.new(); add_child(lawn_calm_layer)
	_create_grid()


func notify_ice_changed() -> void :
	if ice_trail_layer != null: ice_trail_layer.mark_dirty()

func notify_water_changed() -> void :
	if water_lane_layer != null: water_lane_layer.mark_dirty()



func _idx(row: int, col: int) -> int:
	return row * COLS + col



func _create_grid() -> void :
	cells.clear()
	for r in range(ROWS):
		for c in range(COLS):
			var cell: = cell_scene.instantiate() as Cell
			var pos: = grid_to_world(r, c)
			cell.position = pos
			cell.set_grid_position(Vector2i(c, r))
			cell.name = "Cell_%d_%d" % [r, c]
			add_child(cell)
			cells.append(cell)





func grid_to_world(row: int, col: int) -> Vector2:
	if is_roof_layout: return RoofLayoutHelper.cell_center_for(self, row, col)
	return Vector2(GRID_START_X + col * CELL_SIZE.x + CELL_SIZE.x * 0.5, GRID_START_Y + row * CELL_SIZE.y + CELL_SIZE.y * 0.5)

func world_to_grid(world_pos: Vector2) -> Vector2i:
	if is_roof_layout: return RoofLayoutHelper.world_to_grid_for(self, world_pos)
	return Vector2i(clampi(int((world_pos.x - GRID_START_X) / CELL_SIZE.x), 0, COLS - 1), clampi(int((world_pos.y - GRID_START_Y) / CELL_SIZE.y), 0, ROWS - 1))





func get_cell(row: int, col: int) -> Cell:
	if row < 0 or row >= ROWS or col < 0 or col >= COLS: return null
	return cells[_idx(row, col)]
func get_cell_at_world(world_pos: Vector2) -> Cell:
	var grid: = world_to_grid(world_pos)
	return get_cell(grid.y, grid.x)





func check_placement_footprint(row: int, col: int, plant_data: PlantData, environment: Node = null) -> Dictionary:
	return MultiCellHelper.can_place_footprint(self, row, col, plant_data, environment)


func can_place_at(row: int, col: int, plant_data: PlantData = null) -> bool:
	if MultiCellHelper.is_multi_cell(plant_data): return bool(MultiCellHelper.can_place_footprint(self, row, col, plant_data)["ok"])
	var cell: = get_cell(row, col)
	return false if cell == null else cell.can_place_plant(plant_data)


func get_terrain_at(row: int, col: int) -> int:
	var cell: = get_cell(row, col)
	return cell.terrain_type if cell != null else TerrainRule.TerrainType.GRASS


func melt_ice_in_row(row: int) -> void :
	if FrozenLakeService.is_active(self): FrozenLakeService.on_row_flame(self, row); return
	for c in range(COLS):
		var cell: = get_cell(row, c)
		if cell != null and cell.has_meta("early_ice_until"):
			cell.remove_meta("early_ice_until")
			var trail:=cell.get_node_or_null("EarlyIceTrail")
			if is_instance_valid(trail): trail.queue_free()
		if cell != null and cell.terrain_type == TerrainRule.TerrainType.ICE:
			cell.set_terrain_type(TerrainRule.TerrainType.GRASS)
	if ice_trail_layer != null: ice_trail_layer.clear_row_trail(row)


func apply_battle_map(map_data: BattleMapData, wave_mod: Dictionary) -> void :
	FloodTerrainService.reset_grid(self); FrozenLakeService.reset_grid(self)
	if ice_trail_layer != null: ice_trail_layer.clear_all_trails()
	is_roof_layout = RoofLayoutHelper.is_roof_map(map_data)
	RoofLayoutHelper.sync_grid_cells(self)
	for r in range(ROWS):
		for c in range(COLS):
			var idx: = _idx(r, c)
			var cell: Cell = cells[idx]
			var t: = TerrainRule.TerrainType.GRASS
			if map_data != null and idx < map_data.terrain_grid.size():
				t = map_data.terrain_grid[idx]
			cell.set_terrain_type(t)

	var mod_id: = str(wave_mod.get("id", ""))
	if mod_id in ["conveyor", "wallnut_bowling"]:
		_clear_terrain_type(TerrainRule.TerrainType.SUN_TILE)
	elif mod_id == "energy_surge" and not is_roof_layout:
		_scatter_temp_terrain(TerrainRule.TerrainType.POWER_TILE, 2, 1, 5)
	elif mod_id == "grave_ambush":
		_scatter_temp_terrain(TerrainRule.TerrainType.GRAVE, 2, 6, 8)
		Sfx.play("grave_rumble", 0.04, -3.0)
	elif _has_grave_cells():
		Sfx.play("grave_rumble", 0.04, -5.0)
	if lawn_calm_layer != null: lawn_calm_layer.sync_for_map(self, map_data)


func apply_terrain_preset(preset: String, wave_mod: Dictionary) -> void :
	FloodTerrainService.reset_grid(self); FrozenLakeService.reset_grid(self)
	if ice_trail_layer != null: ice_trail_layer.clear_all_trails()
	is_roof_layout = RoofLayoutHelper.is_roof_preset(preset) or preset == "roof_waterpark"
	RoofLayoutHelper.sync_grid_cells(self); if lawn_calm_layer != null: lawn_calm_layer.sync_for_map(self, null)
	for c_cell in cells:
		(c_cell as Cell).set_terrain_type(TerrainRule.TerrainType.GRASS)
	match preset:
		"power_tiles":
			for pos in [Vector2i(2, 0), Vector2i(1, 2), Vector2i(3, 2), Vector2i(2, 4)]:
				get_cell(pos.y, pos.x).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
		"sun_ruins":
			for pos in [Vector2i(1, 1), Vector2i(3, 1), Vector2i(2, 2)]:
				get_cell(pos.y, pos.x).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
			get_cell(0, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(4, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
		"lava_rift":
			for pos in [Vector2i(5, 1), Vector2i(6, 2), Vector2i(5, 3)]:
				get_cell(pos.y, pos.x).set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)
			get_cell(1, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(3, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
		"frost_basin":
			for r in [0, 4]:
				for c in range(3, 8):
					get_cell(r, c).set_terrain_type(TerrainRule.TerrainType.ICE)
			get_cell(2, 5).set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)
			get_cell(2, 6).set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)
			get_cell(2, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
		"cursed_crypt":
			for pos in [Vector2i(7, 0), Vector2i(7, 2), Vector2i(7, 4), Vector2i(6, 1)]:
				get_cell(pos.y, pos.x).set_terrain_type(TerrainRule.TerrainType.GRAVE)
			get_cell(1, 5).set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)
			get_cell(3, 5).set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)
			get_cell(1, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(3, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
		"graves":
			get_cell(2, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			_scatter_temp_terrain(TerrainRule.TerrainType.GRAVE, 4, 6, 8)
		"ice_lanes":
			get_cell(2, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			for r in [1, 3]:
				for c in range(3, 8):
					get_cell(r, c).set_terrain_type(TerrainRule.TerrainType.ICE)
		"pool", "pool_canal", "flooded_yard":
			for c in range(COLS):
				get_cell(2, c).set_terrain_type(TerrainRule.TerrainType.WATER)
			get_cell(1, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(3, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
		"chinese_garden":
			get_cell(1, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(3, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
		"roof", "roof_waterpark": pass
		"frozen_lake": FrozenLakeService.apply_terrain(self, wave_mod)
		"sod_3row", "sod_1row", "unsodded":
			get_cell(2, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
			if preset != "unsodded":
				get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
		_:
			if not EndingBiomeRules.apply_terrain_preset(self, preset):
				get_cell(1, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
				get_cell(3, 2).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
				get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
				get_cell(2, 6).set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)

	var mod_id: = str(wave_mod.get("id", ""))
	if mod_id in ["conveyor", "wallnut_bowling"]:
		_clear_terrain_type(TerrainRule.TerrainType.SUN_TILE)
	elif mod_id == "energy_surge" and not is_roof_layout:
		_scatter_temp_terrain(TerrainRule.TerrainType.POWER_TILE, 2, 1, 5)
	elif mod_id == "grave_ambush":
		_scatter_temp_terrain(TerrainRule.TerrainType.GRAVE, 2, 6, 8)
		Sfx.play("grave_rumble", 0.04, -3.0)
	elif preset in ["graves", "cursed_crypt", "baiguling_ridge"]:
		Sfx.play("grave_rumble", 0.04, -4.0)
	if FloodTerrainService.is_flood_preset(preset): FloodTerrainService.apply_water_terrain(self, preset, wave_mod)


func _has_grave_cells() -> bool:
	for c_cell in cells:
		if (c_cell as Cell).terrain_type == TerrainRule.TerrainType.GRAVE:
			return true
	return false


func _clear_terrain_type(target_t: int) -> void :
	for c_cell in cells:
		var cell: = c_cell as Cell
		if cell != null and cell.terrain_type == target_t:
			cell.set_terrain_type(TerrainRule.TerrainType.GRASS)


func _scatter_temp_terrain(terrain: int, count: int, min_col: int, max_col: int) -> void :
	var candidates: Array[Cell] = []
	for c_cell in cells:
		var cell: Cell = c_cell
		if cell.grid_pos.x >= min_col and cell.grid_pos.x <= max_col and cell.terrain_type == TerrainRule.TerrainType.GRASS and not cell.is_occupied:
			candidates.append(cell)
	candidates.shuffle()
	for i in range(mini(count, candidates.size())):
		candidates[i].set_terrain_type(terrain)


func place_plant(plant: Node, row: int, col: int) -> bool:
	return MultiCellHelper.place_plant(self, plant, row, col)

func remove_plant(row: int, col: int, specific_plant: Node = null) -> void :
	MultiCellHelper.remove_plant(self, row, col, specific_plant)

func get_all_plants() -> Array:
	var plants: Array = []
	for cell in cells:
		if cell.is_occupied: MultiCellHelper.dedup_append(plants, cell.current_plant)
		if cell.has_shell(): MultiCellHelper.dedup_append(plants, cell.shell_plant)
		if cell.has_carrier(): MultiCellHelper.dedup_append(plants, cell.carrier_plant)
	return plants

func get_plants_in_row(row: int) -> Array:
	var plants: Array = []
	for c in range(COLS):
		var cell: Cell = cells[_idx(row, c)]
		if cell.is_occupied: MultiCellHelper.dedup_append(plants, cell.current_plant)
		if cell.has_shell(): MultiCellHelper.dedup_append(plants, cell.shell_plant)
		if cell.has_carrier(): MultiCellHelper.dedup_append(plants, cell.carrier_plant)
	return plants

func get_plant_at(row: int, col: int) -> Node:
	var cell: = get_cell(row, col)
	return CellSlotHelper.get_shovel_target(cell) if cell != null else null

func get_bite_target_at(row: int, col: int) -> Node:
	var cell: = get_cell(row, col)
	return cell.get_bite_target() if cell != null else null

func get_occupied_cells() -> Array:
	var occupied: Array = []
	for cell in cells:
		if cell.is_occupied or cell.has_carrier() or cell.has_shell(): occupied.append(cell)
	return occupied

func is_row_blocked(row: int, from_col: int) -> bool:
	for c in range(from_col, COLS):
		if cells[_idx(row, c)].is_occupied or cells[_idx(row, c)].has_shell(): return true
	return false

func clear_all() -> void :
	if ice_trail_layer != null: ice_trail_layer.clear_all_trails()
	CraterService.clear_all(self); FrozenLakeService.reset_grid(self)
	for cell in cells:
		if cell.is_occupied:
			if is_instance_valid(cell.current_plant) and not cell.current_plant.is_queued_for_deletion(): cell.current_plant.queue_free()
			cell.remove_plant()
		if cell.shell_plant != null:
			if is_instance_valid(cell.shell_plant): cell.shell_plant.queue_free()
			cell.remove_shell()
		if cell.carrier_plant != null:
			if is_instance_valid(cell.carrier_plant): cell.carrier_plant.queue_free()
			cell.remove_carrier()
