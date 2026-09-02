extends Node2D
class_name GridManager

## =============================================================================
## 网格管理器 (GridManager)
## =============================================================================
## 管理 5 行 × 9 列的植物放置网格。每个格子是一个 Cell 实例，
## 可以放置一个植物。网格提供了坐标转换、植物放置/移除、行查询等功能。
##
## 坐标系统：
##   - 网格坐标 (row, col)：row 0-4（上到下），col 0-8（左到右）
##   - 世界坐标 (x, y)：像素坐标，用于渲染和碰撞检测
##   - 格子大小：100×100 像素
##   - 网格起点：(160, 120) 像素
##
## 使用方式：
##   var grid = GridManager 实例
##   grid.place_plant(plant, row, col)  # 放置植物
##   grid.get_plants_in_row(2)           # 获取第 3 行所有植物
##   grid.world_to_grid(mouse_pos)       # 鼠标坐标转网格坐标
## =============================================================================

# =============================================================================
# 常量定义
# =============================================================================

## 网格行数（5 行，对应 5 条僵尸进攻路线）
const ROWS: int = 5

## 网格列数（9 列，从左到右排列）
const COLS: int = 9

## 每个格子的大小（像素）
const CELL_SIZE: Vector2 = Vector2(100, 100)

## 网格起点 X 坐标（像素）
const GRID_START_X: float = 160.0

## 网格起点 Y 坐标（像素）
const GRID_START_Y: float = 120.0

# =============================================================================
# 数据
# =============================================================================

## 二维格子数组：cells[row][col]
## 每个元素是一个 Cell 实例
var cells: Array = []

# =============================================================================
# 场景引用
# =============================================================================

## Cell 格子预制体
@onready var cell_scene: PackedScene = preload("res://scenes/grid/cell.tscn")

# =============================================================================
# 初始化
# =============================================================================

func _ready() -> void:
	_create_grid()


## 创建 5×9 网格
## 为每个位置实例化一个 Cell，计算世界坐标并添加为子节点
func _create_grid() -> void:
	for r in range(ROWS):
		cells.append([])
		for c in range(COLS):
			var cell := cell_scene.instantiate() as Cell
			var pos := grid_to_world(r, c)
			cell.position = pos
			cell.set_grid_position(Vector2i(c, r))
			cell.name = "Cell_%d_%d" % [r, c]
			add_child(cell)
			cells[r].append(cell)

# =============================================================================
# 坐标转换
# =============================================================================

## 网格坐标 → 世界坐标（格子中心点）
func grid_to_world(row: int, col: int) -> Vector2:
	return Vector2(
		GRID_START_X + col * CELL_SIZE.x + CELL_SIZE.x * 0.5,
		GRID_START_Y + row * CELL_SIZE.y + CELL_SIZE.y * 0.5
	)


## 世界坐标 → 网格坐标（返回最近的格子）
## 自动 clamp 到有效范围
func world_to_grid(world_pos: Vector2) -> Vector2i:
	var col := int((world_pos.x - GRID_START_X) / CELL_SIZE.x)
	var row := int((world_pos.y - GRID_START_Y) / CELL_SIZE.y)
	col = clampi(col, 0, COLS - 1)
	row = clampi(row, 0, ROWS - 1)
	return Vector2i(col, row)

# =============================================================================
# 格子查询
# =============================================================================

## 获取指定位置的格子
func get_cell(row: int, col: int) -> Cell:
	if row < 0 or row >= ROWS or col < 0 or col >= COLS:
		return null
	return cells[row][col]


## 根据世界坐标获取最近的格子
func get_cell_at_world(world_pos: Vector2) -> Cell:
	var grid := world_to_grid(world_pos)
	return get_cell(grid.y, grid.x)

# =============================================================================
# 植物放置与移除
# =============================================================================

## 检查指定位置是否可以放置植物
func can_place_at(row: int, col: int) -> bool:
	var cell := get_cell(row, col)
	if cell == null:
		return false
	return cell.can_place_plant()


## 在指定位置放置植物
## plant: 植物节点实例
## row, col: 目标网格位置
## 返回：是否放置成功
func place_plant(plant: Node, row: int, col: int) -> bool:
	var cell := get_cell(row, col)
	if cell == null or not cell.can_place_plant():
		return false
	cell.place_plant(plant)
	EventBus.plant_placed.emit(plant, Vector2i(col, row))
	return true


## 移除指定位置的植物
func remove_plant(row: int, col: int) -> void:
	var cell := get_cell(row, col)
	if cell != null and cell.is_occupied:
		EventBus.plant_removed.emit(cell.current_plant, Vector2i(col, row))
		cell.remove_plant()

# =============================================================================
# 植物查询
# =============================================================================

## 获取场景中所有已放置的植物
func get_all_plants() -> Array:
	var plants: Array = []
	for r in range(ROWS):
		for c in range(COLS):
			var cell: Cell = cells[r][c]
			if cell.is_occupied and is_instance_valid(cell.current_plant):
				plants.append(cell.current_plant)
	return plants


## 获取指定行的所有植物
## row: 行索引（0-4）
func get_plants_in_row(row: int) -> Array:
	var plants: Array = []
	for c in range(COLS):
		var cell: Cell = cells[row][c]
		if cell.is_occupied and is_instance_valid(cell.current_plant):
			plants.append(cell.current_plant)
	return plants


## 获取指定位置的植物节点
func get_plant_at(row: int, col: int) -> Node:
	var cell := get_cell(row, col)
	if cell != null and cell.is_occupied:
		return cell.current_plant
	return null


## 获取所有被占用的格子
func get_occupied_cells() -> Array:
	var occupied: Array = []
	for r in range(ROWS):
		for c in range(COLS):
			var cell: Cell = cells[r][c]
			if cell.is_occupied:
				occupied.append(cell)
	return occupied


## 检查某行从某列开始是否有植物阻挡
## 用于僵尸移动时判断是否需要停下啃食
func is_row_blocked(row: int, from_col: int) -> bool:
	for c in range(from_col, COLS):
		if get_cell(row, c).is_occupied:
			return true
	return false


## 清除所有植物（重置关卡时使用）
func clear_all() -> void:
	for r in range(ROWS):
		for c in range(COLS):
			var cell: Cell = cells[r][c]
			if cell.is_occupied:
				if is_instance_valid(cell.current_plant):
					cell.current_plant.queue_free()
				cell.remove_plant()