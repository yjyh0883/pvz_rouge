extends Node2D
class_name BossDomainOverlay

## Boss 专属领域氛围层 (z=38)：严格低于 BossCinematicDirector(39)、TacticalController(41) 与 Sun(45)
## 粒子与丝幕严格限定在四周边缘带，中心 75% 作战安全区 [165..1115, 112..608] 零遮挡。

const MAX_MOTES := 28
const VIEW_W := 1280.0
const VIEW_H := 720.0

var _owners: Dictionary = {}
var _theme: String = "ember"
var _accent: Color = Color(0.95, 0.48, 0.22)
var _intensity: float = 0.0
var _target_intensity: float = 0.0
var _t: float = 0.0
var _motes: Array[Dictionary] = []


static func ensure(parent: Node) -> BossDomainOverlay:
	if parent == null or not is_instance_valid(parent):
		return null
	var existing := parent.get_node_or_null("BossDomainOverlay") as BossDomainOverlay
	if existing != null:
		return existing
	var ov := BossDomainOverlay.new()
	ov.name = "BossDomainOverlay"
	parent.add_child(ov)
	return ov


static func theme_for_boss(boss_id: String, cfg: BossSkillConfig = null) -> String:
	match boss_id:
		"pansidong_queen": return "silk"
		"baiguling_banner": return "soul"
		"baiguling_lord": return "blade"
		"red_eye_tyrant": return "ember"
		"dr_zomboss": return "ember"
	if cfg != null:
		if cfg.profile_id.begins_with("spider_queen"): return "silk"
		if cfg.profile_id.begins_with("baiguling_marshal") or cfg.profile_id == "baiguling_ending": return "soul"
		if cfg.profile_id.begins_with("baiguling_lord"): return "blade"
		if cfg.profile_id.begins_with("red_eye_tyrant"): return "ember"
	return "ember"


func _ready() -> void:
	z_index = 38
	set_process(false)


func _exit_tree() -> void:
	_owners.clear()
	_motes.clear()


func acquire(owner_id: int, boss_id: String, phase: int = 1, accent: Color = Color(0.95, 0.48, 0.22), cfg: BossSkillConfig = null) -> void:
	var th: String = theme_for_boss(boss_id, cfg)
	_owners[owner_id] = {"theme": th, "phase": clampi(phase, 1, 3), "boost": 0.0, "accent": accent}
	_recompute_target()
	set_process(true)
	if DisplayServer.get_name() != "headless":
		queue_redraw()


func set_phase(owner_id: int, phase: int) -> void:
	if not _owners.has(owner_id):
		return
	var d: Dictionary = _owners[owner_id] as Dictionary
	d["phase"] = clampi(phase, 1, 3)
	_owners[owner_id] = d
	_recompute_target()
	set_process(true)


func set_boost(owner_id: int, boost: float) -> void:
	if not _owners.has(owner_id):
		return
	var d: Dictionary = _owners[owner_id] as Dictionary
	d["boost"] = clampf(boost, 0.0, 0.30)
	_owners[owner_id] = d
	_recompute_target()
	set_process(true)


func release(owner_id: int) -> void:
	_owners.erase(owner_id)
	_recompute_target()
	set_process(true)


func get_state() -> Dictionary:
	return {
		"theme": _theme,
		"intensity": _intensity,
		"target_intensity": _target_intensity,
		"owners": _owners.size(),
		"motes": _motes.size(),
	}


func _recompute_target() -> void:
	var best_t: float = 0.0
	var best_theme: String = _theme
	var best_col: Color = _accent
	for oid_v in _owners.keys():
		var d: Dictionary = _owners[oid_v] as Dictionary
		var ph: int = int(d["phase"])
		var base_i: float = 0.45 if ph <= 1 else (0.68 if ph == 2 else 0.90)
		var val: float = clampf(base_i + float(d["boost"]), 0.0, 1.0)
		if val >= best_t:
			best_t = val
			best_theme = str(d["theme"])
			best_col = d["accent"] as Color
	if BossCinematicDirector.reduced_motion:
		best_t *= 0.45
	_target_intensity = best_t
	_theme = best_theme
	_accent = best_col


func _spawn_edge_mote() -> Dictionary:
	var edge: int = randi() % 4
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	match edge:
		0:
			pos = Vector2(randf_range(24.0, VIEW_W - 24.0), randf_range(8.0, 96.0))
			vel = Vector2(randf_range(-16.0, 16.0), randf_range(6.0, 18.0))
		1:
			pos = Vector2(randf_range(24.0, VIEW_W - 24.0), randf_range(624.0, VIEW_H - 12.0))
			vel = Vector2(randf_range(-14.0, 14.0), randf_range(-24.0, -8.0))
		2:
			pos = Vector2(randf_range(16.0, 148.0), randf_range(108.0, 612.0))
			vel = Vector2(randf_range(-6.0, 8.0), randf_range(-28.0, -10.0) if _theme != "silk" else randf_range(6.0, 20.0))
		_:
			pos = Vector2(randf_range(1132.0, VIEW_W - 16.0), randf_range(108.0, 612.0))
			vel = Vector2(randf_range(-8.0, 6.0), randf_range(-28.0, -10.0) if _theme != "silk" else randf_range(6.0, 20.0))
	return {"pos": pos, "vel": vel, "sz": randf_range(2.6, 5.8), "ph": randf_range(0.0, TAU), "edge": edge}


func _process(delta: float) -> void:
	var dt: float = delta / maxf(0.05, Engine.time_scale)
	_t += dt
	var dirty: bool = false
	for oid_v in _owners.keys():
		var obj: Object = instance_from_id(int(oid_v))
		if obj == null or not is_instance_valid(obj) or obj.get("is_active") == false:
			_owners.erase(oid_v)
			dirty = true
	if dirty:
		_recompute_target()
	var rate: float = 1.2 if _target_intensity > _intensity else 1.0
	_intensity = move_toward(_intensity, _target_intensity, dt * rate)
	var desired: int = int(round(float(MAX_MOTES) * clampf(_intensity, 0.0, 1.0)))
	while _motes.size() < desired:
		_motes.append(_spawn_edge_mote())
	if _motes.size() > desired:
		_motes.resize(desired)
	for i: int in range(_motes.size()):
		var m: Dictionary = _motes[i]
		var pos: Vector2 = (m["pos"] as Vector2) + (m["vel"] as Vector2) * dt
		if pos.x < 4.0 or pos.x > VIEW_W - 4.0 or pos.y < 2.0 or pos.y > VIEW_H - 2.0 or (pos.x > 165.0 and pos.x < 1115.0 and pos.y > 112.0 and pos.y < 608.0):
			_motes[i] = _spawn_edge_mote()
		else:
			m["pos"] = pos
	if _intensity <= 0.004 and _owners.is_empty():
		_intensity = 0.0
		_motes.clear()
		set_process(false)
	if DisplayServer.get_name() != "headless":
		queue_redraw()


func _draw() -> void:
	if DisplayServer.get_name() == "headless" or _intensity <= 0.004:
		return
	var base_col: Color = Color(0.24, 0.08, 0.34) if _theme == "silk" else (Color(0.08, 0.22, 0.28) if _theme == "soul" else (Color(0.10, 0.20, 0.16) if _theme == "blade" else _accent.darkened(0.55)))
	var mote_col: Color = Color(0.84, 0.46, 1.0) if _theme == "silk" else (Color(0.52, 0.96, 0.94) if _theme == "soul" else (Color(0.82, 0.96, 0.72) if _theme == "blade" else _accent.lightened(0.25)))
	var rim_a: float = clampf(0.16 * _intensity, 0.0, 0.16)
	var edge_c: Color = Color(base_col.r, base_col.g, base_col.b, rim_a)
	draw_rect(Rect2(0.0, 0.0, VIEW_W, 56.0), edge_c)
	draw_rect(Rect2(0.0, VIEW_H - 56.0, VIEW_W, 56.0), edge_c)
	draw_rect(Rect2(0.0, 56.0, 48.0, VIEW_H - 112.0), edge_c)
	draw_rect(Rect2(VIEW_W - 48.0, 56.0, 48.0, VIEW_H - 112.0), edge_c)
	if _theme == "silk":
		var strand_xs: Array[float] = [92.0, 146.0, 290.0, 990.0, 1134.0, 1196.0]
		for idx: int in range(strand_xs.size()):
			var sx: float = strand_xs[idx]
			var sway: float = sin(_t * 1.6 + float(idx) * 1.3) * 8.0
			var len_y: float = (58.0 + float(idx % 3) * 20.0) * (0.65 + 0.35 * _intensity)
			var pts := PackedVector2Array([Vector2(sx, 0.0), Vector2(sx + sway * 0.5, len_y * 0.5), Vector2(sx + sway, len_y)])
			draw_polyline(pts, Color(0.84, 0.62, 1.0, 0.36 * _intensity), 1.8, true)
			draw_circle(pts[2], 3.0, Color(0.92, 0.72, 1.0, 0.42 * _intensity))
	elif _theme == "blade":
		var wave_c := Color(0.32, 0.66, 0.56, 0.14 * _intensity)
		for band: int in range(2):
			var base_y: float = 696.0 - float(band) * 26.0
			var pts := PackedVector2Array()
			for k: int in range(9):
				var bx: float = float(k) * (VIEW_W / 8.0)
				pts.append(Vector2(bx, base_y + sin(_t * 2.1 + float(k) * 0.9 + float(band)) * 7.0))
			draw_polyline(pts, wave_c, 22.0, true)
	for m: Dictionary in _motes:
		var pos: Vector2 = m["pos"] as Vector2
		var pulse: float = 0.60 + 0.40 * sin(_t * 3.8 + float(m["ph"]))
		var sz: float = float(m["sz"]) * (0.8 + 0.25 * pulse)
		draw_circle(pos, sz * 1.9, Color(mote_col.r, mote_col.g, mote_col.b, 0.16 * _intensity * pulse))
		draw_circle(pos, sz * 0.85, Color(mote_col.r, mote_col.g, mote_col.b, 0.62 * _intensity * pulse))
