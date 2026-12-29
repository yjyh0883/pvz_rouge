extends RefCounted
class_name BossPatrolHelper

## 分类型 Boss 机动控制器（零 Autoload 静态引用）：委托 Planner/Interrupt/ZoneOverlay/AnimHelper

const PATROL_MIN_X: float = 610.0
const PATROL_MAX_X: float = 910.0
const RETREAT_MIN_X: float = 810.0
const RETREAT_MAX_X: float = 910.0
const RETREAT_TARGET_X: float = 860.0
const QUEEN_SWAP_CD: float = 16.0
const MARSHAL_SWAP_CD: float = 18.0
const SWAP_PREP_SEC: float = 1.2
const SWAP_TRANSIT_SEC: float = 0.35
const SWAP_LAND_SEC: float = 0.25
const TURN_PIVOT_SEC: float = 0.24
const ACCEL_SEC: float = 0.18
const RETREAT_PREP_SEC: float = 0.50
const RETREAT_AIR_SEC: float = 0.40
const RETREAT_LAND_SEC: float = 0.20
const POST_RETREAT_GRACE_SEC: float = 0.9
const MAX_RETREATS: int = 2
const MAX_SUMMONS_PER_BOSS: int = 4
const WALL_IDS: Array[String] = ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "explode_o_nut"]

static func is_patrol_boss(zb: ZombieBase) -> bool:
	return zb != null and zb.is_boss and zb.zombie_data != null and zb.zombie_data.zombie_id in ["pansidong_queen", "baiguling_banner"]

static func is_retreat_melee_boss(zb: ZombieBase) -> bool:
	return zb != null and zb.is_boss and zb.zombie_data != null and zb.zombie_data.zombie_id in ["baiguling_lord", "red_eye_tyrant"]

static func is_strong_push(zb: ZombieBase) -> bool: return zb != null and bool(zb.trait_state.get("_boss_strong_push", false))
static func is_busy(zb: ZombieBase) -> bool: return zb != null and (str(zb.trait_state.get("_boss_swap_phase", "")) != "" or str(zb.trait_state.get("_boss_retreat_phase", "")) != "")
static func is_visual_controlled(zb: ZombieBase) -> bool: return zb != null and (is_busy(zb) or float(zb.trait_state.get("_patrol_turn_t", 0.0)) > 0.0)
static func get_swap_interval(zb: ZombieBase) -> float: return BossPatrolPlanner.get_swap_cooldown(zb)

static func cancel_maneuver(zb: ZombieBase) -> void:
	if zb == null: return
	BossPatrolAnimHelper.cancel_all(zb)
	for k: String in ["_boss_swap_phase", "_swap_t", "_swap_prep_dur", "_swap_transit_dur", "_swap_target", "_swap_from", "_swap_ghost_acc", "_swap_row_switched", "_boss_retreat_phase", "_retreat_t", "_retreat_prep_dur", "_retreat_transit_dur", "_retreat_land_dur", "_retreat_from", "_retreat_to", "_retreat_row", "_retreat_pick", "_retreat_ghost_acc", "_retreat_row_switched", "_patrol_move_kind", "_patrol_int_dmg", "_patrol_turn_t", "_patrol_turn_to_right", "_patrol_turn_flipped", "_patrol_accel_t"]:
		zb.trait_state.erase(k)

static func count_owned_summons(zb: ZombieBase) -> int:
	if zb == null or not is_instance_valid(zb): return 0
	var tree: SceneTree = zb.get_tree() if zb.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	if tree == null: return 0
	var oid: int = zb.get_instance_id(); var cnt: int = 0
	for zv: Variant in tree.get_nodes_in_group("zombies"):
		var oz: ZombieBase = zv as ZombieBase
		if oz != null and is_instance_valid(oz) and oz.is_active and int(oz.get_meta("boss_summon_owner", 0)) == oid: cnt += 1
	return cnt

static func queue_phase_retreat(zb: ZombieBase, stage: int) -> void:
	if not is_retreat_melee_boss(zb): return
	if BossPatrolInterruptHelper.is_lord_locked(zb) or BossPatrolInterruptHelper.is_tyrant_locked(zb): return
	if zb.zombie_data != null and zb.zombie_data.zombie_id == "red_eye_tyrant" and stage >= 3: return
	var st: Dictionary = zb.trait_state
	if int(st.get("_retreats_done", 0)) >= MAX_RETREATS or bool(st.get("_retreat_queued", false)) or str(st.get("_boss_retreat_phase", "")) != "": return
	st["_retreat_queued"] = true

static func consume_grace_timer(zb: ZombieBase, delta: float) -> bool:
	if zb == null: return false
	var g: float = float(zb.trait_state.get("_boss_post_retreat_grace_t", 0.0))
	if g <= 0.0: return false
	g = maxf(0.0, g - delta); zb.trait_state["_boss_post_retreat_grace_t"] = g
	return g > 0.0

static func set_facing_right(zb: ZombieBase, face_right: bool, silent: bool = false) -> void:
	if zb == null or zb.anim_sprite == null: return
	BossPatrolAnimHelper.ensure_base_caches(zb)
	var sp: AnimatedSprite2D = zb.anim_sprite; var changed: bool = sp.flip_h != face_right
	sp.flip_h = face_right; sp.position.x = -zb._base_sprite_pos.x if face_right else zb._base_sprite_pos.x
	if changed and not silent and zb.is_inside_tree() and DisplayServer.get_name() != "headless":
		var base_s: Vector2 = zb.get_meta("_base_sprite_scale", sp.scale) as Vector2
		sp.scale = Vector2(base_s.x * 1.12, base_s.y * 0.88)
		zb.create_tween().tween_property(sp, "scale", base_s, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if zb.get_parent() != null: FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, 28.0), Color(0.85, 0.78, 0.65, 0.45), 34.0, 0.22)

static func _get_phase(zb: ZombieBase) -> int:
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	return ctrl.get_phase() if ctrl != null else 1

static func _enter_strong_push(zb: ZombieBase) -> void:
	if is_strong_push(zb): return
	cancel_maneuver(zb); zb.trait_state["_boss_strong_push"] = true; set_facing_right(zb, false, true)
	zb.tint_comp.set_factor("boss_enrage", Color(1.25, 0.74, 0.68, 1.0), zb.anim_sprite)
	if zb.get_parent() != null:
		BossPatrolZoneOverlay.ensure(zb.get_parent()).on_strong_push(zb)
		var tel: BossTelegraphLayer = zb.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
		if tel != null: tel.clear_owner(zb.get_instance_id())
	BossPatrolAnimHelper.on_strong_push_enter(zb)

static func pick_safe_swap_target(zb: ZombieBase, grid: GridManager, target_x: float, is_phase_retreat: bool = false) -> Dictionary: return BossPatrolPlanner.pick_safe_swap_target(zb, grid, target_x, is_phase_retreat)
static func tick_retreat(zb: ZombieBase, delta: float) -> bool: return _tick_retreat(zb, delta) if (zb != null and zb.is_active and is_retreat_melee_boss(zb)) else false
static func tick_patrol(zb: ZombieBase, delta: float) -> bool: return _tick_patrol(zb, delta) if (zb != null and zb.is_active and is_patrol_boss(zb)) else false
static func tick(zb: ZombieBase, delta: float) -> bool: return tick_retreat(zb, delta) or tick_patrol(zb, delta)

static func _begin_melee_move(zb: ZombieBase, pick: Dictionary, kind: String) -> void:
	var st: Dictionary = zb.trait_state; var is_ret: bool = kind == "retreat"
	var p_dur: float = BossPatrolInterruptHelper.get_effective_prep_sec(BossPatrolPlanner.get_prep_sec(zb, is_ret))
	var tr_dur: float = BossPatrolPlanner.get_transit_sec(zb, is_ret)
	var l_dur: float = BossPatrolPlanner.get_land_sec(zb, is_ret)
	var dest_x: float = float(pick.get("x", zb.position.x)); var dest_y: float = float(pick.get("y", zb.position.y))
	st["_retreat_from"] = zb.position; st["_retreat_to"] = Vector2(dest_x, dest_y); st["_retreat_row"] = int(pick.get("row", zb.row))
	st["_retreat_pick"] = pick; st["_retreat_prep_dur"] = p_dur; st["_retreat_transit_dur"] = tr_dur; st["_retreat_land_dur"] = l_dur
	st["_retreat_t"] = p_dur; st["_boss_retreat_phase"] = "prep"; st["_patrol_move_kind"] = kind
	st["_retreat_row_switched"] = false; st["_patrol_int_dmg"] = 0.0
	if is_ret: st["_retreats_done"] = int(st.get("_retreats_done", 0)) + 1
	elif kind == "flank": st["_flanks_done"] = int(st.get("_flanks_done", 0)) + 1
	elif kind == "stomp": st["_stomps_done"] = int(st.get("_stomps_done", 0)) + 1
	if zb.is_eating: zb._stop_eating()
	for k: String in ["lord_pose", "tyrant_pose", "lord_hit", "tyrant_hit1", "tyrant_hit2"]: st.erase(k)
	ZombieBoneLord.cleanup(zb); ZombieRedEyeTyrant.cleanup(zb)
	set_facing_right(zb, dest_x > zb.position.x + 8.0, true)
	BossPatrolAnimHelper.on_retreat_prep_start(zb, pick, p_dur + tr_dur, _get_phase(zb))
	BossPatrolAnimHelper.tick_retreat_prep(zb, 0.0)

static func _try_melee_active_move(zb: ZombieBase, delta: float) -> bool:
	var st: Dictionary = zb.trait_state; var zid: String = zb.zombie_data.zombie_id
	if not st.has("_boss_melee_swap_cd"): st["_boss_melee_swap_cd"] = BossPatrolPlanner.get_swap_cooldown(zb)
	var cd: float = maxf(0.0, float(st["_boss_melee_swap_cd"]) - delta); st["_boss_melee_swap_cd"] = cd
	if zid == "baiguling_lord":
		var blocking: bool = false
		if zb.is_eating and zb.current_target != null and is_instance_valid(zb.current_target):
			var pd: PlantData = zb.current_target.get("plant_data") as PlantData
			blocking = pd != null and (pd.plant_id in WALL_IDS)
		st["_lord_wall_block_t"] = (float(st.get("_lord_wall_block_t", 0.0)) + delta) if blocking else 0.0
		if BossPatrolInterruptHelper.is_lord_locked(zb) or int(st.get("_flanks_done", 0)) >= BossPatrolPlanner.get_max_active_swaps(zb): return false
		if float(st["_lord_wall_block_t"]) < 7.5 or cd > 0.0 or not BossPatrolInterruptHelper.can_start_maneuver(zb): return false
		var pick: Dictionary = BossPatrolPlanner.pick_safe_swap_target(zb, zb._get_grid_manager(), zb.position.x, false)
		if pick.is_empty(): return false
		st["_lord_wall_block_t"] = 0.0; st["_boss_melee_swap_cd"] = BossPatrolPlanner.get_swap_cooldown(zb)
		_begin_melee_move(zb, pick, "flank"); return true
	if zid == "red_eye_tyrant":
		if BossPatrolInterruptHelper.is_tyrant_locked(zb) or int(st.get("_stomps_done", 0)) >= BossPatrolPlanner.get_max_active_swaps(zb): return false
		if zb.position.x <= BossPatrolPlanner.COL4_CENTER_X or zb.position.x > BossPatrolPlanner.COL8_CENTER_X or cd > 0.0 or not BossPatrolInterruptHelper.can_start_maneuver(zb): return false
		var pick2: Dictionary = BossPatrolPlanner.pick_safe_swap_target(zb, zb._get_grid_manager(), zb.position.x, false)
		if pick2.is_empty(): return false
		st["_boss_melee_swap_cd"] = BossPatrolPlanner.get_swap_cooldown(zb)
		_begin_melee_move(zb, pick2, "stomp"); return true
	return false

static func _tick_retreat(zb: ZombieBase, delta: float) -> bool:
	var st: Dictionary = zb.trait_state
	var stag: float = float(st.get("_patrol_stagger_t", 0.0))
	if stag > 0.0:
		st["_patrol_stagger_t"] = maxf(0.0, stag - delta)
		if float(st["_patrol_stagger_t"]) <= 0.0: st.erase("_patrol_stagger_t")
		return true
	var ph: String = str(st.get("_boss_retreat_phase", ""))
	if ph == "":
		if not bool(st.get("_retreat_queued", false)): return _try_melee_active_move(zb, delta)
		st["_retreat_queued"] = false
		if BossPatrolInterruptHelper.is_lord_locked(zb) or BossPatrolInterruptHelper.is_tyrant_locked(zb) or int(st.get("_retreats_done", 0)) >= MAX_RETREATS: return false
		var grid: GridManager = zb._get_grid_manager()
		var pick: Dictionary = BossPatrolPlanner.pick_safe_swap_target(zb, grid, zb.position.x, true)
		if pick.is_empty(): return false
		st["_boss_melee_swap_cd"] = maxf(float(st.get("_boss_melee_swap_cd", 0.0)), 15.0)
		_begin_melee_move(zb, pick, "retreat"); return true
	var t: float = float(st.get("_retreat_t", 0.0)) - delta; st["_retreat_t"] = t
	if ph == "prep":
		var pdur: float = maxf(0.01, float(st.get("_retreat_prep_dur", RETREAT_PREP_SEC)))
		var up: float = clampf(1.0 - t / pdur, 0.0, 1.0)
		if zb.get_parent() != null:
			var tel: BossTelegraphLayer = zb.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
			if tel != null: tel.update_progress(zb.get_instance_id(), up)
		BossPatrolAnimHelper.tick_retreat_prep(zb, up)
		if t <= 0.0:
			var pick_chk: Dictionary = st.get("_retreat_pick", {}) as Dictionary
			if not pick_chk.is_empty() and not BossPatrolPlanner.revalidate_landing(zb, zb._get_grid_manager(), pick_chk):
				cancel_maneuver(zb); st["_boss_melee_swap_cd"] = BossPatrolPlanner.get_swap_cooldown(zb); return true
			st["_boss_retreat_phase"] = "air"; st["_retreat_t"] = float(st.get("_retreat_transit_dur", RETREAT_AIR_SEC))
			BossPatrolAnimHelper.on_retreat_launch(zb)
		return true
	if ph == "air":
		var tdur: float = maxf(0.01, float(st.get("_retreat_transit_dur", RETREAT_AIR_SEC)))
		var u: float = clampf(1.0 - t / tdur, 0.0, 1.0)
		var p0: Vector2 = st["_retreat_from"] as Vector2; var p1: Vector2 = st["_retreat_to"] as Vector2
		var arc_h: float = sin(u * PI) * 96.0
		zb.position = p0.lerp(p1, u) + Vector2(0.0, -arc_h)
		if u >= 0.5 and not bool(st.get("_retreat_row_switched", false)):
			st["_prev_swap_row"] = zb.row; zb.row = int(st["_retreat_row"]); st["_retreat_row_switched"] = true; ZombieSpatialCache.invalidate()
		BossPatrolAnimHelper.tick_retreat_air(zb, u, arc_h, delta)
		if t <= 0.0:
			zb.row = int(st["_retreat_row"]); zb.position = p1; ZombieSpatialCache.invalidate(); set_facing_right(zb, false, true)
			var is_stomp: bool = str(st.get("_patrol_move_kind", "")) == "stomp"
			st["_boss_retreat_phase"] = "land"; st["_retreat_t"] = float(st.get("_retreat_land_dur", RETREAT_LAND_SEC))
			BossPatrolAnimHelper.on_retreat_land(zb, is_stomp); BossPatrolAnimHelper.tick_retreat_land(zb, 0.0)
		return true
	var ldur: float = maxf(0.01, float(st.get("_retreat_land_dur", RETREAT_LAND_SEC)))
	BossPatrolAnimHelper.tick_retreat_land(zb, clampf(1.0 - t / ldur, 0.0, 1.0))
	if t <= 0.0:
		cancel_maneuver(zb); st["_boss_post_retreat_grace_t"] = POST_RETREAT_GRACE_SEC
		st["lord_stance"] = mini(int(st.get("lord_stance", 0)), ZombieBoneLord.STANCE_CAP - 1)
		st["tyrant_rage"] = mini(int(st.get("tyrant_rage", 0)), ZombieRedEyeTyrant.RAGE_CAP - 1)
		BossPatrolAnimHelper.finish_patrol_pose(zb)
	return true

static func _tick_patrol(zb: ZombieBase, delta: float) -> bool:
	var st: Dictionary = zb.trait_state
	var stag: float = float(st.get("_patrol_stagger_t", 0.0))
	if stag > 0.0:
		st["_patrol_stagger_t"] = maxf(0.0, stag - delta)
		if float(st["_patrol_stagger_t"]) <= 0.0: st.erase("_patrol_stagger_t")
		return true
	if is_strong_push(zb): return false
	var push_t: float = BossEscapeService.get_strong_push_sec(zb.zombie_data.zombie_id)
	if _get_phase(zb) >= 3 or (push_t > 0.0 and BossEscapeService.get_elapsed_sec(zb) >= push_t):
		_enter_strong_push(zb); return false
	var ph_i: int = _get_phase(zb); var bounds: Vector2 = BossPatrolPlanner.get_patrol_bounds(zb, ph_i)
	if zb.position.x > bounds.y and not bool(st.get("_patrol_entered", false)): return false
	if not bool(st.get("_patrol_entered", false)):
		st["_patrol_entered"] = true; st["_patrol_target_x"] = clampf(zb.position.x - 140.0, bounds.x, bounds.y)
		st["_boss_swap_cd"] = get_swap_interval(zb)
		if zb.get_parent() != null: BossPatrolZoneOverlay.ensure(zb.get_parent()).on_patrol_entered(zb)
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	if ctrl != null and ctrl.get_state_id() == "skill_cast":
		if float(st.get("_patrol_turn_t", 0.0)) > 0.0: st.erase("_patrol_turn_t"); st.erase("_patrol_turn_flipped"); BossPatrolAnimHelper.restore_neutral_pose(zb, false)
		set_facing_right(zb, false, true); return true
	var swap_ph: String = str(st.get("_boss_swap_phase", ""))
	if swap_ph != "": return _tick_swap(zb, delta, swap_ph)
	if zb.is_eating:
		if float(st.get("_patrol_turn_t", 0.0)) > 0.0: st.erase("_patrol_turn_t"); st.erase("_patrol_turn_flipped"); BossPatrolAnimHelper.restore_neutral_pose(zb, false)
		set_facing_right(zb, false, true); return false
	var scd: float = float(st.get("_boss_swap_cd", get_swap_interval(zb))) - delta; st["_boss_swap_cd"] = scd
	if scd <= 0.0 and int(st.get("_active_swaps_done", 0)) < BossPatrolPlanner.get_max_active_swaps(zb) and BossPatrolInterruptHelper.can_start_maneuver(zb):
		var pick: Dictionary = BossPatrolPlanner.pick_safe_swap_target(zb, zb._get_grid_manager(), clampf(zb.position.x, bounds.x, bounds.y))
		st["_boss_swap_cd"] = get_swap_interval(zb)
		if not pick.is_empty():
			var p_dur: float = BossPatrolInterruptHelper.get_effective_prep_sec(BossPatrolPlanner.get_prep_sec(zb, false))
			var tr_dur: float = BossPatrolPlanner.get_transit_sec(zb, false)
			st.erase("_patrol_turn_t"); st.erase("_patrol_turn_flipped"); st["_swap_from"] = zb.position; st["_swap_row_switched"] = false
			st["_boss_swap_phase"] = "prep"; st["_swap_prep_dur"] = p_dur; st["_swap_transit_dur"] = tr_dur; st["_swap_t"] = p_dur
			st["_swap_target"] = pick; st["_patrol_move_kind"] = "swap"; st["_patrol_int_dmg"] = 0.0
			st["_active_swaps_done"] = int(st.get("_active_swaps_done", 0)) + 1
			BossPatrolAnimHelper.on_swap_prep_start(zb, pick, p_dur, tr_dur, BossPatrolAnimHelper.color_for(zb), ph_i)
			BossPatrolAnimHelper.tick_swap_prep(zb, 0.0); return true
	var turn_t: float = float(st.get("_patrol_turn_t", 0.0))
	if turn_t > 0.0:
		turn_t -= delta; st["_patrol_turn_t"] = turn_t
		st["_patrol_turn_flipped"] = BossPatrolAnimHelper.tick_turn_pivot(zb, clampf(1.0 - turn_t / maxf(0.01, TURN_PIVOT_SEC), 0.0, 1.0), bool(st.get("_patrol_turn_to_right", false)), bool(st.get("_patrol_turn_flipped", false)))
		if turn_t <= 0.0: st.erase("_patrol_turn_t"); st.erase("_patrol_turn_flipped"); st["_patrol_accel_t"] = ACCEL_SEC; BossPatrolAnimHelper.finish_patrol_pose(zb)
		return true
	var tx: float = float(st.get("_patrol_target_x", bounds.x)); var dx: float = tx - zb.position.x
	if absf(dx) <= 6.0:
		var anc: Dictionary = BossPatrolPlanner.compute_queen_anchor(zb, zb._get_grid_manager(), ph_i) if zb.zombie_data.zombie_id == "pansidong_queen" else BossPatrolPlanner.compute_marshal_anchor(zb, zb._get_grid_manager(), ph_i)
		var cx: float = float(anc["x"]); var amp: float = float(anc["amp"])
		var go_r: bool = zb.position.x <= cx
		tx = clampf(cx + (randf_range(amp * 0.5, amp) if go_r else -randf_range(amp * 0.5, amp)), bounds.x, bounds.y)
		st["_patrol_target_x"] = tx; dx = tx - zb.position.x
		if zb.anim_sprite != null and (dx > 0.0) != zb.anim_sprite.flip_h:
			st["_patrol_turn_t"] = TURN_PIVOT_SEC; st["_patrol_turn_to_right"] = dx > 0.0; st["_patrol_turn_flipped"] = false
			BossPatrolAnimHelper.tick_turn_pivot(zb, 0.0, dx > 0.0, false); return true
	set_facing_right(zb, dx > 0.0, true)
	var acc_t: float = maxf(0.0, float(st.get("_patrol_accel_t", 0.0)) - delta); st["_patrol_accel_t"] = acc_t
	var acc_m: float = lerpf(0.35, 1.0, clampf(1.0 - acc_t / maxf(0.01, ACCEL_SEC), 0.0, 1.0)) if acc_t > 0.0 else 1.0
	var eff_spd: float = zb.speed * zb.speed_factors.get_product() * acc_m
	BossPatrolAnimHelper.sync_patrol_walk(zb, eff_spd)
	zb.position.x = move_toward(zb.position.x, tx, eff_spd * delta)
	RoofLayoutHelper.sync_entity_y(zb, zb._get_grid_manager(), zb.row)
	zb._check_plant_collision()
	return true

static func _tick_swap(zb: ZombieBase, delta: float, ph: String) -> bool:
	var st: Dictionary = zb.trait_state; var t: float = float(st.get("_swap_t", 0.0)) - delta; st["_swap_t"] = t
	var pick: Dictionary = st.get("_swap_target", {}) as Dictionary; var col: Color = BossPatrolAnimHelper.color_for(zb)
	var to_p := Vector2(float(pick.get("x", zb.position.x)), float(pick.get("y", zb.position.y)))
	if ph == "prep":
		var u_p: float = clampf(1.0 - t / maxf(0.01, float(st.get("_swap_prep_dur", SWAP_PREP_SEC))), 0.0, 1.0)
		if zb.get_parent() != null:
			var tel: BossTelegraphLayer = zb.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
			if tel != null: tel.update_progress(zb.get_instance_id(), u_p)
		BossPatrolAnimHelper.tick_swap_prep(zb, u_p)
		if t <= 0.0:
			if not BossPatrolPlanner.revalidate_landing(zb, zb._get_grid_manager(), pick): cancel_maneuver(zb); return true
			var from_p: Vector2 = zb.position; st["_swap_from"] = from_p
			BossPatrolAnimHelper.on_swap_transit_start(zb, from_p, col); BossPatrolAnimHelper.tick_swap_transit(zb, from_p, to_p, 0.0, 0.0, col)
			st["_boss_swap_phase"] = "transit"; st["_swap_t"] = float(st.get("_swap_transit_dur", SWAP_TRANSIT_SEC))
		return true
	if ph == "transit":
		var u_tr: float = clampf(1.0 - t / maxf(0.01, float(st.get("_swap_transit_dur", SWAP_TRANSIT_SEC))), 0.0, 1.0)
		BossPatrolAnimHelper.tick_swap_transit(zb, st.get("_swap_from", zb.position) as Vector2, to_p, u_tr, delta, col)
		if u_tr >= 0.5 and not bool(st.get("_swap_row_switched", false)):
			st["_prev_swap_row"] = zb.row; zb.row = int(pick.get("row", zb.row)); st["_swap_row_switched"] = true; ZombieSpatialCache.invalidate()
		if t <= 0.0:
			zb.row = int(pick.get("row", zb.row)); zb.position = to_p; ZombieSpatialCache.invalidate()
			var grid: GridManager = zb._get_grid_manager()
			if grid != null:
				var p_t: Node = grid.get_plant_at(zb.row, RoofLayoutHelper.world_col(grid, zb.position.x))
				if p_t != null and is_instance_valid(p_t) and p_t.get("plant_data") != null and str(p_t.get("plant_data").get("plant_id")) in ["spikeweed", "spikerock"]: zb.take_damage(20.0, "spike")
			BossPatrolAnimHelper.on_swap_land(zb, col); BossPatrolAnimHelper.tick_swap_land(zb, 0.0)
			st["_boss_swap_phase"] = "land"; st["_swap_t"] = SWAP_LAND_SEC
		return true
	BossPatrolAnimHelper.tick_swap_land(zb, clampf(1.0 - t / maxf(0.01, SWAP_LAND_SEC), 0.0, 1.0))
	if t <= 0.0: cancel_maneuver(zb); st["_boss_post_retreat_grace_t"] = POST_RETREAT_GRACE_SEC; set_facing_right(zb, false, true); BossPatrolAnimHelper.finish_patrol_pose(zb)
	return true
