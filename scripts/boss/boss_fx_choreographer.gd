extends RefCounted
class_name BossFxChoreographer

## Boss 专属高光演出与多段终结爆裂编排器（零 Autoload 静态引用，兼容独立 --script）


class _DefeatRunner extends Node:
	const BURST_TIMES: Array[float] = [0.0, 0.14, 0.28, 0.42, 0.56]
	const CLIMAX_TIME: float = 0.65
	const SLOWMO_END: float = 0.18

	var pos: Vector2 = Vector2(640.0, 360.0)
	var accent: Color = Color(0.95, 0.52, 0.22)
	var boss_id: String = ""
	var elapsed: float = 0.0
	var next_burst: int = 0
	var slowmo_active: bool = false
	var done_climax: bool = false
	var burst_count: int = 0

	func _ready() -> void:
		if not BossCinematicDirector.reduced_motion:
			FactorComposer.set_time_scale_factor("boss_defeat", 0.35); slowmo_active = true
		_fire_due_bursts()

	func _exit_tree() -> void:
		if slowmo_active:
			FactorComposer.clear_time_scale_factor("boss_defeat"); slowmo_active = false

	func _process(delta: float) -> void:
		var dt: float = delta / maxf(0.05, Engine.time_scale)
		elapsed += dt
		if slowmo_active and elapsed >= SLOWMO_END:
			FactorComposer.clear_time_scale_factor("boss_defeat"); slowmo_active = false
		_fire_due_bursts()
		if not done_climax and elapsed >= CLIMAX_TIME:
			done_climax = true; _fire_climax(); queue_free()

	func _fire_due_bursts() -> void:
		var parent: Node = get_parent()
		var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(parent) if parent != null else null
		var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(parent) if parent != null else null
		var shape: String = "bone" if boss_id.begins_with("baiguling_") else "star"
		while next_burst < BURST_TIMES.size() and elapsed >= BURST_TIMES[next_burst]:
			var bp: Vector2 = pos + Vector2(randf_range(-34.0, 34.0), randf_range(-56.0, 12.0))
			if gfx != null:
				gfx.spawn_shockwave(bp, accent, 72.0 + float(next_burst) * 14.0, 1, true)
				gfx.spawn_debris(bp, accent, 8, 175.0, shape)
			if arcs != null:
				var ang: float = randf_range(0.0, TAU)
				arcs.spawn_arc(bp, bp + Vector2(cos(ang), sin(ang)) * randf_range(58.0, 96.0), accent.lightened(0.2), 0.28, 3.0, 14.0)
			if next_burst == 1 or next_burst == 3: Sfx.play("boss_ground_crack", 0.06, -6.0)
			burst_count += 1; next_burst += 1

	func _fire_climax() -> void:
		var parent: Node = get_parent()
		var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(parent) if parent != null else null
		var dir: BossCinematicDirector = BossCinematicDirector.ensure(parent) if parent != null else null
		if gfx != null:
			gfx.spawn_shockwave(pos, accent.lightened(0.25), 190.0, 3, true)
			gfx.spawn_debris(pos, accent, 24, 240.0, "star")
		if dir != null:
			dir._push_screen_fx(pos, 0.0, accent, 0.30, accent.lightened(0.55), 2.5, 0.45)
		Sfx.play("boss_impact_heavy", 0.03, -2.0)


static func boss_id_of(zb: Node2D) -> String:
	var zd: Resource = zb.get("zombie_data") as Resource if zb != null else null
	return str(zd.get("zombie_id")) if zd != null else ""

static func accent_for(zb: Node2D, cfg: BossSkillConfig) -> Color:
	if cfg != null: return cfg.accent_color
	match boss_id_of(zb):
		"pansidong_queen": return Color(0.76, 0.36, 0.96)
		"baiguling_banner": return Color(0.42, 0.96, 0.94)
		"baiguling_lord": return Color(0.72, 0.96, 0.80)
		"red_eye_tyrant": return Color(1.0, 0.34, 0.22)
	return Color(1.0, 0.55, 0.20)

static func _eye_offset(bid: String) -> Vector2:
	match bid:
		"pansidong_queen": return Vector2(-10.0, -68.0)
		"baiguling_banner": return Vector2(-14.0, -64.0)
		"baiguling_lord": return Vector2(-16.0, -74.0)
		"red_eye_tyrant": return Vector2(-14.0, -68.0)
	return Vector2(-12.0, -62.0)

static func on_boss_enter(zb: Node2D, cfg: BossSkillConfig) -> void:
	if zb == null or zb.get_parent() == null: return
	var parent: Node = zb.get_parent(); var col: Color = accent_for(zb, cfg)
	var dom: BossDomainOverlay = BossDomainOverlay.ensure(parent)
	if dom != null: dom.acquire(zb.get_instance_id(), boss_id_of(zb), 1, col, cfg)
	BossEnergyArcLayer.ensure(parent)
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(parent)
	if ghost != null: ghost.start_trail(zb, col, 2, 0.08, 0.28)

static func on_phase_shift(zb: Node2D, phase: int, cfg: BossSkillConfig) -> void:
	if zb == null or zb.get_parent() == null: return
	var parent: Node = zb.get_parent(); var col: Color = accent_for(zb, cfg)
	var dom: BossDomainOverlay = BossDomainOverlay.ensure(parent)
	if dom != null: dom.set_phase(zb.get_instance_id(), phase)
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(parent)
	if ghost != null: ghost.start_trail(zb, col, 3, 0.06, 0.30)
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(parent)
	if arcs != null: arcs.spawn_eye_glint(zb, _eye_offset(boss_id_of(zb)), col.lightened(0.35), 0.60)

static func on_skill_prepare(zb: Node2D, skill_id: String, cfg: BossSkillConfig, _phase: int) -> void:
	if zb == null or zb.get_parent() == null: return
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null: arcs.spawn_eye_glint(zb, _eye_offset(boss_id_of(zb)), BossTelegraphBuilder.skill_color(skill_id, cfg).lightened(0.30), 0.55)

static func on_skill_execute(zb: Node2D, skill_id: String, cfg: BossSkillConfig, phase: int, impact_pos: Vector2) -> void:
	if zb == null or zb.get_parent() == null: return
	var parent: Node = zb.get_parent(); var col: Color = BossTelegraphBuilder.skill_color(skill_id, cfg)
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(parent); var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(parent)
	if skill_id == "bone_sweep":
		if ghost != null: ghost.start_trail(zb, Color(0.72, 0.98, 0.84), 3, 0.05, 0.28)
		if arcs != null:
			arcs.spawn_blade_arc(impact_pos + Vector2(18.0, -12.0), Color(0.72, 0.98, 0.82), 116.0, 3, false)
			arcs.spawn_arc(impact_pos + Vector2(-42.0, -108.0), impact_pos + Vector2(-42.0, 88.0), Color(0.72, 0.98, 0.82), 0.34, 3.6, 12.0)
	elif skill_id == "bone_barricade":
		if ghost != null: ghost.start_trail(zb, Color(0.56, 0.96, 0.94), 3, 0.06, 0.28)
	elif (skill_id == "crimson_double_slam" or skill_id == "shockwave_stomp") and phase >= 2 and arcs != null:
		for k: int in range(3):
			var ang: float = lerpf(-0.9, 0.9, float(k) / 2.0) + PI
			arcs.spawn_arc(impact_pos, impact_pos + Vector2(cos(ang), sin(ang) * 0.65) * 96.0, col, 0.32, 3.0, 12.0)

static func on_parry_shatter(zb: Node2D) -> void:
	if zb == null or zb.get_parent() == null: return
	clear_marshal_shatter_mark(zb); on_lord_stance_changed(zb, 0)
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null: arcs.spawn_blade_arc(zb.position + Vector2(0.0, -24.0), Color(1.0, 0.86, 0.32), 118.0, 2, true)

static func on_boss_defeat(zb: Node2D, cfg: BossSkillConfig) -> Node:
	if zb == null or zb.get_parent() == null or zb.has_meta("_boss_defeat_fx_played"): return null
	zb.set_meta("_boss_defeat_fx_played", true)
	var parent: Node = zb.get_parent(); var bid: String = boss_id_of(zb); var col: Color = accent_for(zb, cfg)
	var dom: BossDomainOverlay = parent.get_node_or_null("BossDomainOverlay") as BossDomainOverlay
	if dom != null: dom.release(zb.get_instance_id())
	if zb is ZombieBase: BossPatrolHelper.cancel_maneuver(zb as ZombieBase)
	clear_marshal_shatter_mark(zb)
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(parent)
	if ghost != null: ghost.spawn_ghost(zb, col.lightened(0.25), 0.42, 0.72)
	var cam: BattleCamera = zb.get_tree().get_first_node_in_group("battle_camera") as BattleCamera if zb.get_tree() != null else null
	if cam != null:
		cam.shake_heavy(14.0 * (0.35 if BossCinematicDirector.reduced_motion else 1.0), 0.45, Vector2.UP)
		if not BossCinematicDirector.reduced_motion: cam.punch_zoom(zb.position, 1.07, 0.12, 0.36)
	var dir: BossCinematicDirector = BossCinematicDirector.ensure(parent)
	if dir != null: dir.last_event = {"kind": "defeat", "boss_id": bid}
	var runner := _DefeatRunner.new()
	runner.name = "BossDefeatRunner_%d" % zb.get_instance_id(); runner.pos = zb.position; runner.accent = col; runner.boss_id = bid
	parent.add_child(runner)
	return runner

static func on_queen_silk_bind(zb: Node2D, plant: Node2D) -> void:
	if zb == null or plant == null or zb.get_parent() == null: return
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null: arcs.spawn_arc(zb.position + Vector2(-14.0, -36.0), plant.position + Vector2(0.0, -14.0), Color(0.84, 0.42, 1.0), 0.52, 3.0, 7.0)
	var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(zb.get_parent())
	if gfx != null: gfx.spawn_shockwave(plant.position + Vector2(0.0, -8.0), Color(0.84, 0.42, 1.0), 46.0, 1, false)

static func on_boss_summon(zb: Node2D, minion_positions: Array[Vector2], cfg: BossSkillConfig) -> void:
	if zb == null or zb.get_parent() == null or minion_positions.is_empty(): return
	var col: Color = accent_for(zb, cfg); var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null:
		for mp: Vector2 in minion_positions: arcs.spawn_arc(zb.position + Vector2(-10.0, -34.0), mp + Vector2(0.0, -16.0), col, 0.42, 2.8, 10.0)
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(zb.get_parent())
	if ghost != null: ghost.start_trail(zb, col, 2, 0.07, 0.26)

static func on_barrage_strike(zb: Node2D, wpos: Vector2, col: Color) -> void:
	if zb == null or zb.get_parent() == null: return
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null: arcs.spawn_arc(wpos + Vector2(22.0, -260.0), wpos, col, 0.36, 4.4, 18.0)

static func on_marshal_barricades(zb: Node2D, walls: Array) -> void:
	if zb == null or zb.get_parent() == null: return
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null:
		for wv in walls:
			var w: Node2D = wv as Node2D
			if w != null and is_instance_valid(w):
				arcs.spawn_arc(zb.position + Vector2(0.0, -32.0), w.position + Vector2(0.0, -20.0), Color(0.52, 0.96, 0.94), 18.5, 2.6, 9.0, zb, w, Vector2(0.0, -32.0), Vector2(0.0, -20.0), "marshal_wall_%d" % w.get_instance_id())
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(zb.get_parent())
	if ghost != null: ghost.start_trail(zb, Color(0.56, 0.96, 0.94), 2, 0.06, 0.26)

static func on_marshal_shatter_mark(zb: Node2D, wall: Node2D, plant: Node2D) -> void:
	if zb == null or wall == null or plant == null or zb.get_parent() == null: return
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null: arcs.spawn_arc(wall.position + Vector2(0.0, -20.0), plant.position + Vector2(0.0, -14.0), Color(1.0, 0.62, 0.22), 3.0, 3.6, 11.0, wall, plant, Vector2(0.0, -20.0), Vector2(0.0, -14.0), "marshal_shatter_%d" % zb.get_instance_id())

static func clear_marshal_shatter_mark(zb: Node2D) -> void:
	if zb == null or zb.get_parent() == null: return
	var arcs: BossEnergyArcLayer = zb.get_parent().get_node_or_null("BossEnergyArcLayer") as BossEnergyArcLayer
	if arcs != null: arcs.remove_arc_by_key("marshal_shatter_%d" % zb.get_instance_id())

static func on_marshal_shatter_fire(zb: Node2D, origin: Vector2, dest: Vector2) -> void:
	if zb == null or zb.get_parent() == null: return
	clear_marshal_shatter_mark(zb)
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null: arcs.spawn_arc(origin + Vector2(0.0, -20.0), dest + Vector2(0.0, -14.0), Color(0.62, 0.98, 0.94), 0.38, 5.6, 18.0)
	var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(zb.get_parent())
	if gfx != null: gfx.spawn_debris(dest, Color(0.84, 0.80, 0.64), 10, 185.0, "bone")

static func on_marshal_salvage(zb: Node2D, wall_positions: Array[Vector2]) -> void:
	if zb == null or zb.get_parent() == null or wall_positions.is_empty(): return
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null:
		for wp: Vector2 in wall_positions:
			arcs.spawn_homing_orb(wp + Vector2(0.0, -16.0), zb, Color(0.56, 0.96, 0.92), 0.40, 44.0)
			arcs.spawn_homing_orb(wp + Vector2(6.0, -28.0), zb, Color(0.76, 0.98, 0.96), 0.48, 66.0)
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(zb.get_parent())
	if ghost != null: ghost.start_trail(zb, Color(0.56, 0.96, 0.94), 2, 0.06, 0.28)

static func on_lord_stance_changed(zb: Node2D, stance: int) -> void:
	if zb == null or zb.get_parent() == null: return
	var dom: BossDomainOverlay = zb.get_parent().get_node_or_null("BossDomainOverlay") as BossDomainOverlay
	if dom != null: dom.set_boost(zb.get_instance_id(), float(clampi(stance, 0, 3)) * 0.10)
	if stance >= 3:
		var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
		if arcs != null: arcs.spawn_eye_glint(zb, _eye_offset("baiguling_lord"), Color(0.78, 0.98, 0.72), 0.55)
		var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(zb.get_parent())
		if gfx != null: gfx.spawn_debris(zb.position + Vector2(-10.0, -22.0), Color(0.84, 0.98, 0.72), 6, 120.0, "star")

static func on_lord_dash_slash(zb: Node2D, from_pos: Vector2, to_pos: Vector2, target_pos: Vector2) -> void:
	if zb == null or zb.get_parent() == null: return
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(zb.get_parent())
	if ghost != null: ghost.spawn_step_trail(zb, from_pos, to_pos, Color(0.68, 0.96, 0.86), 4, 0.32)
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null:
		arcs.spawn_blade_arc(to_pos + Vector2(-26.0, -18.0), Color(0.72, 0.98, 0.82), 116.0, 1, false)
		arcs.spawn_arc(from_pos + Vector2(0.0, -18.0), target_pos + Vector2(0.0, -16.0), Color(0.72, 0.98, 0.82), 0.34, 3.6, 10.0)

static func on_step_dash(zb: Node2D, from_pos: Vector2, to_pos: Vector2, col: Color) -> void:
	if zb == null or zb.get_parent() == null: return
	var ghost: BossAfterimageFX = BossAfterimageFX.ensure(zb.get_parent())
	if ghost != null: ghost.spawn_step_trail(zb, from_pos, to_pos, col, 3, 0.28)
