extends RefCounted
class_name FocusFireHelper

## 集火系统共用判定、贝塞尔引导与 PvZ 风格卡通绘制辅助器（无 Autoload 直接引用，严守 <=300 行）

const LOCK_BADGE_TEX_PATH := "res://assets/effects/focus_lock_badge.png"
const GROUND_RING_TEX_PATH := "res://assets/effects/focus_ground_ring.png"
static var _tex_cache: Dictionary = {}


static func _get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_tex_cache[path] = tex
	return tex


static func get_target_row(target_node: Node, target_pos: Vector2) -> int:
	if target_node != null and is_instance_valid(target_node) and target_node.has_method("get_row"):
		return clampi(int(target_node.call("get_row")), 0, GridManager.ROWS - 1)
	return clampi(int((target_pos.y - GridManager.GRID_START_Y) / GridManager.CELL_SIZE.y), 0, GridManager.ROWS - 1)


static func can_plant_support_focus(plant: Node, focus_pos: Vector2, target_row: int) -> bool:
	if plant == null or not is_instance_valid(plant) or not bool(plant.get("is_active")):
		return false
	var pd := plant.get("plant_data") as PlantData
	if pd == null or pd.plant_type != "attacker":
		return false
	var p2d := plant as Node2D
	if p2d == null:
		return false
	var gp_v: Variant = plant.get("grid_pos")
	var gp := gp_v as Vector2i if gp_v is Vector2i else Vector2i(0, clampi(int((p2d.position.y - GridManager.GRID_START_Y) / GridManager.CELL_SIZE.y), 0, GridManager.ROWS - 1))
	var eff_range: float = float(plant.call("_get_effective_range")) if plant.has_method("_get_effective_range") else pd.attack_range
	if pd.plant_id == "starfruit" or ("homing" in pd.tags) or ("lobbed" in pd.tags) or pd.lobbed_projectile:
		return p2d.position.distance_to(focus_pos) <= (minf(1100.0, eff_range) if (eff_range > 0.0 and eff_range < 900.0) else 1100.0)
	if pd.plant_id == "fume_shroom":
		if gp.y != target_row or focus_pos.x < p2d.position.x - 10.0 or (focus_pos.x - p2d.position.x) > eff_range:
			return false
		return not _is_roof_blocked_for_plant(plant, gp.y, focus_pos.x)
	if eff_range > 0.0 and eff_range < 900.0:
		if focus_pos.x < p2d.position.x - 10.0 or absi(target_row - gp.y) > 1 or p2d.position.distance_to(focus_pos) > eff_range:
			return false
		return not _is_roof_blocked_for_plant(plant, gp.y, focus_pos.x)
	if focus_pos.x < p2d.position.x - 10.0 or absi(target_row - gp.y) > 1:
		return false
	return not _is_roof_blocked_for_plant(plant, gp.y, focus_pos.x)


static func _is_roof_blocked_for_plant(plant: Node, row: int, target_x: float) -> bool:
	var tree := plant.get_tree() if plant.is_inside_tree() else null
	var grid := tree.get_first_node_in_group("grid_manager") if tree != null else null
	if not RoofLayoutHelper.is_roof_active(grid):
		return false
	var muzzle: Vector2 = plant.call("get_muzzle_world_pos", 0) if plant.has_method("get_muzzle_world_pos") else ((plant as Node2D).position + Vector2(26.0, -10.0))
	return RoofLayoutHelper.is_straight_shot_blocked_to_pos(grid, row, muzzle, target_x)


static func get_supporting_plants(tree: SceneTree, focus_pos: Vector2, target_row: int) -> Array:
	var out: Array = []
	if tree == null:
		return out
	var grid := tree.get_first_node_in_group("grid_manager")
	var pool: Array = (grid.call("get_all_plants") as Array) if (grid != null and grid.has_method("get_all_plants")) else tree.get_nodes_in_group("plants")
	for p in pool:
		if can_plant_support_focus(p, focus_pos, target_row):
			out.append(p)
	return out


static func find_best_focus_zombie(tree: SceneTree, center: Vector2, radius: float, prefer_threat: bool = false, exclude_node: Node = null) -> Node:
	if tree == null:
		return null
	var env := tree.get_first_node_in_group("environment_controller")
	var best: Node = null
	var best_score: float = -INF if prefer_threat else radius
	for z_v in tree.get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or z == exclude_node:
			continue
		if env != null and env.has_method("is_pos_hidden_in_fog") and bool(env.call("is_pos_hidden_in_fog", z.position)):
			continue
		var d: float = center.distance_to(z.position)
		if d > radius:
			continue
		var zd := z.get("zombie_data") as ZombieData
		var threat: int = zd.threat_cost if zd != null else 10
		var is_high: bool = bool(z.get("is_boss")) or bool(z.get("is_golden")) or float(z.get("current_armor_health")) > 0.0 or threat >= 25
		if prefer_threat:
			var sc: float = float(threat) * 10.0 + (float(z.get("current_health")) + float(z.get("current_armor_health"))) * 0.15 + (5000.0 if bool(z.get("is_boss")) else 0.0) - d * 0.2
			if sc > best_score:
				best_score = sc
				best = z
		else:
			var eff_d: float = d - (18.0 if (is_high and d <= 58.0) else 0.0)
			if eff_d < best_score:
				best_score = eff_d
				best = z
	return best


static func eval_cubic_bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var u: float = 1.0 - t
	return (u * u * u) * p0 + (3.0 * u * u * t) * p1 + (3.0 * u * t * t) * p2 + (t * t * t) * p3


static func build_curve_controls(start_pos: Vector2, target_pos: Vector2, row_diff: int, launch_dir: Vector2) -> Dictionary:
	var dir := launch_dir.normalized() if launch_dir.length_squared() > 0.001 else Vector2.RIGHT
	var dist: float = maxf(60.0, start_pos.distance_to(target_pos))
	var lead: float = clampf(dist * 0.34, 48.0, 92.0)
	var p1: Vector2 = start_pos + dir * lead
	var p2: Vector2
	if row_diff == 0:
		p2 = start_pos.lerp(target_pos, 0.58) + Vector2(0.0, -34.0)
	else:
		p2 = target_pos + Vector2(-minf(72.0, dist * 0.24), float(-row_diff) * 14.0 - 18.0)
	return {"p0": start_pos, "p1": p1, "p2": p2, "p3": target_pos}


static func _ellipse_pts(center: Vector2, rx: float, ry: float, from_ang: float = 0.0, to_ang: float = TAU, steps: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		var ang: float = lerpf(from_ang, to_ang, float(i) / float(steps))
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	return pts


static func draw_focus_target_marker(canvas: CanvasItem, pos: Vector2, pulse: float, progress_pct: float, is_preview: bool, has_locked_target: bool) -> void:
	var ring_c := pos + Vector2(0.0, 26.0)
	var rx: float = 34.0 + 3.5 * sin(pulse * 1.4)
	var ry: float = rx * 0.42
	var base_a: float = 0.72 if is_preview else 0.90
	var ring_tex := _get_tex(GROUND_RING_TEX_PATH)
	if is_preview and not has_locked_target:
		if ring_tex != null:
			var pw: float = rx * 2.55
			var ph: float = pw * (144.0 / 256.0)
			canvas.draw_texture_rect(ring_tex, Rect2(ring_c - Vector2(pw, ph) * 0.5, Vector2(pw, ph)), false, Color(1.0, 0.85, 0.55, 0.52))
		else:
			canvas.draw_polyline(_ellipse_pts(ring_c, rx, ry), Color(1.0, 0.76, 0.34, 0.78), 2.4, true)
		return
	if ring_tex != null:
		var gw: float = rx * 2.75
		var gh: float = gw * (144.0 / 256.0)
		canvas.draw_texture_rect(ring_tex, Rect2(ring_c - Vector2(gw, gh) * 0.5, Vector2(gw, gh)), false, Color(1.0, 1.0, 1.0, base_a))
	else:
		canvas.draw_colored_polygon(_ellipse_pts(ring_c, rx * 0.92, ry * 0.92, 0.0, TAU, 24), Color(1.0, 0.28, 0.22, 0.14 if is_preview else 0.20))
		canvas.draw_polyline(_ellipse_pts(ring_c, rx, ry), Color(1.0, 0.30, 0.24, base_a), 2.8, true)
		canvas.draw_polyline(_ellipse_pts(ring_c, rx * 0.72, ry * 0.72), Color(1.0, 0.82, 0.32, base_a * 0.85), 1.8, true)
	if not is_preview and progress_pct > 0.01:
		canvas.draw_polyline(_ellipse_pts(ring_c, rx + 5.0, (rx + 5.0) * 0.42, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress_pct, 0.0, 1.0), 28), Color(1.0, 0.88, 0.24, 0.95), 3.0, true)

	var badge_c := pos + Vector2(0.0, -64.0 - sin(pulse * 2.2) * 4.5)
	var badge_tex := _get_tex(LOCK_BADGE_TEX_PATH)
	if badge_tex != null:
		var b_sz := 34.0 * (1.0 + 0.05 * sin(pulse * 2.0))
		canvas.draw_texture_rect(badge_tex, Rect2(badge_c - Vector2(b_sz, b_sz) * 0.5, Vector2(b_sz, b_sz)), false, Color(1.0, 1.0, 1.0, base_a))
		return
	canvas.draw_colored_polygon(PackedVector2Array([badge_c + Vector2(-7, 13), badge_c + Vector2(7, 13), badge_c + Vector2(0, 22)]), Color(0.28, 0.14, 0.05, 0.94))
	canvas.draw_colored_polygon(PackedVector2Array([badge_c + Vector2(-5, 13), badge_c + Vector2(5, 13), badge_c + Vector2(0, 19)]), Color(1.0, 0.82, 0.24, 0.96))
	canvas.draw_circle(badge_c, 16.0, Color(0.28, 0.14, 0.05, 0.95))
	canvas.draw_circle(badge_c, 13.5, Color(1.0, 0.82, 0.22, 0.98))
	canvas.draw_circle(badge_c, 10.8, Color(0.92, 0.20, 0.16, 0.98))
	var star := PackedVector2Array()
	for i in range(10):
		var a: float = -PI * 0.5 + float(i) * PI / 5.0
		var r: float = 8.4 if (i % 2 == 0) else 3.8
		star.append(badge_c + Vector2(cos(a) * r, sin(a) * r))
	canvas.draw_colored_polygon(star, Color(1.0, 0.95, 0.48, 0.98))


static func draw_support_preview(canvas: CanvasItem, tree: SceneTree, focus_pos: Vector2, target_row: int, pulse: float, draw_arcs: bool, arc_alpha: float = 0.70) -> void:
	var plants := get_supporting_plants(tree, focus_pos, target_row)
	for p_v in plants:
		var p := p_v as Node2D
		if p == null or not is_instance_valid(p):
			continue
		var ring_c := p.position + Vector2(0.0, 28.0)
		var rx: float = 28.0 + 2.5 * sin(pulse * 1.6)
		canvas.draw_polyline(_ellipse_pts(ring_c, rx, rx * 0.42, 0.0, TAU, 22), Color(1.0, 0.84, 0.26, 0.82), 2.4, true)
		canvas.draw_colored_polygon(_ellipse_pts(ring_c, rx * 0.82, rx * 0.82 * 0.42, 0.0, TAU, 18), Color(1.0, 0.82, 0.24, 0.14), )
		if not draw_arcs or arc_alpha <= 0.02:
			continue
		var pd := p.get("plant_data") as PlantData
		var gp_v: Variant = p.get("grid_pos")
		var prow: int = (gp_v as Vector2i).y if gp_v is Vector2i else target_row
		var rdiff: int = target_row - prow
		var muzzle: Vector2 = p.call("get_muzzle_world_pos", clampi(rdiff, -1, 1)) if p.has_method("get_muzzle_world_pos") else (p.position + Vector2(22.0, -10.0))
		var arc_col := Color(1.0, 0.74, 0.26, arc_alpha)
		if pd != null and pd.plant_id == "fume_shroom":
			for i in range(6):
				var t0: float = float(i) / 6.0
				var t1: float = minf(1.0, t0 + 0.09)
				canvas.draw_line(muzzle.lerp(focus_pos, t0), muzzle.lerp(focus_pos, t1), Color(0.84, 0.54, 1.0, arc_alpha), 2.2)
		else:
			var ldir := (focus_pos - muzzle).normalized() if (pd != null and pd.plant_id == "starfruit" and (focus_pos - muzzle).length_squared() > 1.0) else Vector2.RIGHT
			var ctrl := build_curve_controls(muzzle, focus_pos, 0 if (pd != null and pd.plant_id == "starfruit") else rdiff, ldir)
			for i in range(7):
				var t0: float = float(i) / 7.0
				var t1: float = minf(1.0, t0 + 0.08)
				canvas.draw_line(eval_cubic_bezier(ctrl["p0"], ctrl["p1"], ctrl["p2"], ctrl["p3"], t0), eval_cubic_bezier(ctrl["p0"], ctrl["p1"], ctrl["p2"], ctrl["p3"], t1), arc_col, 2.2)


static func draw_high_threat_highlights(canvas: CanvasItem, tree: SceneTree, pulse: float, snapped_target: Node) -> void:
	if tree == null:
		return
	var env := tree.get_first_node_in_group("environment_controller")
	for z_v in tree.get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or z == snapped_target:
			continue
		if env != null and env.has_method("is_pos_hidden_in_fog") and bool(env.call("is_pos_hidden_in_fog", z.position)):
			continue
		var zd := z.get("zombie_data") as ZombieData
		var threat: int = zd.threat_cost if zd != null else 10
		if bool(z.get("is_boss")) or bool(z.get("is_golden")) or float(z.get("current_armor_health")) > 0.0 or threat >= 25:
			var rx: float = 28.0 + 2.5 * sin(pulse * 1.8)
			canvas.draw_polyline(_ellipse_pts(z.position + Vector2(0.0, 26.0), rx, rx * 0.42, 0.0, TAU, 20), Color(1.0, 0.78, 0.22, 0.72), 2.2, true)


static func calc_cd_refund(focus_timer: float, focus_dur: float, focus_cd: float, max_cd: float, ratio: float) -> float:
	if focus_cd <= 0.05 or focus_timer <= 0.05 or focus_dur <= 0.0:
		return 0.0
	return clampf((focus_timer / focus_dur) * max_cd * ratio, 0.0, focus_cd)


static func draw_active_focus_overlay(canvas: CanvasItem, tree: SceneTree, pos: Vector2, row: int, pulse: float, timer: float, dur: float, confirm_elapsed: float, fade_dur: float) -> void:
	var arc_alpha := 0.70 * clampf(1.0 - confirm_elapsed / maxf(0.05, fade_dur), 0.0, 1.0)
	draw_support_preview(canvas, tree, pos, row, pulse, arc_alpha > 0.03, arc_alpha)
	draw_focus_target_marker(canvas, pos, pulse, clampf(timer / maxf(0.1, dur), 0.0, 1.0), false, true)
