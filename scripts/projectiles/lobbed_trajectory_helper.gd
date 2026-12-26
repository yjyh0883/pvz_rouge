extends RefCounted
class_name LobbedTrajectoryHelper

## 抛物线投掷弹道辅助器：三次贝塞尔拱形弹道 + 分段重力末段加速 + 限定水平追踪偏移 + 保护伞弹飞

var start_pos: Vector2 = Vector2.ZERO
var target_node: Node = null
var target_pos: Vector2 = Vector2.ZERO
var ctrl1: Vector2 = Vector2.ZERO
var ctrl2: Vector2 = Vector2.ZERO
var arc_height: float = 150.0
var speed: float = 340.0
var descent_speed_mult: float = 1.0
var shadow_scale: float = 1.0
var max_track_drift_x: float = 160.0
var tracked_drift_x: float = 0.0
var elapsed: float = 0.0
var duration: float = 1.0
var bounced: bool = false
var last_pos: Vector2 = Vector2.ZERO
var last_ground_pos: Vector2 = Vector2.ZERO
var last_height: float = 0.0


func setup(from_pos: Vector2, p_target: Node, fallback_pos: Vector2, p_speed: float = 340.0, p_arc: float = 150.0, p_max_drift: float = 160.0) -> void:
	start_pos = from_pos
	last_pos = from_pos
	target_node = p_target
	target_pos = p_target.position if (p_target != null and is_instance_valid(p_target)) else fallback_pos
	arc_height = maxf(40.0, p_arc)
	speed = maxf(80.0, p_speed)
	max_track_drift_x = maxf(0.0, p_max_drift)
	tracked_drift_x = 0.0
	elapsed = 0.0
	bounced = false
	_rebuild_controls()


func _rebuild_controls() -> void:
	var peak_y := minf(start_pos.y, target_pos.y) - arc_height
	ctrl1 = Vector2(lerpf(start_pos.x, target_pos.x, 0.42), peak_y)
	ctrl2 = Vector2(target_pos.x, minf(target_pos.y - 60.0, lerpf(peak_y, target_pos.y, 0.35)))
	var approx_len := start_pos.distance_to(ctrl1) + ctrl1.distance_to(target_pos)
	duration = maxf(0.28, approx_len / speed)


static func eased_progress(t: float) -> float:
	var ct := clampf(t, 0.0, 1.0)
	if ct <= 0.5:
		return ct
	var p1 := (ct - 0.5) * 1.18 + 0.5
	if p1 <= 0.65:
		return minf(1.0, p1)
	var p2 := (p1 - 0.65) * 1.32 + 0.65
	if p2 <= 0.88:
		return minf(1.0, p2)
	return minf(1.0, (p2 - 0.88) * 1.65 + 0.88)


func step(delta: float) -> Dictionary:
	if not bounced and target_node != null and is_instance_valid(target_node) and bool(target_node.get("is_active")):
		var cur_tpos: Vector2 = target_node.position
		var dx := absf(cur_tpos.x - target_pos.x)
		if tracked_drift_x + dx <= max_track_drift_x:
			tracked_drift_x += dx
			target_pos = cur_tpos
			ctrl2 = Vector2(target_pos.x, minf(target_pos.y - 60.0, lerpf(ctrl1.y, target_pos.y, 0.35)))

	var d_step: float = maxf(0.0, delta)
	if elapsed / maxf(0.05, duration) >= 0.5:
		d_step *= descent_speed_mult
	elapsed += d_step
	var raw_t := clampf(elapsed / maxf(0.05, duration), 0.0, 1.0)
	var et := eased_progress(raw_t)
	var next_pos := start_pos.bezier_interpolate(ctrl1, ctrl2, target_pos, et)
	var delta_v := next_pos - last_pos
	last_pos = next_pos
	last_ground_pos = start_pos.lerp(target_pos, et) + Vector2(0.0, 26.0)
	last_height = maxf(0.0, last_ground_pos.y - next_pos.y)
	return {
		"pos": next_pos,
		"ground_pos": last_ground_pos,
		"height": last_height,
		"dir": delta_v.normalized() if delta_v.length_squared() > 0.001 else Vector2.RIGHT,
		"t": et,
		"landed": et >= 1.0,
	}


func bounce_off_umbrella(cur_pos: Vector2) -> void:
	bounced = true
	target_node = null
	var span := target_pos.x - start_pos.x
	start_pos = cur_pos
	last_pos = cur_pos
	target_pos = Vector2(cur_pos.x + (span * 0.45 if absf(span) > 20.0 else 120.0), cur_pos.y - 160.0)
	arc_height *= 0.55
	elapsed = 0.0
	_rebuild_controls()


func draw_shadow(canvas: Node2D, _cur_pos: Vector2, rot: float) -> void:
	if canvas == null:
		return
	var g_local: Vector2 = canvas.to_local(last_ground_pos)
	var h := clampf(last_height, 0.0, 160.0)
	var rx := lerpf(11.0, 5.5, h / 160.0) * shadow_scale
	var ry := rx * 0.44
	var pts := PackedVector2Array()
	for i: int in range(14):
		var a := float(i) * TAU / 14.0
		pts.append(g_local + Vector2(cos(a) * rx, sin(a) * ry).rotated(-rot))
	canvas.draw_colored_polygon(pts, Color(0.04, 0.06, 0.04, lerpf(0.36, 0.14, h / 160.0)))


func tick_projectile(proj: Node2D, delta: float) -> void:
	if proj == null or not is_instance_valid(proj):
		return
	var res := step(delta)
	var npos := res["pos"] as Vector2
	proj.set("_traveled", float(proj.get("_traveled")) + proj.position.distance_to(npos))
	proj.position = npos
	if float(proj.get("spin_speed")) == 0.0:
		proj.rotation = (res["dir"] as Vector2).angle()
	proj.queue_redraw()
	if not bool(res["landed"]):
		return
	if bounced:
		proj.queue_free()
		return
	var hit_z: Node = target_node
	if hit_z == null or not is_instance_valid(hit_z) or not bool(hit_z.get("is_active")) or hit_z.position.distance_to(proj.position) > 64.0:
		hit_z = null
		var prow := int(proj.get("row"))
		for z in proj.get_tree().get_nodes_in_group("zombies"):
			if is_instance_valid(z) and bool(z.get("is_active")) and ZombieExtendedTraits.can_projectile_hit_zombie(proj, z) and int(z.call("get_row")) == prow and z.position.distance_to(proj.position) <= 64.0:
				hit_z = z
				break
	if hit_z != null:
		proj.call("_hit_zombie", hit_z)
	else:
		var s_rad := float(proj.get("splash_radius"))
		var s_rat := float(proj.get("splash_damage_ratio"))
		if s_rad > 0.0 and s_rat > 0.0:
			var dtype_ov := str(proj.get("damage_type_override"))
			proj.call("_apply_splash", null, dtype_ov if dtype_ov != "" else "lob")
		proj.queue_free()
