extends RefCounted
class_name ZombieMechanicFx

## 新机制僵尸视觉特效与场域节点助手（漆层/移动雾/漩涡/吸阳金线/镜面反射弹；零 Autoload 静态引用）

const PAINT_DURATION := 14.0
const MIST_RADIUS_X := 115.0
const MIST_RADIUS_Y := 68.0
const WHIRLPOOL_DISPEL_SEC := 8.0


class PaintCoatOverlay extends Node2D:
	var rem_time: float = PAINT_DURATION
	var cell_ref: Node = null

	func _ready() -> void:
		name = "PaintCoatOverlay"
		z_index = 1

	func _process(delta: float) -> void:
		var env := get_tree().get_first_node_in_group("environment_controller")
		var prim := str(env.get("current_primary")) if env != null else "clear"
		var wash := 3.0 if prim in ["rain", "thunderstorm"] else 1.0
		rem_time -= delta * wash
		queue_redraw()
		if rem_time <= 0.0:
			if cell_ref != null and is_instance_valid(cell_ref):
				cell_ref.remove_meta("paint_vandal_active")
			queue_free()

	func _draw() -> void:
		var a := clampf(rem_time / 3.0, 0.28, 1.0)
		draw_rect(Rect2(-46.0, -48.0, 92.0, 96.0), Color(0.46, 0.48, 0.50, 0.62 * a))
		draw_rect(Rect2(-46.0, -48.0, 92.0, 96.0), Color(0.28, 0.30, 0.32, 0.72 * a), false, 2.0)
		draw_line(Vector2(-32, -26), Vector2(30, -10), Color(0.62, 0.64, 0.66, 0.58 * a), 8.0)
		draw_line(Vector2(-26, 12), Vector2(28, 22), Color(0.36, 0.38, 0.40, 0.52 * a), 9.0)


class MobileMistCloud extends Node2D:
	var owner_ref: Node2D = null
	var linger_time: float = -1.0
	var dispel_timer: float = 0.0
	var phase: float = 0.0

	func _ready() -> void:
		add_to_group("fog_sprayer_clouds")
		z_index = 39
		phase = randf() * TAU

	func _process(delta: float) -> void:
		phase += delta * 2.2
		if dispel_timer > 0.0:
			dispel_timer = maxf(0.0, dispel_timer - delta)
		if owner_ref != null and is_instance_valid(owner_ref) and bool(owner_ref.get("is_active")):
			global_position = owner_ref.global_position + Vector2(105.0, -8.0)
		elif linger_time < 0.0:
			linger_time = 4.0
		if linger_time >= 0.0:
			linger_time -= delta
			if linger_time <= 0.0:
				queue_free()
				return
		queue_redraw()

	func get_alpha_factor() -> float:
		if dispel_timer > 0.0:
			return 0.0
		return clampf(linger_time / 1.2, 0.0, 1.0) if linger_time >= 0.0 else 1.0

	func _draw() -> void:
		var a := get_alpha_factor()
		if a <= 0.02:
			return
		var sway := sin(phase) * 8.0
		draw_circle(Vector2(-46.0 + sway, -6.0), 48.0, Color(0.76, 0.84, 0.88, 0.34 * a))
		draw_circle(Vector2(6.0 - sway * 0.5, 4.0), 56.0, Color(0.70, 0.80, 0.84, 0.40 * a))
		draw_circle(Vector2(54.0 + sway * 0.7, -4.0), 44.0, Color(0.74, 0.82, 0.86, 0.32 * a))


class WhirlpoolAura extends Node2D:
	var owner_ref: Node2D = null
	var row: int = 0
	var dispel_timer: float = 0.0
	var spin: float = 0.0

	func _ready() -> void:
		add_to_group("whirlpool_auras")
		z_index = 1

	func _process(delta: float) -> void:
		spin += delta * 4.5
		if dispel_timer > 0.0:
			dispel_timer = maxf(0.0, dispel_timer - delta)
		if owner_ref == null or not is_instance_valid(owner_ref) or not bool(owner_ref.get("is_active")):
			queue_free()
			return
		global_position = owner_ref.global_position + Vector2(0.0, 26.0)
		queue_redraw()

	func is_effective() -> bool:
		return dispel_timer <= 0.0 and owner_ref != null and is_instance_valid(owner_ref) and bool(owner_ref.get("is_active"))

	func _draw() -> void:
		if dispel_timer > 0.0:
			return
		for k in range(3):
			var r := 24.0 + float(k) * 14.0
			draw_arc(Vector2.ZERO, r, spin + float(k) * 1.4, spin + float(k) * 1.4 + PI * 1.25, 18, Color(0.38, 0.82, 1.0, 0.62 - float(k) * 0.14), 3.0)


static func apply_paint_coat(cell: Node, duration: float = PAINT_DURATION) -> void:
	if cell == null or not is_instance_valid(cell):
		return
	cell.set_meta("paint_vandal_active", true)
	var existing := cell.get_node_or_null("PaintCoatOverlay") as PaintCoatOverlay
	if existing != null:
		existing.rem_time = maxf(existing.rem_time, duration)
		return
	var ov := PaintCoatOverlay.new()
	ov.rem_time = duration
	ov.cell_ref = cell
	cell.add_child(ov)


static func is_cell_painted(cell: Node) -> bool:
	return cell != null and is_instance_valid(cell) and bool(cell.get_meta("paint_vandal_active", false))


static func ensure_mist_cloud(zb: Node2D) -> MobileMistCloud:
	if zb == null or zb.get_parent() == null:
		return null
	var cid: int = zb.get_instance_id()
	var key := "mist_cloud_ref"
	var cur := (zb.get_meta(key) as MobileMistCloud) if zb.has_meta(key) else null
	if cur != null and is_instance_valid(cur):
		return cur
	var cloud := MobileMistCloud.new()
	cloud.name = "MistCloud_%d" % cid
	cloud.owner_ref = zb
	cloud.global_position = zb.global_position + Vector2(105.0, -8.0)
	zb.get_parent().add_child(cloud)
	zb.set_meta(key, cloud)
	return cloud


static func detach_mist_cloud(zb: Node2D, linger_sec: float = 4.0) -> void:
	if zb == null:
		return
	var cur := (zb.get_meta("mist_cloud_ref") as MobileMistCloud) if zb.has_meta("mist_cloud_ref") else null
	if cur != null and is_instance_valid(cur):
		cur.owner_ref = null
		cur.linger_time = linger_sec


static func get_mobile_fog_visibility(world_pos: Vector2, tree: SceneTree) -> float:
	if tree == null:
		return 1.0
	var worst := 1.0
	for cv in tree.get_nodes_in_group("fog_sprayer_clouds"):
		var cl := cv as MobileMistCloud
		if cl == null or not is_instance_valid(cl):
			continue
		var af := cl.get_alpha_factor()
		if af <= 0.05:
			continue
		var dx := absf(world_pos.x - cl.global_position.x)
		var dy := absf(world_pos.y - cl.global_position.y)
		if dx <= MIST_RADIUS_X and dy <= MIST_RADIUS_Y:
			var nx := dx / MIST_RADIUS_X
			var ny := dy / MIST_RADIUS_Y
			var falloff := clampf(1.0 - maxf(nx, ny), 0.0, 1.0)
			worst = minf(worst, lerpf(1.0, 0.22, falloff * af))
	return worst


static func dispel_cloud_for(zb: Node2D, duration: float = 8.0) -> bool:
	if zb == null:
		return false
	var cur := (zb.get_meta("mist_cloud_ref") as MobileMistCloud) if zb.has_meta("mist_cloud_ref") else null
	if cur != null and is_instance_valid(cur):
		cur.dispel_timer = maxf(cur.dispel_timer, duration)
		return true
	return false


static func ensure_whirlpool(zb: Node2D, row: int) -> WhirlpoolAura:
	if zb == null or zb.get_parent() == null:
		return null
	var cur := (zb.get_meta("whirlpool_ref") as WhirlpoolAura) if zb.has_meta("whirlpool_ref") else null
	if cur != null and is_instance_valid(cur):
		cur.row = row
		return cur
	var aura := WhirlpoolAura.new()
	aura.name = "Whirlpool_%d" % zb.get_instance_id()
	aura.owner_ref = zb
	aura.row = row
	aura.global_position = zb.global_position + Vector2(0.0, 26.0)
	zb.get_parent().add_child(aura)
	zb.set_meta("whirlpool_ref", aura)
	return aura


static func dispel_whirlpool_for(zb: Node2D, duration: float = WHIRLPOOL_DISPEL_SEC) -> bool:
	if zb == null:
		return false
	var cur := (zb.get_meta("whirlpool_ref") as WhirlpoolAura) if zb.has_meta("whirlpool_ref") else null
	if cur != null and is_instance_valid(cur):
		cur.dispel_timer = maxf(cur.dispel_timer, duration)
		return true
	return false


static func get_whirlpool_speed_mult(plant: Node) -> float:
	if plant == null or not is_instance_valid(plant) or not plant.is_inside_tree():
		return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	for av in plant.get_tree().get_nodes_in_group("whirlpool_auras"):
		var aura := av as WhirlpoolAura
		if aura == null or not is_instance_valid(aura) or not aura.is_effective():
			continue
		if absi(gp.y - aura.row) == 1:
			var acol := int((aura.global_position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x)
			if absi(gp.x - acol) <= 1:
				return 0.75
	return 1.0


static func spawn_siphon_line(parent: Node, from_pos: Vector2, to_pos: Vector2, col: Color = Color(1.0, 0.88, 0.25)) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var ln := Line2D.new()
	ln.width = 4.0
	ln.default_color = col
	ln.z_index = 46
	ln.add_point(from_pos)
	ln.add_point(to_pos)
	parent.add_child(ln)
	var tw := ln.create_tween()
	tw.tween_property(ln, "modulate:a", 0.0, 0.36)
	tw.tween_callback(ln.queue_free)


static func spawn_reflect_bolt(parent: Node, from_pos: Vector2, to_pos: Vector2) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var bolt := ColorRect.new()
	bolt.size = Vector2(14.0, 8.0)
	bolt.color = Color(0.45, 0.96, 1.0, 0.95)
	bolt.position = from_pos - bolt.size * 0.5
	bolt.z_index = 12
	parent.add_child(bolt)
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "position", to_pos - bolt.size * 0.5, 0.22)
	tw.tween_callback(bolt.queue_free)
