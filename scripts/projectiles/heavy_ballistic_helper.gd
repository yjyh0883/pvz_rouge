extends RefCounted
class_name HeavyBallisticHelper

## 直射重弹平射重力下坠物理器：保持直射姿态与火炬兼容性，按射程计算精确下坠重力，落地触发扬尘/破片/微重力区（零 Autoload 静态引用）


static func _get_lane_ground_y(proj: Node2D, lane_row: int, world_x: float) -> float:
	var tree: SceneTree = proj.get_tree() if proj.is_inside_tree() else null
	var grid: Node = tree.get_first_node_in_group("grid_manager") if tree != null else null
	if grid != null and RoofLayoutHelper.is_roof_active(grid):
		var col: int = clampi(RoofLayoutHelper.world_col(grid, world_x), 0, GridManager.COLS - 1)
		return RoofLayoutHelper.cell_center(lane_row, col).y + 28.0
	return GridManager.GRID_START_Y + float(lane_row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5 + 28.0


static func setup_straight_drop(proj: Node2D, plant: Node, target_range: float, weight_pct: float) -> void:
	if proj == null or not is_instance_valid(proj):
		return
	var lane_row: int = int(proj.get("row"))
	var gp_v: Variant = plant.get("grid_pos") if plant != null else null
	var plant_row: int = (gp_v as Vector2i).y if gp_v is Vector2i else lane_row
	var delay_t: float = 0.18 if (plant_row != lane_row) else 0.0
	var ground_y: float = _get_lane_ground_y(proj, lane_row, proj.position.x)
	var start_y: float = (ground_y - 38.0) if delay_t > 0.0 else proj.position.y
	var drop_h: float = maxf(24.0, ground_y - start_y)
	var vx: float = maxf(120.0, float(proj.get("speed")))
	var eff_r: float = maxf(140.0, target_range - vx * delay_t)
	var flight_t: float = eff_r / vx
	var gravity: float = (2.0 * drop_h) / maxf(0.04, flight_t * flight_t)
	proj.set_meta("_heavy_ballistic", {
		"vy": 0.0,
		"g": gravity,
		"ground_y": ground_y,
		"delay_t": delay_t,
		"weight": weight_pct,
		"range": target_range,
	})
	proj.set("max_travel", target_range + 90.0)


static func step_straight(proj: Node2D, dt: float) -> bool:
	if proj == null or not proj.has_meta("_heavy_ballistic"):
		return false
	var st: Dictionary = proj.get_meta("_heavy_ballistic") as Dictionary
	var delay_t: float = float(st.get("delay_t", 0.0))
	if delay_t > 0.0:
		st["delay_t"] = maxf(0.0, delay_t - dt)
		proj.set_meta("_heavy_ballistic", st)
		return false
	var lane_row: int = int(proj.get("row"))
	var ground_y: float = _get_lane_ground_y(proj, lane_row, proj.position.x)
	st["ground_y"] = ground_y
	var g: float = float(st.get("g", 180.0))
	var vy: float = float(st.get("vy", 0.0)) + g * dt
	st["vy"] = vy
	proj.set_meta("_heavy_ballistic", st)
	proj.position.y += vy * dt
	var vx: float = maxf(120.0, float(proj.get("speed")))
	if float(proj.get("spin_speed")) == 0.0:
		proj.rotation = lerpf(proj.rotation, Vector2(vx, vy).angle(), minf(1.0, dt * 16.0))
	proj.queue_redraw()
	if proj.position.y >= ground_y:
		proj.position.y = ground_y
		_on_ground_impact(proj)
		proj.queue_free()
		return true
	return false


static func on_range_expired(proj: Node2D) -> void:
	if proj == null or not is_instance_valid(proj):
		return
	if proj.has_meta("_heavy_ballistic"):
		_on_ground_impact(proj)
		return
	if proj.has_meta("_heavy_fx"):
		var fx: Dictionary = proj.get_meta("_heavy_fx") as Dictionary
		if float(fx.get("shrapnel_r", 0.0)) > 0.0 or bool(fx.get("gravity_zone", false)):
			_on_ground_impact(proj)


static func _on_ground_impact(proj: Node2D) -> void:
	if proj == null or bool(proj.get_meta("_heavy_impacted", false)):
		return
	proj.set_meta("_heavy_impacted", true)
	if proj.get_parent() != null:
		FeedbackFX.spawn_hit_spark(proj.get_parent(), proj.position, Color(0.76, 0.68, 0.52))
	if not proj.has_meta("_heavy_fx"):
		return
	var fx: Dictionary = proj.get_meta("_heavy_fx") as Dictionary
	if float(fx.get("shrapnel_r", 0.0)) > 0.0:
		HeavyOrdnanceEffects.trigger_shrapnel(proj, null, float(proj.get("damage")), fx)
	if bool(fx.get("gravity_zone", false)) and proj.get_parent() != null:
		HeavyGravityZone.spawn(proj.get_parent(), proj.position, int(proj.get("row")))


static func draw_shadow(proj: Node2D) -> void:
	if proj == null or not proj.has_meta("_heavy_ballistic"):
		return
	var st: Dictionary = proj.get_meta("_heavy_ballistic") as Dictionary
	var ground_y: float = float(st.get("ground_y", proj.position.y + 30.0))
	var g_local: Vector2 = proj.to_local(Vector2(proj.position.x, ground_y))
	var h: float = clampf(ground_y - proj.position.y, 0.0, 90.0)
	var rx: float = lerpf(9.5, 4.5, h / 90.0)
	var ry: float = rx * 0.44
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(14):
		var a: float = float(i) * TAU / 14.0
		pts.append(g_local + Vector2(cos(a) * rx, sin(a) * ry).rotated(-proj.rotation))
	proj.draw_colored_polygon(pts, Color(0.04, 0.06, 0.04, lerpf(0.38, 0.14, h / 90.0)))
