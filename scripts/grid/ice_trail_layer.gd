extends Node2D
class_name IceTrailLayer

## 原版 PvZ1 风格连续冰道渲染层：使用无缝 ice.png + ice_cap.png 合并绘制每行冰道与冰车实时延伸尾迹

const ICE_TEX_PATH := "res://assets/pvz/zombies/zomboni/ice.png"
const ICE_CAP_TEX_PATH := "res://assets/pvz/zombies/zomboni/ice_cap.png"
const ICE_HEIGHT := 82.0
const ICE_Y_OFFSET := 4.0
const CAP_OVERLAP_PX := 12.0

var grid_ref: GridManager = null
var row_trail_left_x: Array[float] = []
var row_trail_right_x: Array[float] = []
var row_heavy_left_x: Array[float] = []
var row_heavy_right_x: Array[float] = []
var _ice_tex: Texture2D = null
var _cap_tex: Texture2D = null
var _dirty: bool = true


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 0
	_load_textures()
	_ensure_arrays()
	queue_redraw()


func _load_textures() -> void:
	if _ice_tex == null and ResourceLoader.exists(ICE_TEX_PATH):
		_ice_tex = load(ICE_TEX_PATH) as Texture2D
	if _cap_tex == null and ResourceLoader.exists(ICE_CAP_TEX_PATH):
		_cap_tex = load(ICE_CAP_TEX_PATH) as Texture2D


func _ensure_arrays() -> void:
	if row_trail_left_x.size() != GridManager.ROWS:
		row_trail_left_x.resize(GridManager.ROWS)
		row_trail_right_x.resize(GridManager.ROWS)
		row_heavy_left_x.resize(GridManager.ROWS)
		row_heavy_right_x.resize(GridManager.ROWS)
		for r in range(GridManager.ROWS):
			row_trail_left_x[r] = -1.0
			row_trail_right_x[r] = -1.0
			row_heavy_left_x[r] = -1.0
			row_heavy_right_x[r] = -1.0


func setup(grid: GridManager) -> void:
	grid_ref = grid
	_ensure_arrays()
	mark_dirty()


func mark_dirty() -> void:
	_dirty = true
	queue_redraw()


func extend_row_trail(row: int, left_x: float, right_x: float = -1.0) -> void:
	if row < 0 or row >= GridManager.ROWS:
		return
	_ensure_arrays()
	var lawn_right := GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x
	var eff_right := lawn_right if right_x < 0.0 else minf(lawn_right, right_x)
	var min_left := GridManager.GRID_START_X + 2.0 * GridManager.CELL_SIZE.x
	var eff_left := clampf(left_x, min_left, eff_right)
	if eff_right - eff_left < 1.0:
		return
	var cur_l := row_trail_left_x[row]
	var cur_r := row_trail_right_x[row]
	var changed := false
	if cur_l < 0.0 or eff_left < cur_l - 0.5:
		row_trail_left_x[row] = eff_left
		changed = true
	if cur_r < 0.0 or eff_right > cur_r + 0.5:
		row_trail_right_x[row] = eff_right
		changed = true
	if changed:
		mark_dirty()


func extend_row_heavy_trail(row: int, left_x: float, right_x: float = -1.0) -> void:
	if row < 0 or row >= GridManager.ROWS:
		return
	_ensure_arrays()
	var lawn_right := GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x
	var eff_right := lawn_right if right_x < 0.0 else minf(lawn_right, right_x)
	var min_left := GridManager.GRID_START_X + 2.0 * GridManager.CELL_SIZE.x
	var eff_left := clampf(left_x, min_left, eff_right)
	if eff_right - eff_left < 1.0:
		return
	var changed := false
	if row_heavy_left_x[row] < 0.0 or eff_left < row_heavy_left_x[row] - 0.5:
		row_heavy_left_x[row] = eff_left
		changed = true
	if row_heavy_right_x[row] < 0.0 or eff_right > row_heavy_right_x[row] + 0.5:
		row_heavy_right_x[row] = eff_right
		changed = true
	if changed:
		extend_row_trail(row, eff_left, eff_right)
		mark_dirty()


func clear_row_trail(row: int) -> void:
	if row < 0 or row >= GridManager.ROWS:
		return
	_ensure_arrays()
	if row_trail_left_x[row] >= 0.0 or row_trail_right_x[row] >= 0.0 or row_heavy_left_x[row] >= 0.0:
		row_trail_left_x[row] = -1.0
		row_trail_right_x[row] = -1.0
		row_heavy_left_x[row] = -1.0
		row_heavy_right_x[row] = -1.0
		mark_dirty()


func clear_all_trails() -> void:
	_ensure_arrays()
	for r in range(GridManager.ROWS):
		row_trail_left_x[r] = -1.0
		row_trail_right_x[r] = -1.0
		row_heavy_left_x[r] = -1.0
		row_heavy_right_x[r] = -1.0
	mark_dirty()


func get_row_segments(row: int) -> Array[Vector2]:
	var raw: Array[Vector2] = []
	if grid_ref != null:
		var seg_start := -1.0
		var seg_end := -1.0
		var is_lake := FrozenLakeService.is_active(grid_ref)
		for c in range(GridManager.COLS):
			var cell := grid_ref.get_cell(row, c)
			var skip_lake := is_lake and FrozenLakeService.is_lake_coord(row, c)
			if cell != null and cell.terrain_type == TerrainRule.TerrainType.ICE and not skip_lake:
				var cl := GridManager.GRID_START_X + float(c) * GridManager.CELL_SIZE.x
				var cr := cl + GridManager.CELL_SIZE.x
				if seg_start < 0.0:
					seg_start = cl
					seg_end = cr
				else:
					seg_end = cr
			elif seg_start >= 0.0:
				raw.append(Vector2(seg_start, seg_end))
				seg_start = -1.0
		if seg_start >= 0.0:
			raw.append(Vector2(seg_start, seg_end))
	_ensure_arrays()
	if row >= 0 and row < GridManager.ROWS and row_trail_left_x[row] >= 0.0:
		raw.append(Vector2(row_trail_left_x[row], row_trail_right_x[row]))
	if raw.size() <= 1:
		return raw
	raw.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var merged: Array[Vector2] = [raw[0]]
	for i in range(1, raw.size()):
		var prev := merged[merged.size() - 1]
		var cur := raw[i]
		if cur.x <= prev.y + 1.5:
			merged[merged.size() - 1] = Vector2(prev.x, maxf(prev.y, cur.y))
		else:
			merged.append(cur)
	return merged


func _draw() -> void:
	_dirty = false
	_load_textures()
	if _ice_tex == null or grid_ref == null:
		return
	var tex_h := float(_ice_tex.get_height())
	var scale_xy := ICE_HEIGHT / maxf(1.0, tex_h)
	var tile_w := float(_ice_tex.get_width()) * scale_xy
	var cap_w := float(_cap_tex.get_width()) * scale_xy if _cap_tex != null else 0.0
	var lawn_right := GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x
	for r in range(GridManager.ROWS):
		var segs := get_row_segments(r)
		if segs.is_empty():
			continue
		var row_cy := GridManager.GRID_START_Y + float(r) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
		var y_top := row_cy - ICE_HEIGHT * 0.5 + ICE_Y_OFFSET
		for seg in segs:
			var x_l := seg.x
			var x_r := seg.y
			var w := x_r - x_l
			if w <= 0.5:
				continue
			var src_x := fposmod(x_l - GridManager.GRID_START_X, tile_w) / scale_xy
			var src_w := w / scale_xy
			draw_texture_rect_region(_ice_tex, Rect2(x_l, y_top, w, ICE_HEIGHT), Rect2(src_x, 0.0, src_w, tex_h))
			if _cap_tex != null:
				draw_texture_rect(_cap_tex, Rect2(x_l - CAP_OVERLAP_PX * scale_xy, y_top, cap_w, ICE_HEIGHT), false)
				if x_r < lawn_right - 2.0:
					draw_set_transform(Vector2(x_r + CAP_OVERLAP_PX * scale_xy, y_top), 0.0, Vector2(-1.0, 1.0))
					draw_texture_rect(_cap_tex, Rect2(0.0, 0.0, cap_w, ICE_HEIGHT), false)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if r < row_heavy_left_x.size() and row_heavy_left_x[r] >= 0.0:
			_draw_heavy_grooves(row_heavy_left_x[r], row_heavy_right_x[r], y_top)


func _draw_heavy_grooves(x_l: float, x_r: float, y_top: float) -> void:
	var w := x_r - x_l
	if w <= 2.0:
		return
	# 重型压路机双道压实凹辙 + 外侧白霜压边（与普通冰车平滑冰道区分）
	draw_rect(Rect2(x_l, y_top + 1.0, w, ICE_HEIGHT - 2.0), Color(0.24, 0.56, 0.84, 0.16))
	draw_rect(Rect2(x_l, y_top + 3.0, w, 4.0), Color(0.90, 0.98, 1.0, 0.62))
	draw_rect(Rect2(x_l, y_top + ICE_HEIGHT - 7.0, w, 4.0), Color(0.90, 0.98, 1.0, 0.62))
	for gy in [y_top + 18.0, y_top + ICE_HEIGHT - 28.0]:
		draw_rect(Rect2(x_l, gy, w, 10.0), Color(0.14, 0.36, 0.62, 0.30))
		draw_rect(Rect2(x_l, gy + 1.5, w, 2.5), Color(0.84, 0.96, 1.0, 0.45))
	var step := 44.0
	var start_x := ceilf(x_l / step) * step
	var tx := start_x
	while tx < x_r - 6.0:
		draw_line(Vector2(tx, y_top + 18.0), Vector2(tx + 5.0, y_top + 28.0), Color(0.12, 0.30, 0.54, 0.34), 2.0)
		draw_line(Vector2(tx, y_top + ICE_HEIGHT - 28.0), Vector2(tx + 5.0, y_top + ICE_HEIGHT - 18.0), Color(0.12, 0.30, 0.54, 0.34), 2.0)
		tx += step


static func notify_from_cell(cell: Node, was_ice: bool, now_ice: bool) -> void:
	if cell == null or (not was_ice and not now_ice) or not cell.is_inside_tree():
		return
	var gm := cell.get_tree().get_first_node_in_group("grid_manager")
	if gm != null and gm.has_method("notify_ice_changed"):
		gm.call("notify_ice_changed")
