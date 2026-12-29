extends Node2D
class_name BossGroundFXLayer

## Boss 卡通地面裂纹 (z=-3) 与上层冲击波/漫画星芒/刀光弧/描边碎屑粒子/车道告警层 (z=5)

const MAX_CRACKS := 8
const MAX_PARTICLES := 80
const MAX_SHOCKWAVES := 10
const MAX_ARCS := 6
const MAX_LANE_ALERTS := 5

const CRACK_RADIAL_A := "res://assets/effects/boss_cracks/boss_crack_radial_a.png"
const CRACK_RADIAL_B := "res://assets/effects/boss_cracks/boss_crack_radial_b.png"
const CRACK_SKID := "res://assets/effects/boss_cracks/boss_crack_skid.png"
const CRACK_SLASH := "res://assets/effects/boss_cracks/boss_crack_slash.png"
const CRACK_ICE := "res://assets/tiles/frozen_lake_crack_heavy.png"

static var _crack_tex_cache: Dictionary = {}
static var _crack_seq: int = 0

var _cracks: Array[Dictionary] = []
var _shockwaves: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _arcs: Array[Dictionary] = []
var _lanes: Array[Dictionary] = []
var _upper: _UpperFXNode = null


class _UpperFXNode extends Node2D:
	var owner_layer: BossGroundFXLayer = null
	func _draw() -> void:
		if owner_layer != null and is_instance_valid(owner_layer):
			owner_layer._draw_upper(self)


static func ensure(parent: Node) -> BossGroundFXLayer:
	if parent == null or not is_instance_valid(parent):
		return null
	var existing := parent.get_node_or_null("BossGroundFXLayer") as BossGroundFXLayer
	if existing != null:
		return existing
	var layer := BossGroundFXLayer.new()
	layer.name = "BossGroundFXLayer"
	parent.add_child(layer)
	return layer


func _ready() -> void:
	z_index = -3
	_upper = _UpperFXNode.new()
	_upper.name = "BossUpperFX"
	_upper.z_index = 5
	_upper.owner_layer = self
	add_child(_upper)
	set_process(false)


func _exit_tree() -> void:
	if _upper != null and is_instance_valid(_upper):
		_upper.owner_layer = null
	_upper = null
	_cracks.clear(); _shockwaves.clear(); _particles.clear(); _arcs.clear(); _lanes.clear()


static func get_crack_texture(style: String = "radial", variant: int = 0, is_ice: bool = false) -> Texture2D:
	var v := absi(variant) % 2
	var path := CRACK_ICE if is_ice else (CRACK_SKID if style == "lane_skid" else (CRACK_SLASH if style == "slash" else (CRACK_RADIAL_A if v == 0 else CRACK_RADIAL_B)))
	if _crack_tex_cache.has(path):
		return _crack_tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_crack_tex_cache[path] = tex
	return tex


func spawn_crack(pos: Vector2, scale_val: float = 1.0, style: String = "radial", tint: Color = Color(0.22, 0.13, 0.07)) -> void:
	_crack_seq += 1
	if _cracks.size() >= MAX_CRACKS:
		_cracks.pop_front()
	_cracks.append({
		"pos": pos,
		"style": style,
		"tint": tint,
		"scale": scale_val,
		"variant": _crack_seq % 2,
		"flip_h": (_crack_seq % 4) >= 2,
		"t": 0.0,
		"dur": 3.5,
	})
	set_process(true); _refresh_draw()


func spawn_shockwave(pos: Vector2, col: Color, max_radius: float, rings: int = 2, starburst: bool = true) -> void:
	if _shockwaves.size() >= MAX_SHOCKWAVES:
		_shockwaves.pop_front()
	var n_rings := clampi(rings, 1, 3)
	_shockwaves.append({"pos": pos, "col": col, "max_r": maxf(32.0, max_radius), "rings": n_rings, "star": starburst, "t": 0.0, "dur": 0.36 + float(n_rings - 1) * 0.08})
	set_process(true); _refresh_draw()


func spawn_debris(pos: Vector2, col: Color, count: int = 16, speed: float = 190.0, shape: String = "chunk") -> void:
	var room := MAX_PARTICLES - _particles.size()
	if room <= 0:
		return
	var n := mini(count, room)
	for i in range(n):
		var ang := randf_range(-PI * 0.94, -PI * 0.06) if shape != "star" else randf_range(0.0, TAU)
		var spd := randf_range(speed * 0.52, speed * 1.18)
		_particles.append({
			"pos": pos + Vector2(randf_range(-16.0, 16.0), randf_range(-12.0, 8.0)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd),
			"floor_y": pos.y + randf_range(12.0, 34.0),
			"bounced": false,
			"col": col.lightened(randf_range(0.0, 0.25)) if (i % 2 == 0) else col.darkened(0.15),
			"sz": randf_range(4.5, 8.5),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-9.0, 9.0),
			"shape": shape,
			"t": 0.0,
			"dur": randf_range(0.45, 0.80),
		})
	set_process(true); _refresh_draw()


func spawn_slash_arc(origin: Vector2, col: Color, radius: float = 108.0, sweep_rows: int = 3) -> void:
	if _arcs.size() >= MAX_ARCS:
		_arcs.pop_front()
	_arcs.append({"pos": origin, "col": col, "r": radius, "span": 0.82 + float(sweep_rows - 1) * 0.22, "t": 0.0, "dur": 0.28})
	set_process(true); _refresh_draw()


func spawn_lane_alert(row: int, col: Color = Color(1.0, 0.36, 0.16)) -> void:
	if _lanes.size() >= MAX_LANE_ALERTS:
		_lanes.pop_front()
	_lanes.append({"row": clampi(row, 0, GridManager.ROWS - 1), "col": col, "t": 0.0, "dur": 0.55})
	set_process(true); _refresh_draw()


func get_active_counts() -> Dictionary:
	return {"cracks": _cracks.size(), "particles": _particles.size(), "shockwaves": _shockwaves.size(), "arcs": _arcs.size(), "lanes": _lanes.size()}


func _process(delta: float) -> void:
	var dt := delta / maxf(0.05, Engine.time_scale)
	_tick_list(_cracks, dt)
	_tick_list(_shockwaves, dt)
	_tick_list(_arcs, dt)
	_tick_list(_lanes, dt)
	for i in range(_particles.size() - 1, -1, -1):
		var p := _particles[i]
		p["t"] = float(p["t"]) + dt
		if float(p["t"]) >= float(p["dur"]):
			_particles.remove_at(i); continue
		var vel := p["vel"] as Vector2
		vel.y += 460.0 * dt
		var pos := (p["pos"] as Vector2) + vel * dt
		var fy := float(p["floor_y"])
		if pos.y > fy and not bool(p["bounced"]):
			pos.y = fy
			vel.y = -absf(vel.y) * 0.36
			vel.x *= 0.65
			p["bounced"] = true
		p["pos"] = pos; p["vel"] = vel
		p["rot"] = float(p["rot"]) + float(p["vrot"]) * dt
	if _cracks.is_empty() and _shockwaves.is_empty() and _particles.is_empty() and _arcs.is_empty() and _lanes.is_empty():
		set_process(false)
	_refresh_draw()


func _tick_list(list: Array[Dictionary], dt: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		var d := list[i]
		d["t"] = float(d["t"]) + dt
		if float(d["t"]) >= float(d["dur"]):
			list.remove_at(i)


func _refresh_draw() -> void:
	if DisplayServer.get_name() == "headless":
		return
	queue_redraw()
	if _upper != null and is_instance_valid(_upper):
		_upper.queue_redraw()


func _draw() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for d in _cracks:
		var t := float(d["t"]); var dur := float(d["dur"])
		var a := clampf((dur - t) / 1.4, 0.0, 1.0)
		var pop := lerpf(0.72, 1.0, 1.0 - pow(1.0 - clampf(t / 0.09, 0.0, 1.0), 2.5))
		var style := str(d["style"])
		var tint := d["tint"] as Color
		var is_ice := tint.b > tint.r + 0.15
		var tex := get_crack_texture(style, int(d["variant"]), is_ice)
		if tex == null:
			continue
		var mod := Color(0.92, 0.98, 1.0, a * 0.95) if is_ice else (Color(1.12, 0.78, 0.56, a * 0.96) if (tint.r > 0.65 and tint.r > tint.b + 0.25) else Color(1.0, 1.0, 1.0, a * 0.95))
		var sc_base := float(d["scale"])
		var sc := sc_base * pop
		var base := d["pos"] as Vector2
		var sz := Vector2(156.0, 90.0) * sc
		var center := base
		if style == "lane_skid":
			sz = Vector2(228.0, 84.0) * sc
			center = base + Vector2(-92.0 * sc_base, 0.0)
		elif style == "slash":
			sz = Vector2(128.0, 156.0) * sc
			center = base + Vector2(-24.0 * sc_base, 0.0)
		elif is_ice:
			sz = Vector2(144.0, 88.0) * sc
		var flip_x := -1.0 if (bool(d["flip_h"]) and style == "radial") else 1.0
		draw_set_transform(center, 0.0, Vector2(flip_x, 1.0))
		draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, mod)
		draw_set_transform(Vector2.ZERO)


func _draw_upper(canvas: Node2D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ink := Color(0.09, 0.04, 0.03, 0.90)
	for l in _lanes:
		var row := int(l["row"]); var u := clampf(float(l["t"]) / float(l["dur"]), 0.0, 1.0)
		var c := l["col"] as Color; c.a = (1.0 - u) * 0.36
		var r := Rect2(Vector2(GridManager.GRID_START_X, GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y), Vector2(float(GridManager.COLS) * GridManager.CELL_SIZE.x, GridManager.CELL_SIZE.y))
		canvas.draw_rect(r, c)
		c.a = (1.0 - u) * 0.85
		canvas.draw_rect(r, c, false, 4.0)
	for sw in _shockwaves:
		var t := float(sw["t"]); var dur := float(sw["dur"]); var u := clampf(t / dur, 0.0, 1.0)
		var pos := sw["pos"] as Vector2; var col := sw["col"] as Color; var max_r := float(sw["max_r"])
		for ri in range(int(sw["rings"])):
			var ru := clampf((t - float(ri) * 0.05) / maxf(0.1, dur - float(ri) * 0.05), 0.0, 1.0)
			if ru <= 0.0: continue
			var eased := 1.0 - pow(1.0 - ru, 2.2)
			var rad := lerpf(14.0, max_r * (1.0 - float(ri) * 0.16), eased)
			var w := maxf(1.8, (8.0 - float(ri) * 2.0) * (1.0 - ru))
			var rc := Color(1.0, 0.96, 0.84, (1.0 - ru) * 0.95) if ri == 1 else Color(col.r, col.g, col.b, (1.0 - ru) * 0.92)
			if ri == 0: canvas.draw_arc(pos, rad, 0.0, TAU, 36, Color(ink.r, ink.g, ink.b, (1.0 - ru) * 0.80), w + 3.0)
			canvas.draw_arc(pos, rad, 0.0, TAU, 36, rc, w)
		if bool(sw["star"]) and u < 0.45:
			var su := u / 0.45
			var s_pts := PackedVector2Array()
			for k in range(16):
				var ang := float(k) * (TAU / 16.0)
				var rr := (max_r * (0.48 if (k % 2 == 0) else 0.19)) * (0.65 + 0.35 * su)
				s_pts.append(pos + Vector2(cos(ang), sin(ang)) * rr)
			canvas.draw_colored_polygon(s_pts, Color(1.0, 0.96, 0.82, (1.0 - su) * 0.78))
	for a in _arcs:
		var u := clampf(float(a["t"]) / float(a["dur"]), 0.0, 1.0)
		var pos := a["pos"] as Vector2; var col := a["col"] as Color; var rr := float(a["r"]); var span := float(a["span"])
		var a0 := PI - span; var a1 := PI + span
		canvas.draw_arc(pos, rr, a0, a1, 24, Color(ink.r, ink.g, ink.b, (1.0 - u) * 0.85), maxf(3.0, 22.0 * (1.0 - u)))
		canvas.draw_arc(pos, rr, a0, a1, 24, Color(col.r, col.g, col.b, (1.0 - u) * 0.95), maxf(2.0, 15.0 * (1.0 - u)))
		canvas.draw_arc(pos, rr + 2.0, a0 + 0.15, a1 - 0.15, 20, Color(1.0, 0.98, 0.88, (1.0 - u) * 0.95), maxf(1.5, 6.0 * (1.0 - u)))
	for p in _particles:
		var u := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
		var c := p["col"] as Color; c.a = 1.0 - u * u
		var ic := Color(ink.r, ink.g, ink.b, c.a * 0.9)
		var pos := p["pos"] as Vector2; var sz := float(p["sz"]); var rot := float(p["rot"])
		var sh := str(p["shape"])
		if sh == "leaf":
			var pts := PackedVector2Array([pos + Vector2(-sz, 0).rotated(rot), pos + Vector2(0, -sz * 0.55).rotated(rot), pos + Vector2(sz, 0).rotated(rot), pos + Vector2(0, sz * 0.55).rotated(rot)])
			canvas.draw_colored_polygon(pts, c); canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), ic, 1.6)
		elif sh == "bone" or sh == "shard":
			var pts := PackedVector2Array([pos + Vector2(-sz * 1.1, -sz * 0.35).rotated(rot), pos + Vector2(sz * 1.1, 0).rotated(rot), pos + Vector2(-sz * 0.6, sz * 0.45).rotated(rot)])
			canvas.draw_colored_polygon(pts, c); canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), ic, 1.6)
		else:
			canvas.draw_circle(pos, sz * 0.72, ic); canvas.draw_circle(pos, sz * 0.50, c)
