extends Node2D
class_name GridManager

## =============================================================================
## 网格管理器 (GridManager)
## 管理 5 行 × 9 列的植物放置网格。
## 内部使用一维数组：idx = row * COLS + col
## =============================================================================

const ROWS: int = 5
const COLS: int = 9
const CELL_SIZE: Vector2 = Vector2(100, 100)
const GRID_START_X: float = 160.0
const GRID_START_Y: float = 120.0

## 一维格子数组：idx = row * COLS + col
var cells: Array = []

@onready var cell_scene: PackedScene = preload("res://scenes/grid/cell.tscn")

func _ready() -> void:
	add_to_group("grid_manager")
	_create_grid()


## 一维索引转换
func _idx(row: int, col: int) -> int:
	return row * COLS + col


## 创建 5×9 网格（一维数组）
func _create_grid() -> void:
	cells.clear()
	for r in range(ROWS):
		for c in range(COLS):
			var cell := cell_scene.instantiate() as Cell
			var pos := grid_to_world(r, c)
			cell.position = pos
			cell.set_grid_position(Vector2i(c, r))
			cell.name = "Cell_%d_%d" % [r, c]
			add_child(cell)
			cells.append(cell)

# =============================================================================
# 坐标转换
# =============================================================================

func grid_to_world(row: int, col: int) -> Vector2:
	return Vector2(
		GRID_START_X + col * CELL_SIZE.x + CELL_SIZE.x * 0.5,
		GRID_START_Y + row * CELL_SIZE.y + CELL_SIZE.y * 0.5
	)


func world_to_grid(world_pos: Vector2) -> Vector2i:
	var col := int((world_pos.x - GRID_START_X) / CELL_SIZE.x)
	var row := int((world_pos.y - GRID_START_Y) / CELL_SIZE.y)
	col = clampi(col, 0, COLS - 1)
	row = clampi(row, 0, ROWS - 1)
	return Vector2i(col, row)

# =============================================================================
# 格子查询
# =============================================================================

func get_cell(row: int, col: int) -> Cell:
	if row < 0 or row >= ROWS or col < 0 or col >= COLS:
		return null
	return cells[_idx(row, col)]


func get_cell_at_world(world_pos: Vector2) -> Cell:
	var grid := world_to_grid(world_pos)
	return get_cell(grid.y, grid.x)

# =============================================================================
# 植物放置与移除
# =============================================================================

func can_place_at(row: int, col: int) -> bool:
	var cell := get_cell(row, col)
	if cell == null:
		return false
	return cell.can_place_plant()


func place_plant(plant: Node, row: int, col: int) -> bool:
	var cell := get_cell(row, col)
	if cell == null or not cell.can_place_plant():
		return false
	cell.place_plant(plant)
	EventBus.plant_placed.emit(plant, Vector2i(col, row))
	return true


func remove_plant(row: int, col: int) -> void:
	var cell := get_cell(row, col)
	if cell != null and cell.is_occupied:
		cell.remove_plant()

# =============================================================================
# 植物查询
# =============================================================================

func get_all_plants() -> Array:
	var plants: Array = []
	for cell in cells:
		if cell.is_occupied and is_instance_valid(cell.current_plant):
			plants.append(cell.current_plant)
	return plants


func get_plants_in_row(row: int) -> Array:
	var plants: Array = []
	for c in range(COLS):
		var cell: Cell = cells[_idx(row, c)]
		if cell.is_occupied and is_instance_valid(cell.current_plant):
			plants.append(cell.current_plant)
	return plants


func get_plant_at(row: int, col: int) -> Node:
	var cell := get_cell(row, col)
	if cell != null and cell.is_occupied:
		return cell.current_plant
	return null


func get_occupied_cells() -> Array:
	var occupied: Array = []
	for cell in cells:
		if cell.is_occupied:
			occupied.append(cell)
	return occupied


func is_row_blocked(row: int, from_col: int) -> bool:
	for c in range(from_col, COLS):
		if cells[_idx(row, c)].is_occupied:
			return true
	return false


func clear_all() -> void:
	for cell in cells:
		if cell.is_occupied:
			if is_instance_valid(cell.current_plant):
				cell.current_plant.queue_free()
			cell.remove_plant()
