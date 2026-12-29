extends Node2D
class_name BossPatrolZoneOverlay

## Boss 远程/阵地徘徊活动纵深带 (z=-1)：仅进场前 2.8s 或悬停/点击血条时柔和显影，强攻红闪后消失

const ENTER_SHOW_SEC: float = 2.8
const STRONG_FLASH_SEC: float = 0.40

var _zones: Dictionary = {}


static func ensure(parent: Node) -> BossPatrolZoneOverlay:
	if parent == null or not is_instance_valid(parent): return null
	var existing: BossPatrolZoneOverlay = parent.get_node_or_null("BossPatrolZoneOverlay") as BossPatrolZoneOverlay
	if existing != null: return existing
	var layer: BossPatrolZoneOverlay = BossPatrolZoneOverlay.new()
	layer.name = "BossPatrolZoneOverlay"
	parent.add_child(layer)
	return layer


func _ready() -> void:
	z_index = -1
	set_process(false)


func _exit_tree() -> void:
	_zones.clear()


func on_patrol_entered(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb) or not BossPatrolHelper.is_patrol_boss(zb) or BossPatrolHelper.is_strong_push(zb): return
	var iid: int = zb.get_instance_id()
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	var ph: int = ctrl.get_phase() if ctrl != null else 1
	var b: Vector2 = BossPatrolPlanner.get_patrol_bounds(zb, ph)
	var col: Color = Color(0.76, 0.44, 0.98) if (zb.zombie_data != null and zb.zombie_data.zombie_id == "pansidong_queen") else Color(0.36, 0.92, 0.96)
	_zones[iid] = {"min_x": b.x - 50.0, "max_x": b.y + 50.0, "col": col, "rem": ENTER_SHOW_SEC, "dur": ENTER_SHOW_SEC, "flash": false}
	set_process(true)
	if DisplayServer.get_name() != "headless": queue_redraw()


func pulse_inspect(zb: ZombieBase, dur: float = 2.5) -> void:
	if zb == null or not is_instance_valid(zb) or not BossPatrolHelper.is_patrol_boss(zb) or BossPatrolHelper.is_strong_push(zb): return
	var iid: int = zb.get_instance_id()
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	var ph: int = ctrl.get_phase() if ctrl != null else 1
	var b: Vector2 = BossPatrolPlanner.get_patrol_bounds(zb, ph)
	var col: Color = Color(0.76, 0.44, 0.98) if (zb.zombie_data != null and zb.zombie_data.zombie_id == "pansidong_queen") else Color(0.36, 0.92, 0.96)
	_zones[iid] = {"min_x": b.x - 50.0, "max_x": b.y + 50.0, "col": col, "rem": dur, "dur": dur, "flash": false}
	set_process(true)
	if DisplayServer.get_name() != "headless": queue_redraw()


func on_strong_push(zb: ZombieBase) -> void:
	if zb == null: return
	var iid: int = zb.get_instance_id()
	if not _zones.has(iid):
		var b: Vector2 = BossPatrolPlanner.get_patrol_bounds(zb, 2)
		_zones[iid] = {"min_x": b.x - 50.0, "max_x": b.y + 50.0, "col": Color(1.0, 0.30, 0.22), "rem": STRONG_FLASH_SEC, "dur": STRONG_FLASH_SEC, "flash": true}
	else:
		var z: Dictionary = _zones[iid] as Dictionary
		z["col"] = Color(1.0, 0.30, 0.22); z["rem"] = STRONG_FLASH_SEC; z["dur"] = STRONG_FLASH_SEC; z["flash"] = true
	set_process(true)
	if DisplayServer.get_name() != "headless": queue_redraw()


func is_showing(zb: ZombieBase) -> bool:
	if zb == null: return false
	var iid: int = zb.get_instance_id()
	return _zones.has(iid) and float((_zones[iid] as Dictionary).get("rem", 0.0)) > 0.0


func _process(delta: float) -> void:
	if _zones.is_empty(): set_process(false); return
	var dt: float = delta / maxf(0.05, Engine.time_scale)
	var expired: Array[int] = []
	for k: Variant in _zones.keys():
		var z: Dictionary = _zones[k] as Dictionary
		var rem: float = float(z["rem"]) - dt
		z["rem"] = rem
		if rem <= 0.0: expired.append(int(k))
	for k: int in expired: _zones.erase(k)
	if _zones.is_empty(): set_process(false)
	if DisplayServer.get_name() != "headless": queue_redraw()


func _draw() -> void:
	if DisplayServer.get_name() == "headless" or _zones.is_empty(): return
	var top_y: float = GridManager.GRID_START_Y
	var total_h: float = float(GridManager.ROWS) * GridManager.CELL_SIZE.y
	var rm: float = 0.60 if BossCinematicDirector.reduced_motion else 1.0
	for z_v: Variant in _zones.values():
		var z: Dictionary = z_v as Dictionary
		var dur: float = maxf(0.1, float(z["dur"]))
		var rem: float = maxf(0.0, float(z["rem"]))
		var u: float = rem / dur
		var fade: float = clampf(u * 2.0, 0.0, 1.0) * rm
		var col: Color = z["col"] as Color
		var x0: float = float(z["min_x"])
		var x1: float = float(z["max_x"])
		var fill_a: float = (0.14 if bool(z["flash"]) else 0.075) * fade
		var line_a: float = (0.65 if bool(z["flash"]) else 0.40) * fade
		draw_rect(Rect2(x0, top_y, x1 - x0, total_h), Color(col.r, col.g, col.b, fill_a))
		for vx: float in [x0, x1]:
			var yy: float = top_y + 6.0
			while yy < top_y + total_h - 6.0:
				draw_line(Vector2(vx, yy), Vector2(vx, minf(yy + 18.0, top_y + total_h - 4.0)), Color(col.r, col.g, col.b, line_a), 2.5, true)
				yy += 30.0
