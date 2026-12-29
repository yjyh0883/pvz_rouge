extends Node2D
class_name BossTelegraphLayer

## Boss 攻击范围预警层：底层半透明斜纹填充 (z=-1) + 顶层镂空描边/角标/箭标 (z=5)，绝不遮挡植物与僵尸主体

var _entries: Dictionary = {}
var _border_layer: _BorderDraw = null
var _t: float = 0.0


class _BorderDraw extends Node2D:
	var owner_layer: BossTelegraphLayer = null
	func _draw() -> void:
		if owner_layer != null and is_instance_valid(owner_layer):
			owner_layer._draw_borders(self)


static func ensure(parent: Node) -> BossTelegraphLayer:
	if parent == null or not is_instance_valid(parent):
		return null
	var existing := parent.get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
	if existing != null:
		return existing
	var layer := BossTelegraphLayer.new()
	layer.name = "BossTelegraphLayer"
	parent.add_child(layer)
	return layer


func _ready() -> void:
	z_index = -1
	_border_layer = _BorderDraw.new()
	_border_layer.name = "BossTelegraphBorders"
	_border_layer.z_index = 5
	_border_layer.owner_layer = self
	add_child(_border_layer)
	set_process(false)


func _exit_tree() -> void:
	if _border_layer != null and is_instance_valid(_border_layer):
		_border_layer.owner_layer = null
	_border_layer = null
	_entries.clear()


func begin_telegraph(owner_id: int, spec: Dictionary) -> void:
	var d := spec.duplicate(true)
	d["progress"] = clampf(float(d.get("progress", 0.0)), 0.0, 1.0)
	_entries[owner_id] = d
	set_process(true)
	_refresh_draw()


func update_progress(owner_id: int, progress: float) -> void:
	if not _entries.has(owner_id):
		return
	var d := _entries[owner_id] as Dictionary
	d["progress"] = clampf(progress, 0.0, 1.0)
	_refresh_draw()


func clear_owner(owner_id: int) -> void:
	if _entries.erase(owner_id):
		if _entries.is_empty():
			set_process(false)
		_refresh_draw()


func clear_cell(cell: Vector2i) -> void:
	var changed := false
	for k in _entries.keys():
		var d := _entries[k] as Dictionary
		if str(d.get("shape", "")) != "cells":
			continue
		var cells: Array = d.get("cells", []) as Array
		if cell in cells:
			cells.erase(cell)
			d["cells"] = cells
			changed = true
			if cells.is_empty():
				_entries.erase(k)
	if changed:
		if _entries.is_empty():
			set_process(false)
		_refresh_draw()


func has_owner(owner_id: int) -> bool:
	return _entries.has(owner_id)


func get_entry(owner_id: int) -> Dictionary:
	return (_entries[owner_id] as Dictionary).duplicate(true) if _entries.has(owner_id) else {}


func get_active_count() -> int:
	return _entries.size()


func _process(delta: float) -> void:
	if _entries.is_empty():
		set_process(false)
		return
	_t += delta / maxf(0.05, Engine.time_scale)
	_refresh_draw()


func _refresh_draw() -> void:
	if DisplayServer.get_name() == "headless":
		return
	queue_redraw()
	if _border_layer != null and is_instance_valid(_border_layer):
		_border_layer.queue_redraw()


func _is_roof() -> bool:
	var p := get_parent()
	return p != null and RoofLayoutHelper.is_roof_active(p.get("grid_manager") as Node)


func _cell_rect(cell: Vector2i) -> Rect2:
	var cs := GridManager.CELL_SIZE
	var top_left := Vector2(GridManager.GRID_START_X + float(cell.x) * cs.x, GridManager.GRID_START_Y + float(cell.y) * cs.y)
	return Rect2(top_left + Vector2(3.0, 3.0), cs - Vector2(6.0, 6.0))


func _draw() -> void:
	if DisplayServer.get_name() == "headless" or _entries.is_empty():
		return
	var roof := _is_roof()
	for d_v in _entries.values():
		var d := d_v as Dictionary
		var shape := str(d.get("shape", "cells"))
		var col := d.get("color", Color(1.0, 0.28, 0.16, 1.0)) as Color
		var prog := clampf(float(d.get("progress", 0.0)), 0.0, 1.0)
		var pulse := 0.85 + 0.15 * sin(_t * (10.0 + float(int(d.get("phase", 1))) * 3.5))
		match shape:
			"cells":
				for c_v in (d.get("cells", []) as Array):
					var gp := c_v as Vector2i
					if roof:
						draw_colored_polygon(RoofLayoutHelper.get_cell_quad(gp.y, gp.x, 3.0), Color(col.r, col.g, col.b, (0.20 + 0.16 * prog) * pulse))
					else:
						var r := _cell_rect(gp)
						draw_rect(r, Color(col.r, col.g, col.b, 0.18 * pulse))
						var fill_h := r.size.y * prog
						draw_rect(Rect2(r.position.x, r.position.y + r.size.y - fill_h, r.size.x, fill_h), Color(col.r, col.g, col.b, 0.24 + 0.18 * prog))
						_draw_stripes(r, Color(col.r, col.g, col.b, 0.20), 16.0)
			"lane":
				var row := clampi(int(d.get("row", 2)), 0, GridManager.ROWS - 1)
				if roof:
					draw_colored_polygon(RoofLayoutHelper.get_lane_poly(row, 4.0), Color(col.r, col.g, col.b, (0.18 + 0.12 * prog) * pulse))
				else:
					var lw := float(GridManager.COLS) * GridManager.CELL_SIZE.x
					var r := Rect2(Vector2(GridManager.GRID_START_X, GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + 4.0), Vector2(lw, GridManager.CELL_SIZE.y - 8.0))
					draw_rect(r, Color(col.r, col.g, col.b, 0.17 * pulse))
					var fw := r.size.x * prog
					draw_rect(Rect2(r.position.x + r.size.x - fw, r.position.y, fw, r.size.y), Color(col.r, col.g, col.b, 0.22 + 0.14 * prog))
			"circle":
				var ctr := d.get("center", Vector2(640.0, 360.0)) as Vector2
				var rad := maxf(24.0, float(d.get("radius", 120.0)))
				draw_circle(ctr, rad, Color(col.r, col.g, col.b, 0.15 * pulse))
				draw_circle(ctr, rad * maxf(0.10, prog), Color(col.r, col.g, col.b, 0.20 + 0.16 * prog))
			"target_cell":
				var gp := d.get("cell", Vector2i(5, 2)) as Vector2i
				if roof: draw_colored_polygon(RoofLayoutHelper.get_cell_quad(gp.y, gp.x, 3.0), Color(col.r, col.g, col.b, (0.20 + 0.16 * prog) * pulse))
				else:
					var r := _cell_rect(gp)
					draw_rect(r, Color(col.r, col.g, col.b, (0.14 + 0.14 * prog) * pulse))
					draw_circle(r.get_center(), lerpf(38.0, 14.0, prog), Color(col.r, col.g, col.b, 0.18 + 0.18 * prog))
			"line":
				var o := d.get("origin", Vector2.ZERO) as Vector2
				var dst := d.get("dest", Vector2.ZERO) as Vector2
				draw_line(o, dst, Color(col.r, col.g, col.b, 0.28 + 0.22 * prog), 10.0, true)
				draw_circle(dst, 24.0 + (1.0 - prog) * 18.0, Color(col.r, col.g, col.b, 0.22))


func _draw_borders(canvas: Node2D) -> void:
	if DisplayServer.get_name() == "headless" or _entries.is_empty():
		return
	var ink := Color(0.10, 0.04, 0.03, 0.90)
	var roof := _is_roof()
	for d_v in _entries.values():
		var d := d_v as Dictionary
		var shape := str(d.get("shape", "cells"))
		var col := d.get("color", Color(1.0, 0.28, 0.16, 1.0)) as Color
		var prog := clampf(float(d.get("progress", 0.0)), 0.0, 1.0)
		var urgent := prog >= 0.80 and sin(_t * 32.0) > 0.0
		var edge := Color(1.0, 0.96, 0.84, 0.98) if urgent else Color(col.r, col.g, col.b, 0.92)
		var w := 3.2 + float(int(d.get("phase", 1)) - 1) * 0.7
		match shape:
			"cells":
				for c_v in (d.get("cells", []) as Array):
					var gp := c_v as Vector2i
					if roof:
						var q := RoofLayoutHelper.get_cell_quad(gp.y, gp.x, 3.0)
						var closed := PackedVector2Array([q[0], q[1], q[2], q[3], q[0]])
						canvas.draw_polyline(closed, ink, w + 2.0)
						canvas.draw_polyline(closed, edge, w)
					else:
						var r := _cell_rect(gp)
						canvas.draw_rect(r, ink, false, w + 2.0)
						canvas.draw_rect(r, edge, false, w)
						_draw_corners(canvas, r, edge, 12.0, w)
			"lane":
				var row := clampi(int(d.get("row", 2)), 0, GridManager.ROWS - 1)
				if roof:
					var lp := RoofLayoutHelper.get_lane_poly(row, 4.0)
					var lclosed := PackedVector2Array([lp[0], lp[1], lp[2], lp[3], lp[4], lp[5], lp[0]])
					canvas.draw_polyline(lclosed, ink, w + 2.0)
					canvas.draw_polyline(lclosed, edge, w)
				else:
					var lw := float(GridManager.COLS) * GridManager.CELL_SIZE.x
					var r := Rect2(Vector2(GridManager.GRID_START_X, GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + 4.0), Vector2(lw, GridManager.CELL_SIZE.y - 8.0))
					canvas.draw_rect(r, ink, false, w + 2.0)
					canvas.draw_rect(r, edge, false, w)
					var cy := r.position.y + r.size.y * 0.5
					var scroll := fmod(_t * 220.0, 96.0)
					for k in range(6):
						var ax := r.position.x + lw - 48.0 - float(k) * 118.0 - scroll * 0.45
						if ax > r.position.x + 24.0 and ax < r.end.x - 16.0:
							canvas.draw_polyline(PackedVector2Array([Vector2(ax + 14.0, cy - 16.0), Vector2(ax, cy), Vector2(ax + 14.0, cy + 16.0)]), edge, 4.0, true)
			"circle":
				var ctr := d.get("center", Vector2(640.0, 360.0)) as Vector2
				var rad := maxf(24.0, float(d.get("radius", 120.0)))
				canvas.draw_arc(ctr, rad, 0.0, TAU, 40, ink, w + 2.2)
				canvas.draw_arc(ctr, rad, 0.0, TAU, 40, edge, w)
				canvas.draw_arc(ctr, rad * maxf(0.15, prog), 0.0, TAU, 36, Color(1.0, 0.96, 0.80, 0.72), 2.0)
			"target_cell":
				var gp := d.get("cell", Vector2i(5, 2)) as Vector2i
				var r := _cell_rect(gp)
				var ctr := r.get_center()
				var style := str(d.get("style", "silk"))
				if roof:
					var q := RoofLayoutHelper.get_cell_quad(gp.y, gp.x, 3.0); var closed := PackedVector2Array([q[0], q[1], q[2], q[3], q[0]])
					canvas.draw_polyline(closed, ink, w + 2.0); canvas.draw_polyline(closed, edge, w)
				else:
					canvas.draw_rect(r, ink, false, w + 1.5); canvas.draw_rect(r, edge, false, w * 0.85); _draw_corners(canvas, r, edge, 14.0, w)
				var ring_r := lerpf(42.0, 16.0, prog)
				canvas.draw_arc(ctr, ring_r, 0.0, TAU, 28, ink, 4.8); canvas.draw_arc(ctr, ring_r, 0.0, TAU, 28, edge, 2.8)
				if style == "blade":
					canvas.draw_line(ctr + Vector2(-18.0, -14.0), ctr + Vector2(18.0, 14.0), edge, 3.4, true)
					canvas.draw_line(ctr + Vector2(18.0, -14.0), ctr + Vector2(-18.0, 14.0), edge, 3.4, true)
				elif style == "hammer":
					canvas.draw_arc(ctr, 26.0, 0.0, TAU, 16, Color(1.0, 0.92, 0.70, 0.85), 2.2)
				else:
					canvas.draw_circle(ctr, 5.5, edge)
			"line":
				var o := d.get("origin", Vector2.ZERO) as Vector2
				var dst := d.get("dest", Vector2.ZERO) as Vector2
				canvas.draw_line(o, dst, ink, 5.5, true)
				canvas.draw_line(o, dst, edge, 3.0, true)
				canvas.draw_arc(dst, 20.0 + (1.0 - prog) * 14.0, 0.0, TAU, 24, edge, 3.2)


func _draw_stripes(r: Rect2, col: Color, step: float) -> void:
	var x := r.position.x - r.size.y
	while x < r.end.x:
		var p1 := Vector2(maxf(r.position.x, x), r.end.y)
		var p2 := Vector2(minf(r.end.x, x + r.size.y), r.position.y)
		if p2.x > p1.x:
			draw_line(p1, p2, col, 3.0)
		x += step


func _draw_corners(canvas: Node2D, r: Rect2, col: Color, arm: float, w: float) -> void:
	var tl := r.position; var tr := Vector2(r.end.x, r.position.y)
	var bl := Vector2(r.position.x, r.end.y); var br := r.end
	canvas.draw_polyline(PackedVector2Array([tl + Vector2(0.0, arm), tl, tl + Vector2(arm, 0.0)]), col, w + 1.0)
	canvas.draw_polyline(PackedVector2Array([tr + Vector2(-arm, 0.0), tr, tr + Vector2(0.0, arm)]), col, w + 1.0)
	canvas.draw_polyline(PackedVector2Array([bl + Vector2(0.0, -arm), bl, bl + Vector2(arm, 0.0)]), col, w + 1.0)
	canvas.draw_polyline(PackedVector2Array([br + Vector2(-arm, 0.0), br, br + Vector2(0.0, -arm)]), col, w + 1.0)
