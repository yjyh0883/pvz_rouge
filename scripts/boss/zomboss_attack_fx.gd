extends Node2D
class_name ZombossAttackFX

## 僵王博士原版贴图粒子与地面贴花层（零 Autoload 静态引用）
## self(z=-2): 地面弹坑/灼痕/霜痕与房车投影; _mix_layer(z=10): 普通粒子; _add_layer(z=11): ADD 发光粒子

const FX_DIR := "res://assets/zombies/dr_zomboss/fx/"
const JALA_EXPLODE_DIR := "res://assets/effects/jalapeno_explode/"
const MAX_DECALS := 40
const MAX_PARTICLES := 200
const MAX_EVENTS := 32

static var _tex_cache: Dictionary = {}

var _decals: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _rv_shadow_active: bool = false
var _rv_shadow_pos: Vector2 = Vector2.ZERO
var _rv_shadow_prog: float = 0.0
var _mix_layer: _PassCanvas = null
var _add_layer: _PassCanvas = null
var recent_events: Array[String] = []


class _PassCanvas extends Node2D:
	var owner_fx: ZombossAttackFX = null
	var use_add: bool = false
	func _draw() -> void:
		if owner_fx != null and is_instance_valid(owner_fx):
			owner_fx._draw_particles(self, use_add)


static func ensure(parent: Node) -> ZombossAttackFX:
	if parent == null or not is_instance_valid(parent): return null
	var existing := parent.get_node_or_null("ZombossAttackFX") as ZombossAttackFX
	if existing != null: return existing
	var layer := ZombossAttackFX.new()
	layer.name = "ZombossAttackFX"
	parent.add_child(layer)
	return layer


static func load_fx_tex(stem: String) -> Texture2D:
	if stem == "": return null
	var key := "fx:" + stem
	if _tex_cache.has(key): return _tex_cache[key] as Texture2D
	var path := FX_DIR + stem + ".png"
	if not ResourceLoader.exists(path): return null
	var tex := load(path) as Texture2D
	_tex_cache[key] = tex
	return tex


static func load_part_tex(stem: String) -> Texture2D:
	return ZombossReanimPlayer.load_part_texture(stem)


static func load_jalapeno_frame(idx: int) -> Texture2D:
	var clamped := clampi(idx, 0, 7)
	var key := "jala:%d" % clamped
	if _tex_cache.has(key): return _tex_cache[key] as Texture2D
	var path := "%sframe_%02d.png" % [JALA_EXPLODE_DIR, clamped]
	if not ResourceLoader.exists(path): return null
	var tex := load(path) as Texture2D
	_tex_cache[key] = tex
	return tex


func _ready() -> void:
	z_index = -2
	_mix_layer = _PassCanvas.new()
	_mix_layer.name = "ZombossFxMixLayer"; _mix_layer.z_index = 10
	_mix_layer.owner_fx = self; _mix_layer.use_add = false
	add_child(_mix_layer)
	_add_layer = _PassCanvas.new()
	_add_layer.name = "ZombossFxAddLayer"; _add_layer.z_index = 11
	_add_layer.owner_fx = self; _add_layer.use_add = true
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_layer.material = mat
	add_child(_add_layer)
	set_process(false)


func _exit_tree() -> void:
	if _mix_layer != null and is_instance_valid(_mix_layer): _mix_layer.owner_fx = null
	if _add_layer != null and is_instance_valid(_add_layer): _add_layer.owner_fx = null
	_mix_layer = null; _add_layer = null
	_decals.clear(); _particles.clear(); recent_events.clear()


func record_event(event_name: String) -> void:
	if recent_events.size() >= MAX_EVENTS: recent_events.pop_front()
	recent_events.append(event_name)


func set_rv_shadow(center: Vector2, progress: float) -> void:
	_rv_shadow_active = true; _rv_shadow_pos = center; _rv_shadow_prog = clampf(progress, 0.0, 1.0)
	set_process(true); _refresh_draw()


func clear_rv_shadow() -> void:
	if not _rv_shadow_active: return
	_rv_shadow_active = false; _rv_shadow_prog = 0.0
	if _decals.is_empty() and _particles.is_empty(): set_process(false)
	_refresh_draw()


func add_decal(spec: Dictionary) -> void:
	if spec.get("tex", null) == null: return
	if _decals.size() >= MAX_DECALS: _decals.pop_front()
	_decals.append({
		"tex": spec.get("tex"), "frames": maxi(1, int(spec.get("frames", 1))),
		"frame_idx": int(spec.get("frame_idx", 0)), "pos": spec.get("pos", Vector2.ZERO) as Vector2,
		"scale": float(spec.get("scale", 1.0)), "rot": float(spec.get("rot", 0.0)),
		"alpha": float(spec.get("alpha", 1.0)), "t": 0.0, "dur": maxf(0.1, float(spec.get("dur", 3.0))),
		"fade_in": maxf(0.0, float(spec.get("fade_in", 0.08))),
		"tint": spec.get("tint", Color.WHITE) as Color, "key": str(spec.get("key", "")),
	})
	set_process(true); _refresh_draw()


func add_particle(spec: Dictionary) -> void:
	if spec.get("tex", null) == null: return
	if _particles.size() >= MAX_PARTICLES: _particles.pop_front()
	var s0 := float(spec.get("scale0", 1.0))
	_particles.append({
		"tex": spec.get("tex"), "frames": maxi(1, int(spec.get("frames", 1))),
		"frame_idx": int(spec.get("frame_idx", 0)), "anim_fps": float(spec.get("anim_fps", 0.0)),
		"pos": spec.get("pos", Vector2.ZERO) as Vector2, "vel": spec.get("vel", Vector2.ZERO) as Vector2,
		"gravity": float(spec.get("gravity", 0.0)), "drag": float(spec.get("drag", 0.0)),
		"floor_y": float(spec.get("floor_y", 99999.0)), "bounce": float(spec.get("bounce", 0.0)),
		"scale0": s0, "scale1": float(spec.get("scale1", s0)),
		"rot": float(spec.get("rot", 0.0)), "vrot": float(spec.get("vrot", 0.0)),
		"alpha": float(spec.get("alpha", 1.0)), "t": 0.0, "dur": maxf(0.05, float(spec.get("dur", 0.5))),
		"tint": spec.get("tint", Color.WHITE) as Color, "additive": bool(spec.get("additive", false)),
	})
	set_process(true); _refresh_draw()


func has_decal_key(key: String) -> bool:
	for d: Dictionary in _decals:
		if str(d.get("key", "")) == key: return true
	return false


func get_fx_stats() -> Dictionary:
	return {
		"decals": _decals.size(), "particles": _particles.size(),
		"has_rv_shadow": _rv_shadow_active, "recent_events": recent_events.duplicate(),
		"is_processing": is_processing(),
	}


func _process(delta: float) -> void:
	var dt := delta / maxf(0.05, Engine.time_scale)
	for i in range(_decals.size() - 1, -1, -1):
		var d: Dictionary = _decals[i]
		d["t"] = float(d["t"]) + dt
		if float(d["t"]) >= float(d["dur"]): _decals.remove_at(i)
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		var t_next := float(p["t"]) + dt
		if t_next >= float(p["dur"]): _particles.remove_at(i); continue
		p["t"] = t_next
		var vel := p["vel"] as Vector2
		vel.y += float(p["gravity"]) * dt
		var drag := float(p["drag"])
		if drag > 0.0: vel *= maxf(0.0, 1.0 - drag * dt)
		var pos := (p["pos"] as Vector2) + vel * dt
		var fy := float(p["floor_y"]); var bnc := float(p["bounce"])
		if bnc > 0.0 and pos.y > fy and vel.y > 0.0:
			pos.y = fy; vel.y = -vel.y * bnc; vel.x *= 0.68; p["vrot"] = float(p["vrot"]) * 0.65
		p["pos"] = pos; p["vel"] = vel; p["rot"] = float(p["rot"]) + float(p["vrot"]) * dt
	if _decals.is_empty() and _particles.is_empty() and not _rv_shadow_active: set_process(false)
	_refresh_draw()


func _refresh_draw() -> void:
	if DisplayServer.get_name() == "headless": return
	queue_redraw()
	if _mix_layer != null and is_instance_valid(_mix_layer): _mix_layer.queue_redraw()
	if _add_layer != null and is_instance_valid(_add_layer): _add_layer.queue_redraw()


func _draw_sprite_frame(canvas: Node2D, tex: Texture2D, frames: int, frame_idx: int, pos: Vector2, rot: float, sc: float, col: Color) -> void:
	if tex == null or sc <= 0.001 or col.a <= 0.004: return
	var sz := tex.get_size(); var fc := maxi(1, frames); var fi := clampi(frame_idx, 0, fc - 1)
	var fw := sz.x / float(fc); var fh := sz.y
	canvas.draw_set_transform(pos, rot, Vector2(sc, sc))
	canvas.draw_texture_rect_region(tex, Rect2(-fw * 0.5, -fh * 0.5, fw, fh), Rect2(fw * float(fi), 0.0, fw, fh), col)


func _draw() -> void:
	if DisplayServer.get_name() == "headless": return
	for d: Dictionary in _decals:
		var t := float(d["t"]); var dur := float(d["dur"]); var fi := float(d["fade_in"])
		var a_in := clampf(t / fi, 0.0, 1.0) if fi > 0.001 else 1.0
		var u := clampf(t / dur, 0.0, 1.0)
		var a_out := 1.0 if u < 0.72 else clampf((1.0 - u) / 0.28, 0.0, 1.0)
		var tint := d["tint"] as Color
		var sc := float(d["scale"]) * lerpf(0.86, 1.0, minf(1.0, u * 4.5))
		_draw_sprite_frame(self, d["tex"] as Texture2D, int(d["frames"]), int(d["frame_idx"]), d["pos"] as Vector2, float(d["rot"]), sc, Color(tint.r, tint.g, tint.b, float(d["alpha"]) * a_in * a_out))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _rv_shadow_active:
		var sc := lerpf(0.35, 1.15, _rv_shadow_prog); var a := lerpf(0.12, 0.56, _rv_shadow_prog)
		var base := _rv_shadow_pos + Vector2(0.0, 26.0)
		for layer: Array in [[138.0 * sc, 54.0 * sc, a * 0.45], [104.0 * sc, 38.0 * sc, a * 0.70]]:
			var pts := PackedVector2Array()
			for i: int in range(24):
				var ang := float(i) * (TAU / 24.0)
				pts.append(base + Vector2(cos(ang) * float(layer[0]), sin(ang) * float(layer[1])))
			draw_colored_polygon(pts, Color(0.04, 0.02, 0.03, float(layer[2])))


func _draw_particles(canvas: Node2D, want_add: bool) -> void:
	if DisplayServer.get_name() == "headless": return
	for p: Dictionary in _particles:
		if bool(p["additive"]) != want_add: continue
		var t := float(p["t"]); var u := clampf(t / float(p["dur"]), 0.0, 1.0)
		var a := float(p["alpha"]) * (1.0 if u < 0.55 else clampf((1.0 - u) / 0.45, 0.0, 1.0))
		var sc := lerpf(float(p["scale0"]), float(p["scale1"]), u)
		var frames := int(p["frames"]); var fps := float(p["anim_fps"]); var fi := int(p["frame_idx"])
		if fps > 0.01 and frames > 1: fi = clampi(int(floor(t * fps)), 0, frames - 1)
		var tint := p["tint"] as Color
		_draw_sprite_frame(canvas, p["tex"] as Texture2D, frames, fi, p["pos"] as Vector2, float(p["rot"]), sc, Color(tint.r, tint.g, tint.b, a))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
