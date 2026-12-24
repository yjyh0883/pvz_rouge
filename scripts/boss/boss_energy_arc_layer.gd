extends Node2D
class_name BossEnergyArcLayer

## Boss 多层程序化能量弧/骨垒魂链/归巢鬼火球/三层刀气弧与读招亮眼层 (z=6)

const MAX_ARCS := 12
const MAX_ORBS := 12
const MAX_SLASHES := 8
const MAX_GLINTS := 6

var _arcs: Array[Dictionary] = []
var _orbs: Array[Dictionary] = []
var _slashes: Array[Dictionary] = []
var _glints: Array[Dictionary] = []


static func ensure(parent: Node) -> BossEnergyArcLayer:
	if parent == null or not is_instance_valid(parent):
		return null
	var existing := parent.get_node_or_null("BossEnergyArcLayer") as BossEnergyArcLayer
	if existing != null:
		return existing
	var layer := BossEnergyArcLayer.new()
	layer.name = "BossEnergyArcLayer"
	parent.add_child(layer)
	return layer


func _ready() -> void:
	z_index = 6
	set_process(false)


func _exit_tree() -> void:
	_arcs.clear()
	_orbs.clear()
	_slashes.clear()
	_glints.clear()


func spawn_arc(
	from_pos: Vector2,
	to_pos: Vector2,
	col: Color,
	dur: float = 0.45,
	width: float = 3.2,
	amp: float = 12.0,
	from_node: Node2D = null,
	to_node: Node2D = null,
	from_off: Vector2 = Vector2.ZERO,
	to_off: Vector2 = Vector2.ZERO,
	link_key: String = ""
) -> void:
	if link_key != "":
		remove_arc_by_key(link_key)
	if _arcs.size() >= MAX_ARCS:
		_arcs.pop_front()
	_arcs.append({
		"from": from_pos,
		"to": to_pos,
		"from_id": from_node.get_instance_id() if (from_node != null and is_instance_valid(from_node)) else 0,
		"to_id": to_node.get_instance_id() if (to_node != null and is_instance_valid(to_node)) else 0,
		"from_off": from_off,
		"to_off": to_off,
		"key": link_key,
		"col": col,
		"w": width,
		"amp": amp,
		"t": 0.0,
		"dur": maxf(0.10, dur),
		"seed": randi(),
	})
	set_process(true)
	_refresh()


func remove_arc_by_key(link_key: String) -> void:
	for i: int in range(_arcs.size() - 1, -1, -1):
		if str(_arcs[i]["key"]) == link_key:
			_arcs.remove_at(i)
	_refresh()


func remove_arcs_with_prefix(prefix: String) -> void:
	for i: int in range(_arcs.size() - 1, -1, -1):
		if str(_arcs[i]["key"]).begins_with(prefix):
			_arcs.remove_at(i)
	_refresh()


func spawn_homing_orb(from_pos: Vector2, target_node: Node2D, col: Color, dur: float = 0.42, arc_h: float = 48.0, target_off: Vector2 = Vector2(0.0, -28.0)) -> void:
	if _orbs.size() >= MAX_ORBS:
		_orbs.pop_front()
	var dest: Vector2 = (target_node.position + target_off) if (target_node != null and is_instance_valid(target_node)) else from_pos + Vector2(80.0, -30.0)
	_orbs.append({
		"from": from_pos,
		"dest": dest,
		"target_id": target_node.get_instance_id() if (target_node != null and is_instance_valid(target_node)) else 0,
		"target_off": target_off,
		"col": col,
		"arc_h": arc_h,
		"trail": PackedVector2Array([from_pos]),
		"t": 0.0,
		"dur": maxf(0.14, dur),
	})
	set_process(true)
	_refresh()


func spawn_blade_arc(origin: Vector2, col: Color, radius: float = 112.0, sweep_rows: int = 3, is_shatter: bool = false) -> void:
	if _slashes.size() >= MAX_SLASHES:
		_slashes.pop_front()
	_slashes.append({
		"pos": origin,
		"col": col,
		"r": maxf(36.0, radius),
		"span": 0.78 + float(clampi(sweep_rows, 1, 3) - 1) * 0.24,
		"shatter": is_shatter,
		"t": 0.0,
		"dur": 0.36 if is_shatter else 0.30,
	})
	set_process(true)
	_refresh()


func spawn_eye_glint(owner: Node2D, offset: Vector2, col: Color, dur: float = 0.55) -> void:
	if owner == null or not is_instance_valid(owner):
		return
	if _glints.size() >= MAX_GLINTS:
		_glints.pop_front()
	_glints.append({
		"owner_id": owner.get_instance_id(),
		"pos": owner.position + offset,
		"off": offset,
		"col": col,
		"t": 0.0,
		"dur": maxf(0.18, dur),
	})
	set_process(true)
	_refresh()


func get_active_counts() -> Dictionary:
	return {"arcs": _arcs.size(), "orbs": _orbs.size(), "slashes": _slashes.size(), "glints": _glints.size()}


func _is_live(iid: int) -> Node2D:
	if iid == 0:
		return null
	var n: Node2D = instance_from_id(iid) as Node2D
	if n == null or not is_instance_valid(n) or n.get("is_active") == false:
		return null
	return n


func _process(delta: float) -> void:
	var dt: float = delta / maxf(0.05, Engine.time_scale)
	for i: int in range(_arcs.size() - 1, -1, -1):
		var a: Dictionary = _arcs[i]
		a["t"] = float(a["t"]) + dt
		var fid: int = int(a["from_id"])
		var tid: int = int(a["to_id"])
		if fid != 0:
			var fn: Node2D = _is_live(fid)
			if fn == null:
				_arcs.remove_at(i); continue
			a["from"] = fn.position + (a["from_off"] as Vector2)
		if tid != 0:
			var tn: Node2D = _is_live(tid)
			if tn == null:
				_arcs.remove_at(i); continue
			a["to"] = tn.position + (a["to_off"] as Vector2)
		if float(a["t"]) >= float(a["dur"]):
			_arcs.remove_at(i)
	for i: int in range(_orbs.size() - 1, -1, -1):
		var o: Dictionary = _orbs[i]
		o["t"] = float(o["t"]) + dt
		var tn: Node2D = _is_live(int(o["target_id"]))
		if tn != null:
			o["dest"] = tn.position + (o["target_off"] as Vector2)
		var u: float = clampf(float(o["t"]) / float(o["dur"]), 0.0, 1.0)
		var pos: Vector2 = (o["from"] as Vector2).lerp(o["dest"] as Vector2, u) + Vector2(0.0, -sin(u * PI) * float(o["arc_h"]))
		var tr: PackedVector2Array = o["trail"] as PackedVector2Array
		tr.append(pos)
		if tr.size() > 6:
			tr.remove_at(0)
		o["trail"] = tr
		if u >= 1.0:
			var gfx: BossGroundFXLayer = get_parent().get_node_or_null("BossGroundFXLayer") as BossGroundFXLayer if get_parent() != null else null
			if gfx != null:
				gfx.spawn_shockwave(o["dest"] as Vector2, o["col"] as Color, 52.0, 1, false)
			_orbs.remove_at(i)
	for i: int in range(_slashes.size() - 1, -1, -1):
		_slashes[i]["t"] = float(_slashes[i]["t"]) + dt
		if float(_slashes[i]["t"]) >= float(_slashes[i]["dur"]):
			_slashes.remove_at(i)
	for i: int in range(_glints.size() - 1, -1, -1):
		var g: Dictionary = _glints[i]
		g["t"] = float(g["t"]) + dt
		var owner: Node2D = _is_live(int(g["owner_id"]))
		if owner == null or float(g["t"]) >= float(g["dur"]):
			_glints.remove_at(i); continue
		g["pos"] = owner.position + (g["off"] as Vector2)
	if _arcs.is_empty() and _orbs.is_empty() and _slashes.is_empty() and _glints.is_empty():
		set_process(false)
	_refresh()


func _refresh() -> void:
	if DisplayServer.get_name() != "headless":
		queue_redraw()


func _build_jagged(from_p: Vector2, to_p: Vector2, amp: float, step_seed: int) -> PackedVector2Array:
	var segs: int = 7
	var pts: PackedVector2Array = PackedVector2Array([from_p])
	var diff: Vector2 = to_p - from_p
	var perp: Vector2 = Vector2(-diff.y, diff.x).normalized() if diff.length_squared() > 1.0 else Vector2.UP
	var rng := RandomNumberGenerator.new()
	rng.seed = step_seed
	for s: int in range(1, segs):
		var f: float = float(s) / float(segs)
		var env: float = sin(f * PI)
		pts.append(from_p.lerp(to_p, f) + perp * rng.randf_range(-amp, amp) * env)
	pts.append(to_p)
	return pts


func _draw() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for a: Dictionary in _arcs:
		var t: float = float(a["t"])
		var dur: float = float(a["dur"])
		var fade: float = clampf((dur - t) / minf(0.28, dur * 0.65), 0.0, 1.0)
		var p0: Vector2 = a["from"] as Vector2
		var p1: Vector2 = a["to"] as Vector2
		var col: Color = a["col"] as Color
		var w: float = float(a["w"])
		var pts: PackedVector2Array = _build_jagged(p0, p1, float(a["amp"]), int(a["seed"]) + int(t / 0.05) * 31)
		draw_polyline(pts, Color(col.r, col.g, col.b, fade * 0.26), w * 3.1, true)
		draw_polyline(pts, Color(col.r, col.g, col.b, fade * 0.92), w * 1.35, true)
		draw_polyline(pts, Color(1.0, 0.98, 0.92, fade * 0.96), maxf(1.3, w * 0.48), true)
		draw_circle(p0, w * 1.5, Color(col.r, col.g, col.b, fade * 0.50))
		draw_circle(p1, w * 1.9, Color(1.0, 0.98, 0.90, fade * 0.65))
	for o: Dictionary in _orbs:
		var col: Color = o["col"] as Color
		var tr: PackedVector2Array = o["trail"] as PackedVector2Array
		if tr.size() >= 2:
			draw_polyline(tr, Color(col.r, col.g, col.b, 0.36), 10.0, true)
			draw_polyline(tr, Color(1.0, 0.98, 0.92, 0.72), 4.0, true)
		var head: Vector2 = tr[tr.size() - 1]
		draw_circle(head, 12.0, Color(col.r, col.g, col.b, 0.36))
		draw_circle(head, 6.5, col)
		draw_circle(head, 3.2, Color(1.0, 1.0, 0.95, 0.98))
	for s: Dictionary in _slashes:
		var u: float = clampf(float(s["t"]) / float(s["dur"]), 0.0, 1.0)
		var pos: Vector2 = s["pos"] as Vector2
		var col: Color = s["col"] as Color
		var rad: float = float(s["r"])
		var fa: float = 1.0 - u
		if bool(s["shatter"]):
			for k: int in range(8):
				var ang: float = float(k) * (TAU / 8.0) + 0.2
				var dir: Vector2 = Vector2(cos(ang), sin(ang))
				var perp: Vector2 = Vector2(-dir.y, dir.x)
				var sp_c: Vector2 = pos + dir * lerpf(16.0, rad * 0.92, 1.0 - pow(1.0 - u, 2.0))
				var poly: PackedVector2Array = PackedVector2Array([sp_c + dir * 13.0, sp_c + perp * 5.0, sp_c - dir * 7.0, sp_c - perp * 5.0])
				draw_colored_polygon(poly, Color(col.r, col.g, col.b, fa * 0.95))
				draw_circle(sp_c, 3.5 * fa, Color(1.0, 0.98, 0.88, fa))
			draw_line(pos - Vector2(rad * 0.52, 0.0), pos + Vector2(rad * 0.52, 0.0), Color(1.0, 0.98, 0.84, fa * 0.9), maxf(1.5, 6.0 * fa))
			draw_line(pos - Vector2(0.0, rad * 0.52), pos + Vector2(0.0, rad * 0.52), Color(1.0, 0.98, 0.84, fa * 0.9), maxf(1.5, 6.0 * fa))
		else:
			var span: float = float(s["span"])
			var a0: float = PI - span
			var a1: float = PI + span
			draw_arc(pos, rad, a0, a1, 24, Color(col.r, col.g, col.b, fa * 0.30), maxf(4.0, 32.0 * fa))
			draw_arc(pos, rad, a0, a1, 24, Color(col.r, col.g, col.b, fa * 0.95), maxf(2.0, 14.0 * fa))
			draw_arc(pos, rad + 3.0, a0 + 0.12, a1 - 0.12, 20, Color(1.0, 0.99, 0.92, fa), maxf(1.2, 4.8 * fa))
			for m: int in range(5):
				var ma: float = lerpf(a0 + 0.18, a1 - 0.18, float(m) / 4.0)
				var mp: Vector2 = pos + Vector2(cos(ma), sin(ma)) * (rad + 6.0 + u * 28.0)
				draw_circle(mp, maxf(1.2, 4.0 * fa), Color(1.0, 0.96, 0.82, fa))
	for g: Dictionary in _glints:
		var u: float = clampf(float(g["t"]) / float(g["dur"]), 0.0, 1.0)
		var pulse: float = sin(u * PI)
		var pos: Vector2 = g["pos"] as Vector2
		var col: Color = g["col"] as Color
		var rx: float = 24.0 * pulse
		var ry: float = 11.0 * pulse
		draw_circle(pos, 10.0 * pulse, Color(col.r, col.g, col.b, 0.42 * pulse))
		draw_line(pos - Vector2(rx, 0.0), pos + Vector2(rx, 0.0), Color(1.0, 0.98, 0.94, 0.96 * pulse), 2.8)
		draw_line(pos - Vector2(0.0, ry), pos + Vector2(0.0, ry), Color(1.0, 0.98, 0.94, 0.96 * pulse), 2.2)
		draw_circle(pos, 3.8 * pulse, Color(1.0, 1.0, 0.96, 0.98 * pulse))
