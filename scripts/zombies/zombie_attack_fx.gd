extends RefCounted
class_name ZombieAttackFX

## 僵尸咬击与专属技能特效助手（鱼叉/撒网/蛛丝/幽灯/啃咬浪花/搬盆抛弧/避雷格挡/镜面微光；零 Autoload 静态引用）

const FACT_AQUA: Color = Color(0.56, 0.94, 0.98, 0.92)
const FACT_VIOLET: Color = Color(0.84, 0.56, 1.0, 0.92)
const FACT_GOLD: Color = Color(1.0, 0.90, 0.62, 0.92)

class _BiteSlashNode extends Node2D:
	var col: Color = FACT_GOLD
	var elapsed: float = 0.0
	const DUR: float = 0.22
	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= DUR: queue_free(); return
		queue_redraw()
	func _draw() -> void:
		var t: float = clampf(elapsed / DUR, 0.0, 1.0)
		var c: Color = Color(col.r, col.g, col.b, (1.0 - t) * col.a)
		var rad: float = 16.0 + t * 20.0
		for i in range(3):
			draw_arc(Vector2(-6.0 - float(i) * 5.0, -8.0 + float(i) * 9.0), rad, 2.25 + float(i) * 0.16 - t * 0.25, 3.65 + float(i) * 0.12 + t * 0.15, 10, c, maxf(1.2, 4.2 * (1.0 - t)))
		if t < 0.45: draw_circle(Vector2(-14.0, 0.0), 10.0 * (1.0 - t / 0.45), Color(1.0, 1.0, 1.0, 0.65 * (1.0 - t / 0.45)))

class _HarpoonLanceNode extends Node2D:
	var dir: Vector2 = Vector2.LEFT
	var reach: float = 96.0
	var elapsed: float = 0.0
	const FWD: float = 0.09
	const DUR: float = 0.27
	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= DUR: queue_free(); return
		queue_redraw()
	func _draw() -> void:
		var p: float = clampf(elapsed / FWD, 0.0, 1.0) if elapsed < FWD else 1.0 - clampf((elapsed - FWD) / (DUR - FWD), 0.0, 1.0) * 0.85
		var alpha: float = 1.0 if elapsed < FWD else 1.0 - clampf((elapsed - FWD) / (DUR - FWD), 0.0, 1.0)
		var tip: Vector2 = dir * (reach * p)
		var tail: Vector2 = dir * maxf(0.0, reach * p - 58.0)
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		draw_line(tail, tip, Color(0.24, 0.18, 0.14, 0.92 * alpha), 6.0)
		draw_line(tail, tip, Color(0.76, 0.94, 0.96, 0.95 * alpha), 3.0)
		draw_colored_polygon(PackedVector2Array([tip + dir * 14.0, tip - dir * 5.0 + perp * 7.0, tip - dir * 5.0 - perp * 7.0]), Color(0.84, 0.98, 1.0, 0.98 * alpha))

class _BoundOverlayNode extends Node2D:
	var is_web: bool = false
	var is_queen: bool = false
	var elapsed: float = 0.0
	var dur: float = 1.8
	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= dur: queue_free(); return
		queue_redraw()
	func _draw() -> void:
		var a: float = clampf((1.0 - clampf(elapsed / dur, 0.0, 1.0)) * 1.45, 0.0, 0.92)
		if is_web:
			var c: Color = Color(0.86, 0.72, 1.0, a) if is_queen else Color(0.94, 0.90, 0.98, a)
			var r: float = 28.0 if is_queen else 22.0
			for i in range(6): draw_line(Vector2.ZERO, Vector2(cos(float(i) * (TAU / 6.0)), sin(float(i) * (TAU / 6.0))) * r, c, 1.8)
			draw_arc(Vector2.ZERO, r * 0.50, 0.0, TAU, 12, c, 1.6)
			draw_arc(Vector2.ZERO, r * 0.90, 0.0, TAU, 12, c, 1.4)
		else:
			var rope: Color = Color(0.88, 0.74, 0.34, a)
			var rim: Color = Color(0.38, 0.28, 0.14, a * 0.85)
			for k in range(-2, 3):
				var o: float = float(k) * 9.0
				draw_line(Vector2(-22.0, o - 12.0), Vector2(22.0, o + 12.0), rim, 3.0)
				draw_line(Vector2(-22.0, o - 12.0), Vector2(22.0, o + 12.0), rope, 1.7)
				draw_line(Vector2(-22.0, o + 12.0), Vector2(22.0, o - 12.0), rope, 1.7)

class _ArcProjNode extends Node2D:
	var from_pos: Vector2 = Vector2.ZERO
	var target_ref: Node2D = null
	var last_target_pos: Vector2 = Vector2.ZERO
	var arc_h: float = 44.0
	var dur: float = 0.24
	var elapsed: float = 0.0
	var is_web: bool = false
	var is_queen: bool = false
	func _process(delta: float) -> void:
		if target_ref != null and is_instance_valid(target_ref): last_target_pos = target_ref.position + Vector2(0.0, -14.0)
		elapsed += delta
		if elapsed >= dur: _on_arrive(); queue_free(); return
		queue_redraw()
	func _draw() -> void:
		var t: float = clampf(elapsed / dur, 0.0, 1.0)
		var p: Vector2 = from_pos.lerp(last_target_pos, t) + Vector2(0.0, -arc_h * sin(t * PI))
		if is_web:
			var sc: Color = Color(0.84, 0.56, 1.0, 0.88) if is_queen else Color(0.95, 0.92, 0.98, 0.88)
			draw_line(from_pos, p, Color(sc.r, sc.g, sc.b, 0.62), 2.4 if is_queen else 1.8)
			draw_circle(p, 7.0 if is_queen else 5.5, sc)
		else:
			draw_arc(p, 11.0, 0.0, TAU, 10, Color(0.68, 0.48, 0.22, 0.94), 2.4)
			draw_line(p + Vector2(-9.0, -5.0), p + Vector2(9.0, 5.0), Color(0.68, 0.48, 0.22, 0.92), 1.7)
			draw_line(p + Vector2(-9.0, 5.0), p + Vector2(9.0, -5.0), Color(0.68, 0.48, 0.22, 0.92), 1.7)
			draw_circle(p + Vector2(8.0, -8.0), 4.6, Color(0.95, 0.44, 0.14, 0.96))
	func _on_arrive() -> void:
		var parent: Node = get_parent()
		if parent == null: return
		var ov: _BoundOverlayNode = _BoundOverlayNode.new()
		ov.position = last_target_pos; ov.is_web = is_web; ov.is_queen = is_queen
		ov.dur = 1.5 if is_web else 1.8; ov.z_index = 15
		parent.add_child(ov)
		var rc: Color = (Color(0.76, 0.42, 0.96, 0.88) if is_queen else Color(0.88, 0.82, 0.96, 0.86)) if is_web else Color(0.94, 0.80, 0.36, 0.86)
		FeedbackFX.spawn_ring_burst(parent, last_target_pos, rc, 56.0 if is_queen else 46.0, 0.30)

class _TetherBeamNode extends Node2D:
	var pts: PackedVector2Array = PackedVector2Array()
	var col: Color = Color(0.98, 0.82, 0.38, 0.9)
	var width_px: float = 3.2
	var elapsed: float = 0.0
	var dur: float = 0.42
	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= dur: queue_free(); return
		queue_redraw()
	func _draw() -> void:
		if pts.size() < 2: return
		var a: float = (1.0 - clampf(elapsed / dur, 0.0, 1.0)) * col.a
		draw_polyline(pts, Color(col.r, col.g, col.b, a), maxf(1.2, width_px * (1.0 - elapsed / (dur * 1.4))))

static func _faction_color(zid: String) -> Color:
	if zid.begins_with("canal_"): return FACT_AQUA
	if zid.begins_with("pansidong_"): return FACT_VIOLET
	return FACT_GOLD

static func on_bite(zb: ZombieBase, target: Node) -> void:
	if zb == null or not is_instance_valid(zb) or not ZombieMechanicAnimHelper.uses_procedural_gait(zb): return
	if ZombieCanalCombatVisuals.on_melee_hit(zb, target): return
	ZombieMechanicAnimHelper.apply_nudge(zb, -7.5, -0.12)
	zb.trait_state["cast_pulse_t"] = 0.20; zb.trait_state["cast_lunge_x"] = -9.0
	if zb.zombie_data != null and zb.zombie_data.trait_id == "net_bind":
		ZombieCanalNetter.on_bite(zb, target)
	elif zb.zombie_data != null and zb.zombie_data.trait_id == "tanghulu_throw":
		ZombieGardenTanghulu.on_bite(zb, target)
	var parent: Node = zb.get_parent()
	if parent == null or zb.is_hidden_in_fog(): return
	var sl: _BiteSlashNode = _BiteSlashNode.new()
	sl.col = _faction_color(zb.zombie_data.zombie_id if zb.zombie_data != null else "")
	var t2d: Node2D = target as Node2D
	sl.position = (zb.position.lerp(t2d.position, 0.55) if (t2d != null and is_instance_valid(t2d)) else zb.position + Vector2(-28.0, 0.0)) + Vector2(0.0, -14.0)
	sl.z_index = 14
	parent.add_child(sl)

static func spawn_harpoon_thrust(zb: ZombieBase, target: Node2D) -> void:
	if zb == null or not is_instance_valid(zb): return
	ZombieMechanicAnimHelper.play_cast_pulse(zb, FACT_AQUA, 42.0, -14.0)
	Sfx.play("spike_stab", 0.08, -2.0)
	var parent: Node = zb.get_parent()
	if parent == null or target == null or not is_instance_valid(target) or zb.is_hidden_in_fog(): return
	var origin: Vector2 = zb.position + Vector2(-12.0, -12.0)
	var dest: Vector2 = target.position + Vector2(0.0, -12.0)
	var lance: _HarpoonLanceNode = _HarpoonLanceNode.new()
	lance.position = origin
	lance.dir = (dest - origin).normalized() if origin.distance_squared_to(dest) > 1.0 else Vector2.LEFT
	lance.reach = clampf(origin.distance_to(dest), 48.0, 148.0); lance.z_index = 15
	parent.add_child(lance)
	FeedbackFX.spawn_ring_burst(parent, dest, FACT_AQUA, 38.0, 0.24)
	FeedbackFX.spawn_hit_spark(parent, dest, Color(0.78, 1.0, 1.0))

static func spawn_net_cast(zb: ZombieBase, target: Node2D) -> void:
	if zb == null or not is_instance_valid(zb): return
	ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.95, 0.82, 0.36, 0.88), 44.0, -10.0)
	Sfx.play("lob_throw", 0.08, -3.0)
	_spawn_arc_fx(zb, target, false, false, 46.0, 0.24)

static func spawn_silk_shot(zb: ZombieBase, target: Node2D, is_queen: bool = false) -> void:
	if zb == null or not is_instance_valid(zb): return
	var col: Color = Color(0.76, 0.42, 0.96, 0.90) if is_queen else Color(0.88, 0.82, 0.96, 0.88)
	ZombieMechanicAnimHelper.play_cast_pulse(zb, col, 52.0 if is_queen else 42.0, -10.0)
	Sfx.play("shoot_spore", 0.08, -3.0)
	_spawn_arc_fx(zb, target, true, is_queen, 36.0, 0.22)

static func _spawn_arc_fx(zb: ZombieBase, target: Node2D, is_web: bool, is_queen: bool, arc_h: float, dur: float) -> void:
	var parent: Node = zb.get_parent()
	if parent == null or target == null or not is_instance_valid(target) or zb.is_hidden_in_fog(): return
	var ap: _ArcProjNode = _ArcProjNode.new()
	ap.from_pos = zb.position + Vector2(-12.0, -24.0); ap.target_ref = target
	ap.last_target_pos = target.position + Vector2(0.0, -14.0)
	ap.arc_h = arc_h; ap.dur = dur; ap.is_web = is_web; ap.is_queen = is_queen; ap.z_index = 16
	parent.add_child(ap)

static func spawn_shaman_cast(zb: ZombieBase, healed_allies: Array[Node2D], summoned_minion: Node2D = null) -> void:
	if zb == null or not is_instance_valid(zb): return
	ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(1.0, 0.68, 0.28, 0.88), 84.0, -4.0)
	Sfx.play("dancer_summon" if summoned_minion != null else "plantern_glow", 0.08, -3.0)
	var parent: Node = zb.get_parent()
	if parent == null or zb.is_hidden_in_fog(): return
	var origin: Vector2 = zb.position + Vector2(-8.0, -40.0)
	for ally in healed_allies:
		if ally == null or not is_instance_valid(ally): continue
		var bm: _TetherBeamNode = _TetherBeamNode.new()
		bm.pts = PackedVector2Array([origin, ally.position + Vector2(0.0, -16.0)])
		bm.col = Color(0.98, 0.82, 0.38, 0.90); bm.z_index = 15; parent.add_child(bm)
		FeedbackFX.spawn_ring_burst(parent, ally.position + Vector2(0.0, -14.0), Color(0.56, 0.98, 0.56, 0.85), 36.0, 0.30)
	if summoned_minion != null and is_instance_valid(summoned_minion):
		var sbm: _TetherBeamNode = _TetherBeamNode.new()
		sbm.pts = PackedVector2Array([origin, summoned_minion.position + Vector2(0.0, -16.0)])
		sbm.col = FACT_VIOLET; sbm.width_px = 4.0; sbm.z_index = 15; parent.add_child(sbm)
		FeedbackFX.spawn_ring_burst(parent, summoned_minion.position + Vector2(0.0, -14.0), Color(0.86, 0.48, 1.0, 0.92), 54.0, 0.34)

static func spawn_whirlpool_nibble(zb: ZombieBase, carrier: Node2D) -> void:
	if zb == null or not is_instance_valid(zb): return
	ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.42, 0.88, 1.0, 0.86), 40.0, -6.0)
	Sfx.play("water_enter", 0.10, -4.0)
	var parent: Node = zb.get_parent()
	if parent == null or carrier == null or not is_instance_valid(carrier) or zb.is_hidden_in_fog(): return
	FeedbackFX.spawn_ring_burst(parent, carrier.position + Vector2(0.0, 8.0), Color(0.42, 0.88, 1.0, 0.90), 42.0, 0.26)
	FeedbackFX.spawn_hit_spark(parent, carrier.position + Vector2(0.0, 6.0), Color(0.75, 0.96, 1.0))

static func animate_pot_move(zb: ZombieBase, target: Node2D, from_pos: Vector2, to_pos: Vector2) -> void:
	Sfx.play("glove_drop", 0.06, -2.0)
	var parent: Node = zb.get_parent() if (zb != null and is_instance_valid(zb)) else null
	var hidden: bool = zb != null and is_instance_valid(zb) and zb.is_hidden_in_fog()
	if parent != null and not hidden:
		var tr: _TetherBeamNode = _TetherBeamNode.new()
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(7):
			var u: float = float(i) / 6.0
			pts.append(from_pos.lerp(to_pos, u) + Vector2(0.0, -42.0 * sin(u * PI)))
		tr.pts = pts; tr.col = Color(1.0, 0.80, 0.34, 0.86); tr.width_px = 3.0; tr.z_index = 14; parent.add_child(tr)
	if target == null or not is_instance_valid(target): return
	if DisplayServer.get_name() == "headless" or not target.is_inside_tree():
		target.position = to_pos
		if parent != null and not hidden: FeedbackFX.spawn_ring_burst(parent, to_pos, Color(1.0, 0.78, 0.32, 0.82), 34.0, 0.24)
		return
	var tw: Tween = target.create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(target): target.position = from_pos.lerp(to_pos, t) + Vector2(0.0, -42.0 * sin(t * PI))
	, 0.0, 1.0, 0.28)
	tw.tween_callback(func() -> void:
		if is_instance_valid(target): target.position = to_pos
		if parent != null and is_instance_valid(parent) and not hidden: FeedbackFX.spawn_ring_burst(parent, to_pos, Color(1.0, 0.78, 0.32, 0.82), 34.0, 0.24)
	)

static func spawn_umbrella_hail_block(zb: ZombieBase, _impact_pos: Vector2) -> void:
	if zb == null or not is_instance_valid(zb): return
	ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.58, 0.94, 1.0, 0.92), 54.0, -4.0)
	Sfx.play("hit_metal", 0.10, -4.0)
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_hit_spark(zb.get_parent(), zb.position + Vector2(0.0, -44.0), Color(0.68, 0.96, 1.0))

static func spawn_mirror_glint(zb: ZombieBase, hit_count: int) -> void:
	if zb == null or not is_instance_valid(zb): return
	ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.48, 0.96, 1.0, 0.84), 26.0 + float(hit_count % 4) * 6.0, 4.0)
	Sfx.play("hit_metal", 0.12, -5.0)
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_hit_spark(zb.get_parent(), zb.position + Vector2(-16.0, -12.0), Color(0.75, 0.98, 1.0))
