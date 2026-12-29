extends RefCounted
class_name BossPatrolAnimHelper

## Boss 徘徊/转身/技能化换路/强攻/侧切/重踏/后撤 演出与影子接地控制器（零 Autoload 静态引用）

const META_BASE_SCALE: StringName = &"_base_sprite_scale"
const META_BASE_SH_POS: StringName = &"_base_shadow_pos"
const META_BASE_SH_SCALE: StringName = &"_base_shadow_scale"
const TINT_KEY: String = "patrol_phase"


static func _sfx(zb: Node, id: String, pitch_var: float = 0.05, vol_db: float = -4.0) -> void:
	if zb == null or not is_instance_valid(zb) or not zb.is_inside_tree(): return
	var sfx: Node = zb.get_tree().root.get_node_or_null("Sfx") if (zb.get_tree() != null and zb.get_tree().root != null) else null
	if sfx != null and sfx.has_method("play"): sfx.call("play", id, pitch_var, vol_db)
static func _shake(zb: Node, strength: float, dur: float, dir: Vector2 = Vector2.DOWN) -> void:
	if zb == null or not is_instance_valid(zb) or not zb.is_inside_tree(): return
	var cam: BattleCamera = zb.get_tree().get_first_node_in_group("battle_camera") as BattleCamera
	if cam != null: cam.shake_heavy(strength * (0.35 if BossCinematicDirector.reduced_motion else 1.0), dur, dir)
static func _zid(zb: ZombieBase) -> String: return zb.zombie_data.zombie_id if (zb != null and zb.zombie_data != null) else ""
static func _is_queen(zb: ZombieBase) -> bool: return _zid(zb) == "pansidong_queen"
static func _is_lord(zb: ZombieBase) -> bool: return _zid(zb) == "baiguling_lord"
static func _is_tyrant(zb: ZombieBase) -> bool: return _zid(zb) == "red_eye_tyrant"
static func _swap_arc_key(zb: ZombieBase) -> String: return "patrol_swap_%d" % zb.get_instance_id()
static func style_for(zb: ZombieBase) -> String:
	return "silk" if _is_queen(zb) else ("bone" if _zid(zb) == "baiguling_banner" else ("blade" if _is_lord(zb) else "hammer"))
static func color_for(zb: ZombieBase) -> Color:
	return Color(0.76, 0.44, 0.98) if _is_queen(zb) else (Color(0.42, 0.94, 0.96) if _zid(zb) == "baiguling_banner" else (Color(0.72, 0.98, 0.84) if _is_lord(zb) else Color(1.0, 0.34, 0.22)))
static func _eye_off(zb: ZombieBase) -> Vector2:
	var off := Vector2(-10.0, -68.0) if _is_queen(zb) else (Vector2(-16.0, -74.0) if _is_lord(zb) else Vector2(-14.0, -66.0))
	if zb.anim_sprite != null and zb.anim_sprite.flip_h: off.x = -off.x
	return off

static func _resolve_pose_anim(zb: ZombieBase, base_anim: String) -> String:
	if _is_lord(zb): return ZombieBoneLord.anim_name(zb, base_anim)
	if _is_tyrant(zb): return ZombieRedEyeTyrant.anim_name(zb, base_anim)
	return ZombieDamageVisuals.get_anim_name(zb, base_anim)

static func ensure_base_caches(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb): return
	if zb.anim_sprite != null and not zb.has_meta(META_BASE_SCALE): zb.set_meta(META_BASE_SCALE, zb.anim_sprite.scale)
	if zb.shadow_sprite != null:
		if not zb.has_meta(META_BASE_SH_POS): zb.set_meta(META_BASE_SH_POS, zb.shadow_sprite.position)
		if not zb.has_meta(META_BASE_SH_SCALE): zb.set_meta(META_BASE_SH_SCALE, zb.shadow_sprite.scale)

static func facing_sprite_pos(zb: ZombieBase) -> Vector2:
	if zb == null: return Vector2.ZERO
	return Vector2(-zb._base_sprite_pos.x if (zb.anim_sprite != null and zb.anim_sprite.flip_h) else zb._base_sprite_pos.x, zb._base_sprite_pos.y)

static func apply_sprite_pose(zb: ZombieBase, scale_mult: Vector2, rot: float = 0.0, extra_off: Vector2 = Vector2.ZERO, foot_h: float = 68.0) -> void:
	if zb == null or zb.anim_sprite == null: return
	ensure_base_caches(zb)
	var sp: AnimatedSprite2D = zb.anim_sprite; var base_s: Vector2 = zb.get_meta(META_BASE_SCALE, sp.scale) as Vector2
	sp.scale = Vector2(base_s.x * scale_mult.x, base_s.y * scale_mult.y); sp.rotation = rot; sp.skew = 0.0
	sp.position = facing_sprite_pos(zb) + Vector2(0.0, foot_h * base_s.y * (1.0 - scale_mult.y)) + extra_off

static func apply_grounded_shadow(zb: ZombieBase, arc_h: float, max_h: float = 96.0) -> void:
	if zb == null or zb.shadow_sprite == null: return
	ensure_base_caches(zb)
	var sh: Sprite2D = zb.shadow_sprite; var ratio: float = clampf(arc_h / maxf(1.0, max_h), 0.0, 1.0)
	sh.position = (zb.get_meta(META_BASE_SH_POS, Vector2(4.0, 38.0)) as Vector2) + Vector2(0.0, arc_h / maxf(0.1, absf(zb.scale.y)))
	sh.scale = (zb.get_meta(META_BASE_SH_SCALE, Vector2(0.95, 0.85)) as Vector2) * lerpf(1.0, 0.48, ratio)
	sh.modulate.a = lerpf(1.0, 0.36, ratio)

static func restore_neutral_pose(zb: ZombieBase, clear_tint: bool = true) -> void:
	if zb == null or not is_instance_valid(zb): return
	ensure_base_caches(zb); zb.z_index = 2
	var sp: AnimatedSprite2D = zb.anim_sprite
	if sp != null:
		sp.position = facing_sprite_pos(zb); sp.scale = zb.get_meta(META_BASE_SCALE, sp.scale) as Vector2; sp.rotation = 0.0; sp.skew = 0.0
		if clear_tint: zb.tint_comp.clear_factor(TINT_KEY, sp)
	if zb.shadow_sprite != null:
		zb.shadow_sprite.position = zb.get_meta(META_BASE_SH_POS, Vector2(4.0, 38.0)) as Vector2
		zb.shadow_sprite.scale = zb.get_meta(META_BASE_SH_SCALE, Vector2(0.95, 0.85)) as Vector2
		zb.shadow_sprite.modulate.a = 1.0

static func _show_pose(zb: ZombieBase, base_anim: String, frame: int) -> void:
	if zb == null or not zb.is_active or zb.anim_sprite == null or zb.anim_sprite.sprite_frames == null: return
	var sp: AnimatedSprite2D = zb.anim_sprite; var anim: String = _resolve_pose_anim(zb, base_anim)
	if not sp.sprite_frames.has_animation(anim):
		anim = _resolve_pose_anim(zb, "walk")
		if not sp.sprite_frames.has_animation(anim): return
	zb.trait_state["_patrol_pose_anim"] = base_anim; zb.trait_state["_patrol_pose_frame"] = frame
	if sp.animation != anim: sp.animation = anim
	sp.pause()
	var fc: int = sp.sprite_frames.get_frame_count(anim)
	if fc > 0: sp.set_frame_and_progress(clampi(frame, 0, fc - 1), 0.0)

static func sync_damage_pose(zb: ZombieBase) -> bool:
	if zb == null or not zb.trait_state.has("_patrol_pose_anim"): return false
	_show_pose(zb, str(zb.trait_state["_patrol_pose_anim"]), int(zb.trait_state.get("_patrol_pose_frame", 0))); return true

static func sync_patrol_walk(zb: ZombieBase, eff_spd: float) -> void:
	if zb == null or zb.anim_sprite == null or not zb.is_active: return
	ensure_base_caches(zb); zb.speed_factors.set_factor("offscreen", 1.0)
	var grid: GridManager = zb._get_grid_manager()
	if grid != null:
		var col: int = RoofLayoutHelper.world_col(grid, zb.position.x)
		if col >= 0 and col < GridManager.COLS: zb.speed_factors.set_factor("terrain", TerrainRule.get_zombie_speed_mult(grid.get_terrain_at(zb.row, col)))
	var tree: SceneTree = zb.get_tree() if zb.is_inside_tree() else null
	var env_ctrl: Node = tree.get_first_node_in_group("environment_controller") if tree != null else null
	zb.speed_factors.set_factor("env", float(env_ctrl.call("get_zombie_speed_mult")) if (env_ctrl != null and env_ctrl.has_method("get_zombie_speed_mult")) else 1.0)
	zb.speed_factors.set_factor("brain", BrainTraitService.get_zombie_speed_mult())
	var sp: AnimatedSprite2D = zb.anim_sprite; sp.position = facing_sprite_pos(zb)
	if not ZombieQueenVisuals.has_pose(zb) and not ZombieMarshalVisuals.has_pose(zb):
		var anim: String = ZombieDamageVisuals.get_anim_name(zb, ZombieTraits.get_walk_anim(zb))
		if sp.sprite_frames != null and sp.sprite_frames.has_animation(anim) and (sp.animation != anim or not sp.is_playing()): sp.play(anim)
	sp.speed_scale = 0.0 if (zb.is_stunned or eff_spd <= 0.05) else clampf(eff_spd / maxf(1.0, zb.zombie_data.speed if zb.zombie_data != null else 18.0), 0.25, 2.5)

static func tick_turn_pivot(zb: ZombieBase, u: float, to_right: bool, flipped_yet: bool) -> bool:
	if zb == null or zb.anim_sprite == null: return flipped_yet
	var t_u: float = clampf(u, 0.0, 1.0); var did_flip: bool = flipped_yet
	_show_pose(zb, "walk", 0)
	if t_u < 0.45:
		var s: float = sin((t_u / 0.45) * PI)
		apply_sprite_pose(zb, Vector2(1.0 + 0.06 * s, 1.0 - 0.06 * s), (0.04 if not to_right else -0.04) * s)
	else:
		if not did_flip:
			BossPatrolHelper.set_facing_right(zb, to_right, true); did_flip = true
			if zb.get_parent() != null and DisplayServer.get_name() != "headless":
				FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, 28.0), Color(0.85, 0.78, 0.65, 0.48), 34.0, 0.20)
		var e: float = clampf((t_u - 0.45) / 0.55, 0.0, 1.0)
		apply_sprite_pose(zb, Vector2(lerpf(0.90, 1.0, e), lerpf(1.06, 1.0, e)), 0.0)
	return did_flip

static func begin_move_telegraph(zb: ZombieBase, pick: Dictionary, total_dur: float, col: Color, phase: int) -> void:
	if zb == null or zb.get_parent() == null: return
	var to_pos := Vector2(float(pick.get("x", zb.position.x)), float(pick.get("y", zb.position.y)))
	var gp := Vector2i(int(pick.get("col", 5)), int(pick.get("row", zb.row)))
	var tel: BossTelegraphLayer = BossTelegraphLayer.ensure(zb.get_parent())
	if tel != null: tel.begin_telegraph(zb.get_instance_id(), {"shape": "target_cell", "cell": gp, "row": gp.y, "color": col, "phase": phase, "style": style_for(zb), "skill_id": "lane_swap"})
	var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
	if arcs != null:
		arcs.spawn_eye_glint(zb, _eye_off(zb), col.lightened(0.32), 0.60)
		arcs.spawn_arc(zb.position + Vector2(0.0, -24.0), to_pos + Vector2(0.0, -16.0), col, total_dur, 2.8, 5.0 if _is_queen(zb) else (10.0 if _is_lord(zb) else 13.0), zb, null, Vector2(0.0, -24.0), Vector2.ZERO, _swap_arc_key(zb))

static func clear_move_telegraph(zb: ZombieBase) -> void:
	if zb == null or zb.get_parent() == null: return
	var tel: BossTelegraphLayer = zb.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
	if tel != null: tel.clear_owner(zb.get_instance_id())

static func on_swap_prep_start(zb: ZombieBase, pick: Dictionary, prep_dur: float, transit_dur: float, col: Color, phase: int) -> void:
	if zb == null or not is_instance_valid(zb): return
	ensure_base_caches(zb); begin_move_telegraph(zb, pick, prep_dur + transit_dur, col, phase)
	_sfx(zb, "boss_telegraph_rise", 0.05, -5.0)

static func tick_swap_prep(zb: ZombieBase, u: float) -> void:
	if zb == null or zb.anim_sprite == null: return
	var cu: float = clampf(u, 0.0, 1.0)
	if _is_queen(zb):
		_show_pose(zb, "silk_bind_matrix", mini(4, int(cu * 5.0)))
		apply_sprite_pose(zb, Vector2(1.0 + 0.11 * cu, 1.0 - 0.12 * cu), 0.0)
		zb.tint_comp.set_factor(TINT_KEY, Color(1.0 + 0.14 * cu, 1.0 - 0.06 * cu, 1.0 + 0.24 * cu, 1.0), zb.anim_sprite)
	else:
		_show_pose(zb, "bone_salvage", mini(2, int(cu * 3.0)))
		apply_sprite_pose(zb, Vector2(1.0 + 0.08 * cu, 1.0 - 0.10 * cu), 0.0)
		zb.tint_comp.set_factor(TINT_KEY, Color(1.0 - 0.12 * cu, 1.0 + 0.18 * cu, 1.0 + 0.22 * cu, lerpf(1.0, 0.82, cu)), zb.anim_sprite)

static func on_swap_transit_start(zb: ZombieBase, from_pos: Vector2, col: Color) -> void:
	if zb == null or not is_instance_valid(zb): return
	clear_move_telegraph(zb); zb.z_index = 6; zb.trait_state["_swap_ghost_acc"] = 0.0
	if zb.get_parent() != null and DisplayServer.get_name() != "headless":
		var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(zb.get_parent())
		if gfx != null:
			gfx.spawn_shockwave(from_pos + Vector2(0.0, 22.0), col, 74.0, 1, false)
			gfx.spawn_debris(from_pos + Vector2(0.0, 16.0), col, 8, 130.0, "star" if _is_queen(zb) else "bone")
	_sfx(zb, "pole_vault" if _is_queen(zb) else "dancer_summon", 0.06, -4.0)

static func tick_swap_transit(zb: ZombieBase, from_pos: Vector2, to_pos: Vector2, u: float, delta: float, col: Color) -> void:
	if zb == null or not is_instance_valid(zb): return
	var cu: float = clampf(u, 0.0, 1.0); var e: float = cu * cu * (3.0 - 2.0 * cu)
	var arc_s: float = sin(cu * PI); var dir_sign: float = -1.0 if (zb.anim_sprite != null and zb.anim_sprite.flip_h) else 1.0
	var arc_h: float = arc_s * (72.0 if _is_queen(zb) else 28.0)
	zb.position = from_pos.lerp(to_pos, e) + Vector2(0.0, -arc_h)
	if _is_queen(zb):
		_show_pose(zb, "silk_bind_matrix", 5)
		apply_sprite_pose(zb, Vector2(lerpf(1.0, 0.92, arc_s), lerpf(1.0, 1.10, arc_s)), (to_pos.x - from_pos.x) * 0.0005 * arc_s + 0.08 * dir_sign * arc_s)
	else:
		_show_pose(zb, "bone_salvage", 3)
		apply_sprite_pose(zb, Vector2(lerpf(1.0, 1.10, arc_s), lerpf(1.0, 0.94, arc_s)), -0.06 * dir_sign * arc_s)
		if zb.anim_sprite != null: zb.tint_comp.set_factor(TINT_KEY, Color(0.84, 1.18, 1.24, lerpf(0.82, 0.48, arc_s)), zb.anim_sprite)
	apply_grounded_shadow(zb, arc_h, 72.0)
	_emit_trail_ghost(zb, "_swap_ghost_acc", 0.07, delta, col, 0.28, 0.56)

static func on_swap_land(zb: ZombieBase, col: Color) -> void:
	if zb == null or not is_instance_valid(zb): return
	if zb.get_parent() != null:
		var arcs: BossEnergyArcLayer = zb.get_parent().get_node_or_null("BossEnergyArcLayer") as BossEnergyArcLayer
		if arcs != null: arcs.remove_arc_by_key(_swap_arc_key(zb))
		if DisplayServer.get_name() != "headless":
			var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(zb.get_parent())
			if gfx != null:
				gfx.spawn_shockwave(zb.position + Vector2(0.0, 22.0), col, 86.0, 1, false)
				gfx.spawn_debris(zb.position + Vector2(0.0, 18.0), col, 10, 150.0, "star" if _is_queen(zb) else "bone")
	zb.z_index = 2; apply_grounded_shadow(zb, 0.0, 72.0); _shake(zb, 3.5, 0.14, Vector2.DOWN); _sfx(zb, "dirt_rise", 0.05, -4.0)

static func tick_swap_land(zb: ZombieBase, u: float) -> void:
	if zb == null or zb.anim_sprite == null: return
	var cu: float = clampf(u, 0.0, 1.0); var e: float = 1.0 - pow(1.0 - cu, 2.0)
	if _is_queen(zb):
		_show_pose(zb, "silk_bind_matrix", mini(11, 6 + int(cu * 6.0)))
		apply_sprite_pose(zb, Vector2(lerpf(1.14, 1.0, e), lerpf(0.86, 1.0, e)), 0.0)
	else:
		_show_pose(zb, "bone_salvage", mini(7, 4 + int(cu * 4.0)))
		apply_sprite_pose(zb, Vector2(lerpf(1.12, 1.0, e), lerpf(0.88, 1.0, e)), 0.0)
		zb.tint_comp.set_factor(TINT_KEY, Color(0.88, 1.12, 1.18, lerpf(0.82, 1.0, e)), zb.anim_sprite)

static func on_strong_push_enter(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb): return
	ensure_base_caches(zb); var col := Color(1.0, 0.32, 0.22, 1.0)
	if zb.get_parent() != null:
		var arcs: BossEnergyArcLayer = BossEnergyArcLayer.ensure(zb.get_parent())
		if arcs != null: arcs.spawn_eye_glint(zb, _eye_off(zb), col.lightened(0.28), 0.70)
		if DisplayServer.get_name() != "headless":
			var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(zb.get_parent())
			if gfx != null:
				gfx.spawn_shockwave(zb.position + Vector2(0.0, 18.0), col, 132.0, 2, true)
				gfx.spawn_debris(zb.position + Vector2(0.0, 12.0), col, 16, 190.0, "star")
			if zb.anim_sprite != null and zb.is_inside_tree():
				var base_s: Vector2 = zb.get_meta(META_BASE_SCALE, zb.anim_sprite.scale) as Vector2
				zb.anim_sprite.scale = base_s * 1.12
				zb.create_tween().tween_property(zb.anim_sprite, "scale", base_s, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shake(zb, 6.5, 0.22, Vector2.UP); _sfx(zb, "boss_phase_roar", 0.04, -3.5)

static func on_retreat_prep_start(zb: ZombieBase, pick: Dictionary, total_dur: float, phase: int) -> void:
	ensure_base_caches(zb); begin_move_telegraph(zb, pick, total_dur, color_for(zb), phase)
	if zb != null and zb.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, 28.0), color_for(zb), 48.0, 0.22)
	_sfx(zb, "boss_telegraph_rise", 0.05, -6.0)

static func tick_retreat_prep(zb: ZombieBase, u: float) -> void:
	if zb == null: return
	var cu: float = clampf(u, 0.0, 1.0)
	_show_pose(zb, "bone_dash_slash" if _is_lord(zb) else "dual_slam", 1)
	apply_sprite_pose(zb, Vector2(1.0 + 0.14 * cu, 1.0 - 0.16 * cu), 0.0)

static func on_retreat_launch(zb: ZombieBase) -> void:
	if zb == null: return
	clear_move_telegraph(zb); zb.z_index = 6; zb.trait_state["_retreat_ghost_acc"] = 0.0
	if zb.get_parent() != null and DisplayServer.get_name() != "headless":
		var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(zb.get_parent())
		if gfx != null: gfx.spawn_debris(zb.position + Vector2(0.0, 20.0), Color(0.62, 0.46, 0.30), 8, 150.0, "chunk")
	_sfx(zb, "pole_vault", 0.06, -4.0)

static func tick_retreat_air(zb: ZombieBase, u: float, arc_h: float, delta: float) -> void:
	if zb == null: return
	var cu: float = clampf(u, 0.0, 1.0)
	_show_pose(zb, "bone_dash_slash" if _is_lord(zb) else "dual_slam", 4 if _is_lord(zb) else 3)
	apply_sprite_pose(zb, Vector2(0.94, 1.09), lerpf(-0.14, 0.12, cu) * (-1.0 if (zb.anim_sprite != null and zb.anim_sprite.flip_h) else 1.0))
	apply_grounded_shadow(zb, arc_h, 96.0)
	_emit_trail_ghost(zb, "_retreat_ghost_acc", 0.075, delta, color_for(zb), 0.30, 0.56)

static func on_retreat_land(zb: ZombieBase, spawn_crack: bool = false) -> void:
	if zb == null: return
	zb.z_index = 2; apply_grounded_shadow(zb, 0.0, 96.0)
	if spawn_crack and _is_tyrant(zb): BossPatrolInterruptHelper.try_spawn_tyrant_stomp_crack(zb)
	if zb.get_parent() != null:
		var arcs: BossEnergyArcLayer = zb.get_parent().get_node_or_null("BossEnergyArcLayer") as BossEnergyArcLayer
		if arcs != null: arcs.remove_arc_by_key(_swap_arc_key(zb))
		if DisplayServer.get_name() != "headless":
			var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(zb.get_parent())
			if gfx != null:
				gfx.spawn_shockwave(zb.position + Vector2(0.0, 24.0), color_for(zb), 112.0, 2, true)
				gfx.spawn_debris(zb.position + Vector2(0.0, 18.0), Color(0.62, 0.46, 0.30), 12, 185.0, "bone" if _is_lord(zb) else "chunk")
	_shake(zb, 6.8, 0.22, Vector2.DOWN); _sfx(zb, "gargantuar_thump", 0.05, -2.0)

static func tick_retreat_land(zb: ZombieBase, u: float) -> void:
	if zb == null: return
	var e: float = 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 2.0)
	_show_pose(zb, "bone_dash_slash" if _is_lord(zb) else "dual_slam", 7 if _is_lord(zb) else 9)
	apply_sprite_pose(zb, Vector2(lerpf(1.18, 1.0, e), lerpf(0.82, 1.0, e)), 0.0)

static func finish_patrol_pose(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb): return
	zb.trait_state.erase("_patrol_pose_anim"); zb.trait_state.erase("_patrol_pose_frame"); restore_neutral_pose(zb, true)
	if zb.is_active and zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null:
		var anim: String = _resolve_pose_anim(zb, "walk")
		if zb.anim_sprite.sprite_frames.has_animation(anim): zb.anim_sprite.play(anim)
		if _is_tyrant(zb): ZombieRedEyeTyrantGait.sync_walk_speed(zb)
		else: zb._sync_anim_speed()
static func cancel_all(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb): return
	if zb.get_parent() != null:
		var arcs: BossEnergyArcLayer = zb.get_parent().get_node_or_null("BossEnergyArcLayer") as BossEnergyArcLayer
		if arcs != null: arcs.remove_arc_by_key(_swap_arc_key(zb))
		if zb.trait_state.has("_boss_swap_phase") or zb.trait_state.has("_boss_retreat_phase"): clear_move_telegraph(zb)
	zb.trait_state.erase("_patrol_pose_anim"); zb.trait_state.erase("_patrol_pose_frame"); restore_neutral_pose(zb, true)
static func _emit_trail_ghost(zb: ZombieBase, acc_key: String, interval: float, delta: float, col: Color, dur: float, alpha: float) -> void:
	if zb.get_parent() == null or DisplayServer.get_name() == "headless": return
	var acc: float = float(zb.trait_state.get(acc_key, 0.0)) + delta
	if acc >= interval:
		acc = 0.0; var fx: BossAfterimageFX = BossAfterimageFX.ensure(zb.get_parent())
		if fx != null: fx.spawn_ghost(zb, col, dur, alpha)
	zb.trait_state[acc_key] = acc
