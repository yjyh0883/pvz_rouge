extends Node2D
class_name BossVisualFX

## 首领专属冠冕、红眼强化辉光、阶段光环（P1/P2/P3）与蓄力预警绘制器（挂于 ZombieBase 下）

var boss: ZombieBase = null
var config: BossSkillConfig = null
var phase: int = 1
var is_charging: bool = false
var _t: float = 0.0
var _pulse: float = 0.0
var _crown_offset: Vector2 = Vector2(-10.0, -76.0)
var _eye_offset: Vector2 = Vector2(-24.0, -56.0)

const CROWN_OFFSETS := {
	"crimson_spike": Vector2(-12.0, -78.0),
	"siege_gold": Vector2(-2.0, -90.0),
	"disco_prism": Vector2(-8.0, -82.0),
	"frost_crystal": Vector2(-12.0, -88.0),
	"silk_tiara": Vector2(-4.0, -92.0),
	"jester_bell": Vector2(-6.0, -82.0),
	"iron_red_eye": Vector2(-14.0, -106.0),
	"bone_horn": Vector2(-14.0, -82.0),
	"moon_crescent": Vector2(-8.0, -84.0),
}


static func attach_to_boss(zb: ZombieBase, cfg: BossSkillConfig, defer_add: bool = false) -> BossVisualFX:
	if zb == null or not is_instance_valid(zb):
		return null
	var existing := zb.get_node_or_null("BossVisualFX") as BossVisualFX
	if existing != null:
		existing.setup(zb, cfg)
		return existing
	var fx := BossVisualFX.new()
	fx.name = "BossVisualFX"
	fx.setup(zb, cfg)
	if defer_add:
		zb.call_deferred("add_child", fx)
	else:
		zb.add_child(fx)
	return fx


func setup(p_boss: ZombieBase, p_cfg: BossSkillConfig) -> void:
	boss = p_boss
	config = p_cfg
	z_index = 4
	var style := config.crown_style if config != null else "gold"
	_crown_offset = CROWN_OFFSETS.get(style, Vector2(-10.0, -78.0)) as Vector2
	_eye_offset = Vector2(-24.0, -78.0) if style == "iron_red_eye" else Vector2(-18.0, -58.0)
	set_process(true)
	queue_redraw()


func sync_phase(new_phase: int) -> void:
	if new_phase > phase:
		_pulse = 1.0
	phase = maxi(1, new_phase)
	queue_redraw()


func set_charging(val: bool) -> void:
	is_charging = val
	queue_redraw()


func on_skill_cast(_skill_id: String) -> void:
	_pulse = 0.85
	queue_redraw()


func _process(delta: float) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_active:
		set_process(false)
		return
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 2.2)
	queue_redraw()


static func suppress_head_overlay(z: ZombieBase) -> bool:
	# Independent captain and T1 humanoid bosses have baked helmets and separate boss plates.
	return ZombieTackleCaptain.is_captain(z) or ZombieEarlyBossVisuals.is_early_humanoid(z)


func _draw() -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_active or ZombossBattleController.is_zomboss(boss):
		return
	var style := config.crown_style if config != null else "gold"
	var accent := config.accent_color if config != null else Color(1.0, 0.84, 0.24, 1.0)
	var bob := sin(_t * (3.2 + float(phase) * 0.9)) * 2.6
	_draw_ground_aura(accent)
	if is_charging:
		_draw_charge_ring(accent)
	if suppress_head_overlay(boss): return
	if style == "iron_red_eye":
		_draw_red_eyes(bob)
	if not ((style == "silk_tiara" and ZombieQueenVisuals.is_queen(boss)) or ZombieMarshalVisuals.is_marshal(boss) or ZombieBoneLord.is_lord(boss) or ZombieRedEyeTyrant.is_tyrant(boss)): _draw_crown(style, accent, _crown_offset + Vector2(0.0, bob))
	if phase >= 2 and not ZombieBoneLord.is_lord(boss) and not ZombieRedEyeTyrant.is_tyrant(boss):
		_draw_phase_orbits(accent, _crown_offset + Vector2(0.0, bob))


func _draw_ground_aura(accent: Color) -> void:
	var c := Vector2(0.0, 34.0)
	var rx := 40.0 + float(phase - 1) * 4.0 + sin(_t * 2.4) * 1.4
	var ry := rx * 0.32
	var warn_u: float = 0.0
	if BossEscapeService.is_timed_boss(boss) and boss.trait_state.has("_boss_timer_start_sec"):
		var rem: float = BossEscapeService.get_remaining_timeout_sec(boss)
		if rem <= BossEscapeService.WARN_WINDOW_SEC:
			warn_u = clampf(1.0 - rem / BossEscapeService.WARN_WINDOW_SEC, 0.0, 1.0)
	var active_boost := is_charging or _pulse > 0.05
	if warn_u > 0.0:
		var w_col := Color(1.0, 0.24, 0.18, 1.0)
		var ring_a := 0.45 + 0.42 * absf(sin(_t * (4.0 + warn_u * 9.0)))
		_draw_ellipse_fill(c, rx, ry, Color(w_col.r, w_col.g, w_col.b, ring_a * 0.24))
		_draw_dashed_ellipse_ring(c, rx, ry, Color(w_col.r, w_col.g, w_col.b, ring_a), 2.4)
		var p := fmod(_t * (1.2 + warn_u * 1.4), 1.0)
		var erx := rx + p * 26.0
		_draw_dashed_ellipse_ring(c, erx, erx * 0.32, Color(w_col.r, w_col.g, w_col.b, (1.0 - p) * (0.45 + warn_u * 0.35)), 1.6)
		return
	var sp_push := BossPatrolHelper.is_strong_push(boss)
	var aura_col := accent.lerp(Color(0.96, 0.28, 0.22), 0.48) if sp_push else accent
	var idle_a := clampf(0.30 + float(phase - 1) * 0.06 + (0.10 if sp_push else 0.0), 0.30, 0.52)
	var ring_a := 0.78 if active_boost else idle_a
	_draw_ellipse_fill(c, rx, ry, Color(aura_col.r, aura_col.g, aura_col.b, ring_a * 0.22))
	_draw_dashed_ellipse_ring(c, rx, ry, Color(aura_col.r, aura_col.g, aura_col.b, ring_a), 2.2 if active_boost else 1.8)


func _draw_charge_ring(accent: Color) -> void:
	var rr := 46.0 + sin(_t * 14.0) * 4.0
	_draw_dashed_ellipse_ring(Vector2(0.0, 34.0), rr, rr * 0.34, Color(1.0, 0.90, 0.48, 0.78), 2.6)
	if not suppress_head_overlay(boss):
		draw_circle(_crown_offset + Vector2(0.0, -2.0), 14.0 + sin(_t * 16.0) * 2.5, Color(accent.r, accent.g, accent.b, 0.22))


func _draw_red_eyes(bob: float) -> void:
	var glow_a := 0.65 + sin(_t * 9.0) * 0.25 + float(phase - 1) * 0.12
	var e1 := _eye_offset + Vector2(-7.0, bob * 0.3)
	var e2 := _eye_offset + Vector2(6.0, bob * 0.3)
	for ep: Vector2 in [e1, e2]:
		draw_circle(ep, 6.2 + float(phase - 1) * 1.1, Color(1.0, 0.16, 0.12, clampf(glow_a * 0.45, 0.0, 0.85)))
		draw_circle(ep, 3.0, Color(1.0, 0.22, 0.14, 0.98))
		draw_circle(ep + Vector2(-0.8, -0.8), 1.2, Color(1.0, 0.90, 0.72, 0.95))


func _draw_phase_orbits(accent: Color, center: Vector2) -> void:
	var count := 4 if phase >= 3 else 2
	var rad := 28.0 if phase >= 3 else 24.0
	var spd := 3.8 if phase >= 3 else 2.2
	for i: int in range(count):
		var ang := _t * spd + float(i) * (TAU / float(count))
		var p := center + Vector2(cos(ang) * rad, sin(ang) * 9.0 + 10.0)
		var col := Color(1.0, 0.88, 0.42, 0.92) if (i % 2 == 0) else Color(accent.r, accent.g, accent.b, 0.95)
		draw_circle(p, 3.2 if phase >= 3 else 2.5, col)
	if phase >= 3:
		for s: int in [-1, 0, 1]:
			var fx := center.x + float(s) * 9.0 + sin(_t * 10.0 + float(s)) * 2.0
			var fy := center.y - 12.0 - fmod(_t * 28.0 + float(s + 1) * 9.0, 18.0)
			draw_circle(Vector2(fx, fy), 2.4, Color(1.0, 0.56, 0.24, 0.75))


func _draw_crown(style: String, accent: Color, pos: Vector2) -> void:
	var ink := Color(0.10, 0.06, 0.04, 0.96)
	var gold := Color(1.0, 0.84, 0.24, 1.0)
	var hi := Color(1.0, 0.96, 0.72, 0.95)
	if phase >= 3:
		draw_circle(pos + Vector2(0.0, -4.0), 22.0, Color(accent.r, accent.g, accent.b, 0.24 + sin(_t * 8.0) * 0.08))
	match style:
		"frost_crystal":
			var pts := PackedVector2Array([pos + Vector2(-18, 6), pos + Vector2(-14, -8), pos + Vector2(-7, -1), pos + Vector2(0, -20), pos + Vector2(7, -1), pos + Vector2(14, -8), pos + Vector2(18, 6)])
			draw_colored_polygon(pts, Color(0.56, 0.92, 1.0, 0.96))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.14, 0.36, 0.54, 0.95), 2.0)
			draw_circle(pos + Vector2(0, -3), 3.4, hi)
		"iron_red_eye":
			var pts := PackedVector2Array([pos + Vector2(-19, 6), pos + Vector2(-18, -11), pos + Vector2(-10, -2), pos + Vector2(0, -16), pos + Vector2(10, -2), pos + Vector2(18, -11), pos + Vector2(19, 6)])
			draw_colored_polygon(pts, Color(0.28, 0.30, 0.34, 1.0))
			draw_polyline(pts + PackedVector2Array([pts[0]]), ink, 2.2)
			draw_circle(pos + Vector2(0, 0), 3.6, Color(1.0, 0.18, 0.16, 1.0))
		"bone_horn":
			var pts := PackedVector2Array([pos + Vector2(-16, 6), pos + Vector2(-22, -12), pos + Vector2(-10, -2), pos + Vector2(0, -10), pos + Vector2(10, -2), pos + Vector2(22, -12), pos + Vector2(16, 6)])
			draw_colored_polygon(pts, Color(0.92, 0.90, 0.80, 1.0))
			draw_polyline(pts + PackedVector2Array([pts[0]]), ink, 2.0)
			draw_circle(pos + Vector2(0, 0), 3.8, Color(0.32, 0.98, 1.0, 1.0))
		"moon_crescent":
			draw_arc(pos + Vector2(0, -4), 14.0, 0.25, PI - 0.25, 20, Color(0.84, 0.90, 1.0, 1.0), 5.0)
			draw_circle(pos + Vector2(0, -6), 3.2, Color(0.76, 0.56, 1.0, 1.0))
			draw_circle(pos + Vector2(-10, -10), 2.0, hi)
			draw_circle(pos + Vector2(10, -10), 2.0, hi)
		"silk_tiara":
			var pts := PackedVector2Array([pos + Vector2(-20, 6), pos + Vector2(-16, -6), pos + Vector2(0, -18), pos + Vector2(16, -6), pos + Vector2(20, 6)])
			draw_colored_polygon(pts, Color(0.34, 0.16, 0.44, 0.98))
			draw_polyline(pts + PackedVector2Array([pts[0]]), gold, 2.2)
			draw_circle(pos + Vector2(0, -4), 4.2, Color(0.82, 0.36, 1.0, 1.0))
		"jester_bell":
			var pts := PackedVector2Array([pos + Vector2(-18, 6), pos + Vector2(-20, -10), pos + Vector2(-7, -2), pos + Vector2(0, -16), pos + Vector2(7, -2), pos + Vector2(20, -10), pos + Vector2(18, 6)])
			draw_colored_polygon(pts, Color(0.92, 0.22, 0.28, 1.0))
			draw_polyline(pts + PackedVector2Array([pts[0]]), ink, 2.0)
			for bx: float in [-20.0, 0.0, 20.0]:
				var by := -16.0 if bx == 0.0 else -10.0
				draw_circle(pos + Vector2(bx, by), 3.2, gold)
		_:
			var col := Color(0.94, 0.24, 0.20, 1.0) if style == "crimson_spike" else gold
			var pts := PackedVector2Array([pos + Vector2(-17, 6), pos + Vector2(-16, -9), pos + Vector2(-6, -1), pos + Vector2(0, -16), pos + Vector2(6, -1), pos + Vector2(16, -9), pos + Vector2(17, 6)])
			draw_colored_polygon(pts, col)
			draw_polyline(pts + PackedVector2Array([pts[0]]), ink, 2.0)
			draw_circle(pos + Vector2(0, 0), 3.4, Color(1.0, 0.42, 0.92, 1.0) if style == "disco_prism" else (hi if style == "siege_gold" else gold))


func _draw_ellipse_fill(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i: int in range(24):
		var a := float(i) * (TAU / 24.0)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_dashed_ellipse_ring(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var segs: int = 16
	var step: float = TAU / float(segs)
	for i: int in range(segs):
		var a0: float = float(i) * step + _t * 0.35
		var a1: float = a0 + step * 0.58
		var am: float = (a0 + a1) * 0.5
		var pts := PackedVector2Array([
			center + Vector2(cos(a0) * rx, sin(a0) * ry),
			center + Vector2(cos(am) * rx, sin(am) * ry),
			center + Vector2(cos(a1) * rx, sin(a1) * ry),
		])
		draw_polyline(pts, col, width)
