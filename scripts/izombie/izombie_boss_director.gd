extends RefCounted
class_name IZombieBossDirector

const TELEGRAPH_SEC: float = 2.5
const BOSS_DROPS: Array[String] = ["wallnut", "potato_mine", "snow_pea", "squash"]
const DROP_LABELS: Dictionary = {
	"wallnut": "坚果墙",
	"potato_mine": "土豆雷",
	"snow_pea": "寒冰射手",
	"squash": "窝瓜",
}

static var active: bool = false
static var dropped_count: int = 0
static var _pending: Array[Dictionary] = []


static func reset() -> void:
	for entry: Dictionary in _pending:
		var mv: Variant = entry.get("marker")
		if mv != null and is_instance_valid(mv):
			(mv as Node2D).queue_free()
	_pending.clear()
	active = false
	dropped_count = 0


static func begin_stage(_mgr: Node, is_boss: bool) -> void:
	reset()
	active = is_boss


static func has_pending_drops() -> bool:
	return active and not _pending.is_empty()


static func get_pending_count() -> int:
	return _pending.size()


static func on_brain_eaten(mgr: Node, brains_eaten_arr: Array[bool]) -> Dictionary:
	if not active or dropped_count >= BOSS_DROPS.size() or mgr == null:
		return {}
	var grid: GridManager = mgr.get("grid_manager") as GridManager
	if grid == null:
		return {}
	var target: Vector2i = _pick_drop_cell(grid, brains_eaten_arr)
	if target.x < 0 or target.y < 0:
		return {}
	var pid: String = BOSS_DROPS[dropped_count]
	dropped_count += 1
	var world_pos: Vector2 = grid.grid_to_world(target.y, target.x)
	var marker: Node2D = _create_marker(mgr, world_pos, pid)
	var entry: Dictionary = {
		"plant_id": pid,
		"row": target.y,
		"col": target.x,
		"timer": TELEGRAPH_SEC,
		"marker": marker,
	}
	_pending.append(entry)
	var hud: Node = mgr.get("hud") as Node
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "戴夫反击！%s 即将在第 %d 行空投！" % [str(DROP_LABELS.get(pid, pid)), target.y + 1], Color(1.0, 0.48, 0.34))
	return {"plant_id": pid, "row": target.y, "col": target.x}


static func _pick_drop_cell(grid: GridManager, brains_eaten_arr: Array[bool]) -> Vector2i:
	var best_row: int = -1
	var best_plants: int = 9999
	var best_col: int = -1
	for r: int in range(GridManager.ROWS):
		if r < brains_eaten_arr.size() and brains_eaten_arr[r]:
			continue
		if grid.get_terrain_at(r, 0) == TerrainRule.TerrainType.WATER:
			continue
		var free_col: int = -1
		for c: int in range(4, -1, -1):
			var cell: Cell = grid.get_cell(r, c)
			if cell != null and not cell.is_occupied and not cell.has_shell() and not _is_cell_pending(r, c):
				free_col = c
				break
		if free_col < 0:
			continue
		var cnt: int = grid.get_plants_in_row(r).size()
		if cnt < best_plants:
			best_plants = cnt
			best_row = r
			best_col = free_col
	return Vector2i(best_col, best_row)


static func _is_cell_pending(row: int, col: int) -> bool:
	for entry: Dictionary in _pending:
		if int(entry["row"]) == row and int(entry["col"]) == col:
			return true
	return false


static func _create_marker(mgr: Node, pos: Vector2, pid: String) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = "BossDropMarker_%s" % pid
	root.position = pos
	root.z_index = 22
	var lbl: Label = Label.new()
	lbl.position = Vector2(-46.0, -48.0)
	lbl.size = Vector2(92.0, 22.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "空投:%s" % str(DROP_LABELS.get(pid, pid))
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	lbl.add_theme_color_override("font_outline_color", Color(0.25, 0.04, 0.04, 0.95))
	lbl.add_theme_constant_override("outline_size", 2)
	root.add_child(lbl)
	mgr.add_child(root)
	FeedbackFX.spawn_ring_burst(mgr, pos, Color(1.0, 0.36, 0.24, 0.85), 54.0, 0.45)
	return root


static func tick(mgr: Node, delta: float) -> void:
	if not active or _pending.is_empty() or mgr == null:
		return
	var grid: GridManager = mgr.get("grid_manager") as GridManager
	var cache: Dictionary = mgr.get("_plant_scene_cache") as Dictionary
	if grid == null or cache == null:
		return
	for i: int in range(_pending.size() - 1, -1, -1):
		var entry: Dictionary = _pending[i]
		var rem: float = float(entry["timer"]) - delta
		entry["timer"] = rem
		if rem > 0.0:
			var mkv: Variant = entry.get("marker")
			if mkv != null and is_instance_valid(mkv):
				var s: float = 0.92 + 0.14 * absf(sin(rem * 9.0))
				(mkv as Node2D).scale = Vector2(s, s)
			continue
		var mv2: Variant = entry.get("marker")
		if mv2 != null and is_instance_valid(mv2):
			(mv2 as Node2D).queue_free()
		var pid: String = str(entry["plant_id"])
		var row: int = int(entry["row"])
		var col: int = int(entry["col"])
		_pending.remove_at(i)
		var cell: Cell = grid.get_cell(row, col)
		if cell == null or cell.is_occupied:
			continue
		var spawned: Node = IZombieBoardHelper.spawn_board_plant(mgr, grid, cache, pid, row, col)
		if spawned != null:
			var pos: Vector2 = grid.grid_to_world(row, col)
			FeedbackFX.spawn_ring_burst(mgr, pos, Color(1.0, 0.72, 0.28, 0.92), 68.0, 0.34)
			Sfx.play("grave_rumble", 0.08, -3.0)
