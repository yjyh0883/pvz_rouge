extends RefCounted
class_name ZombieRedEyeTyrantGait

## 红眼暴君步行零滞后移速同步、宽马步过渡落脚与重踏震地特效助手（避免直接修改 ZombieBase）。
const REF_WALK_SPEED := 18.0
const REF_TOTAL_SCALE_X := 0.78 * 1.28
const SETTLE_DUR := 0.09
const SETTLE_DROP_Y := 2.5
const STOMP_PUNCH_DUR := 0.11
const STOMP_PUNCH_Y := 2.2
const FOOT_OFFSET_LEFT := Vector2(-30.0, 35.0)
const FOOT_OFFSET_RIGHT := Vector2(-21.0, 35.5)


class _FootStompFX extends Node2D:
	var is_ember: bool = false
	var fx_scale: float = 1.0
	var _elapsed: float = 0.0
	var _variant: int = 0
	var _flip_h: bool = false
	var _puffs: Array[Dictionary] = []
	const DUR := 0.75

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(Time.get_ticks_usec())
		_variant = rng.randi() % 2
		_flip_h = (rng.randi() % 2) == 1
		for i: int in range(6):
			var dir_x := -1.0 if (i % 2 == 0) else 1.0
			_puffs.append({
				"x0": dir_x * rng.randf_range(8.0, 13.0) * fx_scale,
				"dx": dir_x * rng.randf_range(26.0, 44.0) * fx_scale,
				"y0": rng.randf_range(-2.0, 2.0) * fx_scale,
				"dy": -rng.randf_range(8.0, 16.0) * fx_scale,
				"r": rng.randf_range(6.0, 10.5) * fx_scale,
			})

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= DUR:
			queue_free()
			return
		if DisplayServer.get_name() != "headless":
			queue_redraw()

	func _ellipse_pts(rx: float, ry: float, segs: int = 24) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i: int in range(segs + 1):
			var a := float(i) * TAU / float(segs)
			pts.append(Vector2(cos(a) * rx, sin(a) * ry))
		return pts

	func _draw() -> void:
		if DisplayServer.get_name() == "headless":
			return
		var ink := Color(0.10, 0.06, 0.04, 1.0)
		var c_alpha := clampf(1.0 - maxf(0.0, _elapsed - 0.15) / (DUR - 0.15), 0.0, 1.0)
		if c_alpha > 0.01:
			var crack_tex := BossGroundFXLayer.get_crack_texture("radial", _variant, false)
			if crack_tex != null:
				var pop := lerpf(0.72, 1.0, 1.0 - pow(1.0 - clampf(_elapsed / 0.09, 0.0, 1.0), 2.5))
				var c_sz := Vector2(66.0, 38.0) * fx_scale * pop
				var c_mod := Color(1.15, 0.78, 0.52, c_alpha * 0.58) if is_ember else Color(1.0, 1.0, 1.0, c_alpha * 0.50)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if _flip_h else 1.0, 1.0))
				draw_texture_rect(crack_tex, Rect2(-c_sz * 0.5, c_sz), false, c_mod)
				draw_set_transform(Vector2.ZERO)
		if _elapsed < 0.34:
			var u := clampf(_elapsed / 0.34, 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - u, 2.2)
			var rx := lerpf(12.0, 50.0, ease_u) * fx_scale
			var ry := rx * 0.38
			var oa := (1.0 - u)
			var outer_c := Color(0.96, 0.44, 0.18, oa * 0.90) if is_ember else Color(0.84, 0.68, 0.42, oa * 0.86)
			var outer_pts := _ellipse_pts(rx, ry)
			draw_polyline(outer_pts, Color(ink.r, ink.g, ink.b, oa * 0.72), maxf(2.0, 5.2 * (1.0 - u) * fx_scale))
			draw_polyline(outer_pts, outer_c, maxf(1.4, 3.4 * (1.0 - u) * fx_scale))
			var in_rx := lerpf(6.0, 32.0, ease_u) * fx_scale
			var inner_c := Color(1.0, 0.94, 0.72, oa * 0.82)
			draw_polyline(_ellipse_pts(in_rx, in_rx * 0.38, 20), inner_c, maxf(1.0, 2.2 * (1.0 - u) * fx_scale))
		if _elapsed < 0.42:
			var du := clampf(_elapsed / 0.42, 0.0, 1.0)
			var ease_d := 1.0 - pow(1.0 - du, 2.0)
			var da := (1.0 - du) * 0.88
			var fill_c := Color(0.68, 0.56, 0.44, da) if is_ember else Color(0.76, 0.66, 0.50, da)
			for pf: Dictionary in _puffs:
				var px := lerpf(float(pf["x0"]), float(pf["dx"]), ease_d)
				var py := lerpf(float(pf["y0"]), float(pf["dy"]), ease_d)
				var rad := float(pf["r"]) * (0.55 + 0.65 * ease_d) * (1.0 - du * 0.35)
				draw_circle(Vector2(px, py), rad + 1.4, Color(ink.r, ink.g, ink.b, da * 0.65))
				draw_circle(Vector2(px, py), rad, fill_c)


static func compute_and_sync_move_factors(zb: ZombieBase) -> float:
	if zb == null:
		return 0.0
	zb.speed_factors.set_factor(
		"offscreen",
		ZombieBase.OFF_BATTLEFIELD_SPEED_MULT if zb.position.x > ZombieBase.OFF_BATTLEFIELD_X else 1.0
	)
	var grid := zb._get_grid_manager()
	if grid != null:
		var cur_terrain: int = TerrainRule.TerrainType.GRASS
		var raw_col: int = RoofLayoutHelper.world_col(grid, zb.position.x)
		if raw_col >= 0 and raw_col < GridManager.COLS:
			cur_terrain = grid.get_terrain_at(zb.row, raw_col)
		zb.speed_factors.set_factor("terrain", TerrainRule.get_zombie_speed_mult(cur_terrain))
	var tree := zb.get_tree()
	var env_ctrl: Node = tree.get_first_node_in_group("environment_controller") if tree != null else null
	var env_mult: float = float(env_ctrl.call("get_zombie_speed_mult")) if (env_ctrl != null and env_ctrl.has_method("get_zombie_speed_mult")) else 1.0
	zb.speed_factors.set_factor("env", env_mult)
	zb.speed_factors.set_factor("brain", BrainTraitService.get_zombie_speed_mult())
	return zb.speed * zb.speed_factors.get_product()


static func sync_walk_speed(zb: ZombieBase) -> void:
	if zb == null or zb.anim_sprite == null:
		return
	var sp := zb.anim_sprite
	if not str(sp.animation).begins_with("walk") or str(zb.trait_state.get("tyrant_pose", "")) != "":
		return
	if zb.is_stunned:
		sp.speed_scale = 0.0
		return
	var eff_spd := compute_and_sync_move_factors(zb)
	if eff_spd <= 0.01:
		sp.speed_scale = 0.0
		return
	var actual_sx := maxf(0.1, absf(sp.scale.x * zb.scale.x))
	sp.speed_scale = clampf((eff_spd / REF_WALK_SPEED) * (REF_TOTAL_SCALE_X / actual_sx), 0.0, 4.0)


static func tick_walk(zb: ZombieBase, delta: float) -> void:
	sync_walk_speed(zb)
	_tick_stomp_punch(zb, delta)
	if zb == null or zb.anim_sprite == null or not str(zb.anim_sprite.animation).begins_with("walk"):
		return
	var sp := zb.anim_sprite
	var step_idx := 0 if sp.frame < 8 else 1
	var prev_idx := int(zb.trait_state.get("tyrant_step_idx", -1))
	zb.trait_state["tyrant_step_idx"] = step_idx
	if prev_idx != -1 and prev_idx != step_idx and zb.is_active and not zb.is_stunned:
		if zb.speed * zb.speed_factors.get_product() > 0.5 and zb.get_parent() != null and not zb.is_hidden_in_fog() and zb.position.x <= ZombieBase.OFF_BATTLEFIELD_X + 20.0:
			_trigger_foot_stomp(zb, step_idx)


static func _phase_of(zb: ZombieBase) -> int:
	var ctrl := zb.get_node_or_null("BossFsmController") as BossFsmController
	return ctrl.get_phase() if ctrl != null else (1 if ZombieRedEyeTyrant.armored(zb) else 2)


static func _spawn_stomp_node(parent: Node, pos: Vector2, is_ember: bool, fx_scale: float) -> void:
	var fx := _FootStompFX.new()
	fx.name = "TyrantFootStompFX"
	fx.position = pos
	fx.z_index = 1
	fx.is_ember = is_ember
	fx.fx_scale = fx_scale
	parent.add_child(fx)


static func _trigger_foot_stomp(zb: ZombieBase, step_idx: int) -> void:
	var st := zb.trait_state
	st["tyrant_stomp_count"] = int(st.get("tyrant_stomp_count", 0)) + 1
	var phase := _phase_of(zb)
	var lo := FOOT_OFFSET_LEFT if step_idx == 0 else FOOT_OFFSET_RIGHT
	if zb.anim_sprite != null and zb.anim_sprite.flip_h:
		lo.x = -lo.x
	var foot_pos := zb.position + lo * zb.scale
	st["tyrant_stomp_t"] = STOMP_PUNCH_DUR
	if zb.anim_sprite != null:
		zb.anim_sprite.position = zb._base_sprite_pos + Vector2(0.0, STOMP_PUNCH_Y)
	if zb.shadow_sprite != null:
		if not st.has("_tyrant_base_shadow_scale"):
			st["_tyrant_base_shadow_scale"] = zb.shadow_sprite.scale
		var base_sh: Vector2 = st["_tyrant_base_shadow_scale"] as Vector2
		zb.shadow_sprite.scale = base_sh * Vector2(1.15, 1.10)
	var tree := zb.get_tree()
	var cam := tree.get_first_node_in_group("battle_camera") as BattleCamera if tree != null else null
	if cam != null:
		var amp := 2.4 if phase <= 1 else (2.9 if phase == 2 else 3.5)
		cam.shake_heavy(amp * (0.35 if BossCinematicDirector.reduced_motion else 1.0), 0.13, Vector2.DOWN, 24.0)
	Sfx.play("gargantuar_thump", 0.11, -10.0 if phase <= 1 else -8.5)
	var gfx := BossGroundFXLayer.ensure(zb.get_parent())
	if gfx != null:
		gfx.spawn_debris(foot_pos, Color(0.48, 0.34, 0.20) if phase <= 1 else Color(0.88, 0.42, 0.20), 5 if phase <= 1 else 7, 125.0, "chunk")
	_spawn_stomp_node(zb.get_parent(), foot_pos, phase >= 2, maxf(0.85, zb.scale.x / 1.28))


static func _tick_stomp_punch(zb: ZombieBase, delta: float) -> void:
	if zb == null:
		return
	var st := zb.trait_state
	var rem := float(st.get("tyrant_stomp_t", 0.0))
	if rem <= 0.0:
		return
	rem -= delta
	if rem <= 0.0:
		st.erase("tyrant_stomp_t")
		if zb.anim_sprite != null:
			zb.anim_sprite.position = zb._base_sprite_pos
		if zb.shadow_sprite != null and st.has("_tyrant_base_shadow_scale"):
			zb.shadow_sprite.scale = st["_tyrant_base_shadow_scale"] as Vector2
		return
	st["tyrant_stomp_t"] = rem
	var k := clampf(rem / STOMP_PUNCH_DUR, 0.0, 1.0)
	if zb.anim_sprite != null:
		zb.anim_sprite.position = zb._base_sprite_pos + Vector2(0.0, STOMP_PUNCH_Y * k * k)
	if zb.shadow_sprite != null and st.has("_tyrant_base_shadow_scale"):
		var base_sh: Vector2 = st["_tyrant_base_shadow_scale"] as Vector2
		zb.shadow_sprite.scale = base_sh * Vector2(1.0 + 0.15 * k * k, 1.0 + 0.10 * k * k)


static func spawn_melee_impact_fx(zb: ZombieBase, hit_pos: Vector2) -> void:
	if zb == null or zb.get_parent() == null or zb.is_hidden_in_fog():
		return
	var phase := _phase_of(zb)
	var impact_pos := hit_pos + Vector2(0.0, 26.0)
	var tree := zb.get_tree()
	var cam := tree.get_first_node_in_group("battle_camera") as BattleCamera if tree != null else null
	if cam != null:
		cam.shake_heavy(3.4 * (0.35 if BossCinematicDirector.reduced_motion else 1.0), 0.14, Vector2.DOWN, 26.0)
	var gfx := BossGroundFXLayer.ensure(zb.get_parent())
	if gfx != null:
		gfx.spawn_debris(impact_pos, Color(0.50, 0.35, 0.20) if phase <= 1 else Color(0.92, 0.44, 0.20), 7, 150.0, "chunk")
	_spawn_stomp_node(zb.get_parent(), impact_pos, phase >= 2, 1.22 * maxf(0.85, zb.scale.x / 1.28))


static func begin_settle(zb: ZombieBase) -> void:
	if zb == null or zb.anim_sprite == null:
		return
	zb.trait_state["tyrant_settle_t"] = SETTLE_DUR
	zb.anim_sprite.position = zb._base_sprite_pos + Vector2(0.0, SETTLE_DROP_Y)


static func tick_settle(zb: ZombieBase, delta: float) -> void:
	if zb == null or zb.anim_sprite == null:
		return
	var rem := float(zb.trait_state.get("tyrant_settle_t", 0.0))
	if rem <= 0.0:
		return
	rem -= delta
	if rem <= 0.0:
		reset_settle(zb)
		return
	zb.trait_state["tyrant_settle_t"] = rem
	var k := clampf(rem / SETTLE_DUR, 0.0, 1.0)
	zb.anim_sprite.position = zb._base_sprite_pos + Vector2(0.0, SETTLE_DROP_Y * k * k)


static func reset_settle(zb: ZombieBase) -> void:
	if zb == null:
		return
	zb.trait_state.erase("tyrant_settle_t")
	if zb.anim_sprite != null:
		zb.anim_sprite.position = zb._base_sprite_pos


static func reset_walk_fx(zb: ZombieBase, clear_step: bool = false) -> void:
	if zb == null:
		return
	reset_settle(zb)
	zb.trait_state.erase("tyrant_stomp_t")
	if zb.shadow_sprite != null and zb.trait_state.has("_tyrant_base_shadow_scale"):
		zb.shadow_sprite.scale = zb.trait_state["_tyrant_base_shadow_scale"] as Vector2
	if clear_step:
		zb.trait_state.erase("tyrant_step_idx")
