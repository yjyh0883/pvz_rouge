extends RefCounted
class_name RoofLayoutHelper

## 屋顶地图（lawn_roof_day / lawn_roof_night）几何布局辅助器
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const ROOF_START_X: float = 140.0
const ROOF_START_Y: float = 102.0
const ROOF_CELL_W: float = 100.0
const ROOF_CELL_H: float = 102.0
const RIDGE_X: float = 640.0
const RIGHT_RIDGE_X: float = 1040.0
const RIGHT_CLAMP_X: float = 1260.0
const LEFT_SLOPE: float = 0.285
const RIGHT_SLOPE: float = 0.25
const ROOF_FLOOR_OFFSET: float = 22.0
const BASE_CELL_H: float = 114.0
const MOWER_REST_X: float = 128.0
const MOWER_TRIGGER_X: float = 152.0
const MOWER_MAX_Y: float = 690.0


static func is_roof_preset(preset: String) -> bool:
	return preset in ["roof", "scorch_roof"]


static func is_roof_map(map_data: BattleMapData) -> bool:
	return map_data != null and ("roof" in map_data.map_id)


static func is_roof_active(grid: Node) -> bool:
	return grid != null and is_instance_valid(grid) and grid.get("is_roof_layout") == true


static func get_slope_y(world_x: float) -> float:
	if world_x < RIDGE_X:
		return (RIDGE_X - maxf(60.0, world_x)) * LEFT_SLOPE
	if world_x > RIGHT_RIDGE_X:
		return (minf(world_x, RIGHT_CLAMP_X) - RIGHT_RIDGE_X) * RIGHT_SLOPE
	return 0.0


static func get_start_x(grid: Node) -> float:
	return ROOF_START_X if is_roof_active(grid) else GridManager.GRID_START_X


static func get_cell_size(grid: Node) -> Vector2:
	return Vector2(ROOF_CELL_W, ROOF_CELL_H) if is_roof_active(grid) else GridManager.CELL_SIZE


static func cell_center(row: int, col: int) -> Vector2:
	var cx: float = ROOF_START_X + (float(col) + 0.5) * ROOF_CELL_W
	var cy: float = ROOF_START_Y + (float(row) + 0.5) * ROOF_CELL_H + get_slope_y(cx)
	return Vector2(cx, cy)


static func cell_center_for(grid: Node, row: int, col: int) -> Vector2:
	if WaterUnitVisualHelper.is_waterpark_roof(grid):
		var cx: float = ROOF_START_X + (float(col) + 0.5) * ROOF_CELL_W
		return Vector2(cx, WaterUnitVisualHelper.get_cell_y(row, col))
	return cell_center(row, col)


static func get_entity_ground_y(grid: Node, row: int, world_x: float) -> float:
	var r: int = clampi(row, 0, GridManager.ROWS - 1)
	if WaterUnitVisualHelper.is_waterpark_roof(grid):
		return WaterUnitVisualHelper.get_ground_y(r, world_x)
	if is_roof_active(grid):
		return ROOF_START_Y + (float(r) + 0.5) * ROOF_CELL_H + get_slope_y(world_x)
	return GridManager.GRID_START_Y + (float(r) + 0.5) * GridManager.CELL_SIZE.y


static func world_col(grid: Node, world_x: float) -> int:
	if is_roof_active(grid):
		return int(floor((world_x - ROOF_START_X) / ROOF_CELL_W))
	return int(floor((world_x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x))


static func world_to_grid(world_pos: Vector2) -> Vector2i:
	var col: int = clampi(int((world_pos.x - ROOF_START_X) / ROOF_CELL_W), 0, GridManager.COLS - 1)
	var adj_y: float = world_pos.y - get_slope_y(world_pos.x)
	var row: int = clampi(int((adj_y - ROOF_START_Y) / ROOF_CELL_H), 0, GridManager.ROWS - 1)
	return Vector2i(col, row)


static func world_to_grid_for(grid: Node, world_pos: Vector2) -> Vector2i:
	if WaterUnitVisualHelper.is_waterpark_roof(grid):
		var col: int = clampi(int((world_pos.x - ROOF_START_X) / ROOF_CELL_W), 0, GridManager.COLS - 1)
		return Vector2i(col, WaterUnitVisualHelper.pick_closest_row(col, world_pos.y))
	return world_to_grid(world_pos)


static func is_in_lawn(world_pos: Vector2) -> bool:
	var max_x: float = ROOF_START_X + float(GridManager.COLS) * ROOF_CELL_W
	if world_pos.x < ROOF_START_X or world_pos.x >= max_x:
		return false
	var sy: float = get_slope_y(world_pos.x)
	var min_y: float = ROOF_START_Y + sy
	var max_y: float = min_y + float(GridManager.ROWS) * ROOF_CELL_H
	return world_pos.y >= min_y and world_pos.y < max_y


static func is_in_lawn_for(grid: Node, pos: Vector2) -> bool:
	if is_roof_active(grid):
		return is_in_lawn(pos)
	var max_x: float = GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x
	var max_y: float = GridManager.GRID_START_Y + float(GridManager.ROWS) * GridManager.CELL_SIZE.y
	return pos.x >= GridManager.GRID_START_X and pos.x < max_x and pos.y >= GridManager.GRID_START_Y and pos.y < max_y


static func get_cell_quad(row: int, col: int, inset: float = 0.0) -> PackedVector2Array:
	var x0: float = ROOF_START_X + float(col) * ROOF_CELL_W + inset
	var x1: float = ROOF_START_X + float(col + 1) * ROOF_CELL_W - inset
	var y0l: float = ROOF_START_Y + float(row) * ROOF_CELL_H + get_slope_y(x0) + inset
	var y0r: float = ROOF_START_Y + float(row) * ROOF_CELL_H + get_slope_y(x1) + inset
	var y1r: float = ROOF_START_Y + float(row + 1) * ROOF_CELL_H + get_slope_y(x1) - inset
	var y1l: float = ROOF_START_Y + float(row + 1) * ROOF_CELL_H + get_slope_y(x0) - inset
	return PackedVector2Array([Vector2(x0, y0l), Vector2(x1, y0r), Vector2(x1, y1r), Vector2(x0, y1l)])


static func get_lane_poly(row: int, inset_y: float = 4.0) -> PackedVector2Array:
	var r: int = clampi(row, 0, GridManager.ROWS - 1)
	var x0: float = ROOF_START_X
	var xm: float = RIDGE_X
	var x1: float = RIGHT_RIDGE_X
	var y_top_0: float = ROOF_START_Y + float(r) * ROOF_CELL_H + get_slope_y(x0) + inset_y
	var y_top_m: float = ROOF_START_Y + float(r) * ROOF_CELL_H + inset_y
	var y_top_1: float = y_top_m
	var h: float = ROOF_CELL_H - inset_y * 2.0
	return PackedVector2Array([
		Vector2(x0, y_top_0), Vector2(xm, y_top_m), Vector2(x1, y_top_1),
		Vector2(x1, y_top_1 + h), Vector2(xm, y_top_m + h), Vector2(x0, y_top_0 + h),
	])


static func get_mower_rest_pos(grid: Node, row: int) -> Vector2:
	if WaterUnitVisualHelper.is_waterpark_roof(grid):
		return WaterUnitVisualHelper.get_mower_pos(row)
	if is_roof_active(grid):
		var cy: float = ROOF_START_Y + (float(row) + 0.5) * ROOF_CELL_H + get_slope_y(MOWER_REST_X) + 4.0
		return Vector2(MOWER_REST_X, minf(MOWER_MAX_Y, cy))
	return Vector2(130.0, GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5 + 8.0)


static func get_mower_trigger_x(grid: Node) -> float:
	return MOWER_TRIGGER_X if is_roof_active(grid) else 156.0


static func sync_entity_y(entity: Node2D, grid: Node, row: int) -> void:
	if entity != null and is_roof_active(grid):
		entity.position.y = get_entity_ground_y(grid, row, entity.position.x)


static func sync_straight_projectile_y(proj: Node2D, grid: Node, prev_x: float) -> void:
	if proj != null and is_roof_active(grid):
		proj.position.y += get_slope_y(proj.position.x) - get_slope_y(prev_x)


static func is_straight_proj_blocked_by_roof(grid: Node, row: int, launch_x: float, curr_x: float, proj_y: float) -> bool:
	if not is_roof_active(grid) or curr_x <= launch_x:
		return false
	var launch_gy: float = get_entity_ground_y(grid, row, launch_x)
	var curr_gy: float = get_entity_ground_y(grid, row, curr_x)
	if curr_gy >= launch_gy - 1.0:
		return false
	return proj_y >= curr_gy + ROOF_FLOOR_OFFSET


static func find_roof_block_x(grid: Node, row: int, from_x: float, to_x: float, proj_y: float, launch_x: float) -> float:
	if not is_straight_proj_blocked_by_roof(grid, row, launch_x, to_x, proj_y):
		return INF
	if is_straight_proj_blocked_by_roof(grid, row, launch_x, from_x, proj_y):
		return from_x
	var lo: float = from_x
	var hi: float = to_x
	for _i in range(6):
		var mid: float = (lo + hi) * 0.5
		if is_straight_proj_blocked_by_roof(grid, row, launch_x, mid, proj_y):
			hi = mid
		else:
			lo = mid
	return hi


static func is_straight_shot_blocked_to_pos(grid: Node, row: int, muzzle_pos: Vector2, target_x: float) -> bool:
	if not is_roof_active(grid) or target_x <= muzzle_pos.x:
		return false
	var samples: Array[float] = [RIDGE_X, ROOF_START_X + 5.5 * ROOF_CELL_W, target_x]
	for sx: float in samples:
		if sx > muzzle_pos.x and sx <= target_x and is_straight_proj_blocked_by_roof(grid, row, muzzle_pos.x, sx, muzzle_pos.y):
			return true
	return false


static func sync_grid_cells(grid: GridManager) -> void:
	if grid == null:
		return
	var roof: bool = grid.is_roof_layout
	for c_v: Variant in grid.cells:
		var cell: Cell = c_v as Cell
		if cell == null:
			continue
		cell.position = grid.grid_to_world(cell.grid_pos.y, cell.grid_pos.x)
		sync_cell_visual(cell, roof)
		cell._sync_slot_layout()
	var parent: Node = grid.get_parent()
	if parent != null:
		for child: Node in parent.get_children():
			if child.has_signal("mower_triggered") and not bool(child.get("is_running")):
				(child as Node2D).position = get_mower_rest_pos(grid, int(child.get("row")))


static func sync_cell_visual(cell: Cell, roof: bool) -> void:
	if cell == null:
		return
	var h_ratio: float = (ROOF_CELL_H / BASE_CELL_H) if roof else 1.0
	var is_sloped: bool = roof and cell.grid_pos.x < 5
	var slope_y: float = -LEFT_SLOPE if is_sloped else 0.0
	if cell.background != null:
		cell.background.offset_top = -51.0 if roof else -56.0
		cell.background.offset_bottom = 51.0 if roof else 56.0
	if cell.highlight != null:
		cell.highlight.offset_top = -51.0 if roof else -56.0
		cell.highlight.offset_bottom = 51.0 if roof else 56.0
	var cs: CollisionShape2D = cell.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null:
		cs.scale = Vector2(1.0, h_ratio)
	var ts: Sprite2D = cell.get_node_or_null("TileBrickSprite") as Sprite2D
	if ts != null:
		ts.transform = Transform2D(Vector2(1.0, slope_y), Vector2(0.0, h_ratio), Vector2.ZERO)
