extends Node2D
class_name HeavyGravityZone

## 牛顿的引力苹果生成的微重力区：2s 内减速 20%、禁止撑杆/跳跳/海豚跳跃并击落气球僵尸（同区域自动合并刷新，零 Autoload 静态引用）

const DEFAULT_RADIUS: float = 76.0
const DEFAULT_DURATION: float = 2.0
const COALESCE_DIST: float = 48.0

var radius: float = DEFAULT_RADIUS
var duration: float = DEFAULT_DURATION
var row: int = 0
var _elapsed: float = 0.0
var _pulse_t: float = 0.0


static func spawn(parent: Node, world_pos: Vector2, lane_row: int, p_radius: float = DEFAULT_RADIUS, p_duration: float = DEFAULT_DURATION) -> HeavyGravityZone:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var tree: SceneTree = parent.get_tree()
	for existing_v in tree.get_nodes_in_group("heavy_gravity_zones"):
		var ex: HeavyGravityZone = existing_v as HeavyGravityZone
		if ex != null and is_instance_valid(ex) and not ex.is_queued_for_deletion():
			if ex.position.distance_to(world_pos) <= COALESCE_DIST:
				ex._elapsed = 0.0
				ex.duration = maxf(ex.duration, p_duration)
				ex.radius = maxf(ex.radius, p_radius)
				return ex
	var zone: HeavyGravityZone = HeavyGravityZone.new()
	zone.position = world_pos
	zone.row = lane_row
	zone.radius = p_radius
	zone.duration = p_duration
	zone.z_index = 1
	zone.add_to_group("heavy_gravity_zones")
	parent.add_child(zone)
	return zone


func _ready() -> void:
	_apply_to_nearby_zombies()
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	_pulse_t += delta
	_apply_to_nearby_zombies()
	queue_redraw()
	if _elapsed >= duration:
		queue_free()


func _apply_to_nearby_zombies() -> void:
	if not is_inside_tree():
		return
	for zv in ZombieSpatialCache.get_near_rows(get_tree(), row, 1):
		var z: Node2D = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if z.position.distance_to(position) <= radius:
			HeavyOrdnanceEffects.apply_gravity_mark(z, 350)


func _draw() -> void:
	var fade: float = clampf((duration - _elapsed) / 0.35, 0.0, 1.0)
	var ry: float = radius * 0.44
	var outer := _ellipse_pts(Vector2.ZERO, radius, ry, 24)
	draw_colored_polygon(outer, Color(0.28, 0.14, 0.48, 0.22 * fade))
	draw_polyline(_closed_pts(outer), Color(0.95, 0.78, 0.30, 0.62 * fade), 2.0, true)
	var phase: float = fmod(_pulse_t * 1.4, 1.0)
	var inner_scale: float = lerpf(0.95, 0.28, phase)
	var inner := _closed_pts(_ellipse_pts(Vector2.ZERO, radius * inner_scale, ry * inner_scale, 20))
	draw_polyline(inner, Color(0.76, 0.48, 1.0, (1.0 - phase) * 0.72 * fade), 2.2, true)


static func _ellipse_pts(center: Vector2, rx: float, ry: float, steps: int) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(steps):
		var a: float = float(i) * TAU / float(steps)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func _closed_pts(pts: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = pts.duplicate()
	if pts.size() > 0:
		out.append(pts[0])
	return out
