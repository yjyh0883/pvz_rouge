extends Node2D
class_name BossAfterimageFX

## Boss 高机动残影发生器 (z=4)：加法混合半透明帧剪影与步进拖尾，受 reduced_motion 与硬上限约束

const MAX_GHOSTS := 16
const MAX_TRAILS := 8

var _ghosts: Array[Dictionary] = []
var _trails: Array[Dictionary] = []


static func ensure(parent: Node) -> BossAfterimageFX:
	if parent == null or not is_instance_valid(parent):
		return null
	var existing := parent.get_node_or_null("BossAfterimageFX") as BossAfterimageFX
	if existing != null:
		return existing
	var fx := BossAfterimageFX.new()
	fx.name = "BossAfterimageFX"
	parent.add_child(fx)
	return fx


func _ready() -> void:
	z_index = 4
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	set_process(false)


func _exit_tree() -> void:
	_ghosts.clear()
	_trails.clear()


func spawn_ghost(zb: Node2D, tint: Color, dur: float = 0.28, alpha: float = 0.62, pos_override: Vector2 = Vector2.INF, age_offset: float = 0.0) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var sp: AnimatedSprite2D = zb.get("anim_sprite") as AnimatedSprite2D
	var tex: Texture2D = null
	var sp_pos: Vector2 = Vector2.ZERO
	var sc: Vector2 = zb.scale
	var rot: float = 0.0
	var centered: bool = true
	var off: Vector2 = Vector2.ZERO
	if sp != null and is_instance_valid(sp):
		if sp.sprite_frames != null and sp.sprite_frames.has_animation(sp.animation):
			var fc: int = sp.sprite_frames.get_frame_count(sp.animation)
			if fc > 0:
				tex = sp.sprite_frames.get_frame_texture(sp.animation, clampi(sp.frame, 0, fc - 1))
		sp_pos = sp.position * zb.scale
		sc = sp.scale * zb.scale
		rot = sp.rotation
		centered = sp.centered
		off = sp.offset
		if sp.flip_h:
			sc.x = -absf(sc.x)
			sp_pos.x = -sp_pos.x
	var base_pos: Vector2 = pos_override if pos_override.is_finite() else zb.position
	var eff_alpha: float = alpha * (0.55 if BossCinematicDirector.reduced_motion else 1.0)
	if _ghosts.size() >= MAX_GHOSTS:
		_ghosts.pop_front()
	_ghosts.append({
		"pos": base_pos + sp_pos,
		"tex": tex,
		"tint": tint,
		"alpha": clampf(eff_alpha, 0.08, 0.90),
		"sc": sc,
		"rot": rot,
		"centered": centered,
		"off": off,
		"t": maxf(0.0, age_offset),
		"dur": maxf(0.08, dur),
	})
	set_process(true)
	if DisplayServer.get_name() != "headless":
		queue_redraw()


func spawn_step_trail(zb: Node2D, from_pos: Vector2, to_pos: Vector2, tint: Color, count: int = 4, dur: float = 0.30) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var n: int = mini(count, 2) if BossCinematicDirector.reduced_motion else clampi(count, 1, 6)
	for i: int in range(n):
		var frac: float = float(i) / float(n)
		var pos: Vector2 = from_pos.lerp(to_pos, frac)
		var age_off: float = (1.0 - frac) * 0.07
		var a: float = lerpf(0.42, 0.72, frac)
		spawn_ghost(zb, tint, dur, a, pos, age_off)


func start_trail(zb: Node2D, tint: Color, count: int = 4, interval: float = 0.06, dur: float = 0.28) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var n: int = mini(count, 2) if BossCinematicDirector.reduced_motion else clampi(count, 1, 6)
	if _trails.size() >= MAX_TRAILS:
		_trails.pop_front()
	_trails.append({
		"owner_id": zb.get_instance_id(),
		"tint": tint,
		"rem": n,
		"interval": maxf(0.02, interval),
		"timer": 0.0,
		"dur": maxf(0.10, dur),
	})
	set_process(true)


func get_active_count() -> int:
	return _ghosts.size()


func get_trail_count() -> int:
	return _trails.size()


func clear_all() -> void:
	_ghosts.clear()
	_trails.clear()
	set_process(false)
	if DisplayServer.get_name() != "headless":
		queue_redraw()


func _process(delta: float) -> void:
	var dt: float = delta / maxf(0.05, Engine.time_scale)
	for i: int in range(_trails.size() - 1, -1, -1):
		var tr: Dictionary = _trails[i]
		var obj: Object = instance_from_id(int(tr["owner_id"]))
		var zb: Node2D = obj as Node2D
		if zb == null or not is_instance_valid(zb) or zb.get("is_active") == false:
			_trails.remove_at(i)
			continue
		var rem_t: float = float(tr["timer"]) - dt
		if rem_t <= 0.0:
			spawn_ghost(zb, tr["tint"] as Color, float(tr["dur"]), 0.58)
			tr["rem"] = int(tr["rem"]) - 1
			rem_t = float(tr["interval"])
		tr["timer"] = rem_t
		if int(tr["rem"]) <= 0:
			_trails.remove_at(i)
	for i: int in range(_ghosts.size() - 1, -1, -1):
		var g: Dictionary = _ghosts[i]
		g["t"] = float(g["t"]) + dt
		if float(g["t"]) >= float(g["dur"]):
			_ghosts.remove_at(i)
	if _ghosts.is_empty() and _trails.is_empty():
		set_process(false)
	if DisplayServer.get_name() != "headless":
		queue_redraw()


func _draw() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for g: Dictionary in _ghosts:
		var tex: Texture2D = g["tex"] as Texture2D
		if tex == null:
			continue
		var u: float = clampf(float(g["t"]) / float(g["dur"]), 0.0, 1.0)
		var base_c: Color = g["tint"] as Color
		var c: Color = Color(base_c.r, base_c.g, base_c.b, float(g["alpha"]) * (1.0 - u) * (1.0 - u * 0.4))
		var sc: Vector2 = g["sc"] as Vector2
		var off: Vector2 = g["off"] as Vector2
		var draw_origin: Vector2 = (-tex.get_size() * 0.5 + off) if bool(g["centered"]) else off
		draw_set_transform(g["pos"] as Vector2, float(g["rot"]), sc)
		draw_texture(tex, draw_origin, c)
	draw_set_transform(Vector2.ZERO)
