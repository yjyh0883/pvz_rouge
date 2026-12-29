extends RefCounted
class_name ZombieRedEyeTyrant

## Heavy Dual-Mace Boss: real melee impacts build rage (0..3); at 3/3 triggers
## interruptible dual_slam (2-hit combo) or ground_quake (2-tile shockwave).
const ID := "red_eye_tyrant"
const MELEE := 86.0
const RAGE_CAP := 3
const WINDUP := 1.5
const RECOVER := 0.8
const STAGGER := 2.0

static func is_tyrant(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and zb.zombie_data.zombie_id == ID

static func armored(zb: ZombieBase) -> bool:
	return not zb.armor_broken and zb.current_armor_health > 0.0

static func anim_name(zb: ZombieBase, base: String) -> String:
	var root := base
	for ending: String in ["_armless", "_dmg1", "_dmg2", "_alt"]:
		if root.ends_with(ending): root = root.trim_suffix(ending)
	if root == "die": return "die"
	return root + ("_alt" if not armored(zb) and root != "armor_break" else "") + ("_armless" if zb.arm_dropped else "")

static func _show(zb: ZombieBase, root: String, frame: int) -> void:
	var sp := zb.anim_sprite
	var anim := anim_name(zb, root)
	zb.trait_state["tyrant_frame"] = frame
	if sp == null or sp.sprite_frames == null or not sp.sprite_frames.has_animation(anim): return
	if sp.animation != anim: sp.play(anim)
	sp.pause()
	sp.set_frame_and_progress(clampi(frame, 0, sp.sprite_frames.get_frame_count(anim) - 1), 0.0)

static func sync_damage(zb: ZombieBase) -> bool:
	if not is_tyrant(zb) or not zb.trait_state.has("tyrant_pose"): return false
	_show(zb, str(zb.trait_state["tyrant_pose"]), int(zb.trait_state.get("tyrant_frame", 0)))
	return true

static func _cell_target(grid: GridManager, cell: Vector2i) -> PlantBase:
	if grid == null or cell.x < 0 or cell.x >= GridManager.COLS or cell.y < 0 or cell.y >= GridManager.ROWS: return null
	var p := grid.get_bite_target_at(cell.y, cell.x) as PlantBase
	if not is_instance_valid(p) or not p.is_active or p.plant_data == null or p.plant_data.plant_type == "trap": return null
	return p

static func nearest(zb: ZombieBase) -> Dictionary:
	var grid := zb._get_grid_manager()
	if grid == null or zb.row < 0 or zb.row >= GridManager.ROWS: return {}
	var choice: Dictionary = {}
	var best := INF
	for c: int in range(GridManager.COLS):
		var cell := Vector2i(c, zb.row)
		var p := _cell_target(grid, cell)
		if p == null: continue
		var dx := zb.position.x - grid.grid_to_world(cell.y, cell.x).x
		if dx >= -12.0 and dx < best:
			best = dx; choice = {"cell": cell, "plant": p, "dx": dx}
	return choice

static func _phase(zb: ZombieBase) -> int:
	var ctrl := zb.get_node_or_null("BossFsmController") as BossFsmController
	return ctrl.get_phase() if ctrl != null else (1 if armored(zb) else 2)

static func _clear_marks(zb: ZombieBase) -> void:
	zb.trait_state.erase("tyrant_cells")
	BossCinematicDirector.on_skill_cancel(zb, false)

static func cleanup(zb: ZombieBase) -> void:
	if is_tyrant(zb):
		_clear_marks(zb)
		ZombieRedEyeTyrantGait.reset_walk_fx(zb, true)

static func _walk(zb: ZombieBase, delta: float = 0.0) -> void:
	_clear_marks(zb)
	if zb.trait_state.has("tyrant_settle_t"):
		ZombieRedEyeTyrantGait.reset_settle(zb)
	for key: String in ["tyrant_pose", "tyrant_frame", "tyrant_elapsed", "tyrant_duration", "tyrant_target", "tyrant_hit1", "tyrant_hit2", "tyrant_interrupt_damage"]:
		zb.trait_state.erase(key)
	zb.is_eating = false; zb.current_target = null
	var sp := zb.anim_sprite
	var n := anim_name(zb, "walk")
	if sp != null and sp.sprite_frames != null and sp.sprite_frames.has_animation(n):
		if str(sp.animation).begins_with("walk"):
			if sp.animation != n:
				ZombieDamageVisuals.play_preserve_progress(sp, n)
			elif not sp.is_playing():
				sp.play(n)
		else:
			sp.play(n)
			sp.set_frame_and_progress(0, 0.0)
		ZombieRedEyeTyrantGait.tick_walk(zb, delta)

static func _begin(zb: ZombieBase, pose: String, dur: float, target: Dictionary = {}) -> void:
	_clear_marks(zb)
	var from_walk := zb.anim_sprite != null and str(zb.anim_sprite.animation).begins_with("walk")
	ZombieRedEyeTyrantGait.reset_walk_fx(zb, true)
	if zb.anim_sprite != null: zb.anim_sprite.speed_scale = 1.0
	var st := zb.trait_state
	st["tyrant_pose"] = pose; st["tyrant_elapsed"] = 0.0; st["tyrant_duration"] = dur
	st["tyrant_hit1"] = false; st["tyrant_hit2"] = false; st["tyrant_target"] = target; st["tyrant_interrupt_damage"] = 0.0
	zb.is_eating = pose == "eat"; zb.current_target = target.get("plant") if zb.is_eating else null
	_show(zb, pose, 0)
	if pose == "eat" and from_walk:
		ZombieRedEyeTyrantGait.begin_settle(zb)

static func _mark(zb: ZombieBase, cells: Array[Vector2i], pose: String) -> void:
	zb.trait_state["tyrant_cells"] = cells
	if zb.is_hidden_in_fog() or zb.get_parent() == null: return
	BossCinematicDirector.on_skill_prepare(zb, pose, null, _phase(zb))
	Sfx.play("boss_charge", 0.04, -2.0)

static func interrupt_threshold(zb: ZombieBase) -> float:
	return clampf(ZombieAffix.get_effective_max_total_hp(zb) * 0.07, 120.0, 550.0)

static func on_damage(zb: ZombieBase, amount: float) -> void:
	if not is_tyrant(zb) or not zb.is_active or zb.current_health <= 0.0 or amount <= 0.0: return
	BossPatrolInterruptHelper.on_damage_taken(zb, amount)
	var st := zb.trait_state
	if not (str(st.get("tyrant_pose", "")) in ["dual_slam", "ground_quake"]) or bool(st.get("tyrant_hit1", false)): return
	st["tyrant_interrupt_damage"] = float(st.get("tyrant_interrupt_damage", 0.0)) + amount
	if float(st["tyrant_interrupt_damage"]) >= interrupt_threshold(zb):
		st["tyrant_rage"] = 0; BossControlService.clear_phase_unstoppable(zb)
		BossCinematicDirector.on_skill_cancel(zb, true)
		_begin(zb, "stance_break", STAGGER)

static func begin_armor_break(zb: ZombieBase, suppress_pop: bool) -> bool:
	if not is_tyrant(zb): return false
	BossPatrolInterruptHelper.on_armor_broken(zb)
	var interrupted := (str(zb.trait_state.get("tyrant_pose", "")) in ["dual_slam", "ground_quake"]) and not bool(zb.trait_state.get("tyrant_hit1", false))
	zb.trait_state["tyrant_rage"] = 0
	if suppress_pop: _walk(zb); return true
	if interrupted: BossCinematicDirector.on_skill_cancel(zb, true)
	_begin(zb, "armor_break", STAGGER if interrupted else 0.8)
	return true

static func _select_special(zb: ZombieBase, target: Dictionary) -> void:
	var cell: Vector2i = target["cell"]
	var pose := "dual_slam" if (not zb.arm_dropped and float(target["dx"]) <= MELEE + 42.0) else "ground_quake"
	var cells: Array[Vector2i] = [cell]
	if pose == "ground_quake" and cell.x - 1 >= 0: cells.append(Vector2i(cell.x - 1, cell.y))
	zb.trait_state["tyrant_rage"] = 0
	_begin(zb, pose, WINDUP + RECOVER, target)
	_mark(zb, cells, pose)

static func _record_skill(zb: ZombieBase, pose: String) -> void:
	var ctrl := zb.get_node_or_null("BossFsmController") as BossFsmController
	if ctrl != null:
		ctrl.skills_cast_count += 1; ctrl._last_skill_id = pose; ctrl._last_skill_ms = BattleClock.now_ms()
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		Sfx.play("gargantuar_thump", 0.06, -1.5)
		FeedbackFX.shake_node(zb.get_parent() as Node2D, 5.2, 0.18)

static func _resolve_hit(zb: ZombieBase, pose: String, hit_idx: int) -> void:
	var grid := zb._get_grid_manager()
	if grid == null: return
	var st := zb.trait_state
	if pose == "ground_quake":
		var cells: Array = st.get("tyrant_cells", []) as Array
		for i: int in range(cells.size()):
			var qp := _cell_target(grid, cells[i] as Vector2i)
			if qp != null: qp.take_damage((210.0 if i == 0 else 130.0) * zb.custom_dmg_mult, zb)
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(-46.0, 26.0), Color(1.0, 0.44, 0.22, 0.90), 96.0, 0.30)
		return
	var v: Variant = (st.get("tyrant_target", {}) as Dictionary).get("plant")
	if not is_instance_valid(v): return
	var p := v as PlantBase
	if not p.is_active: return
	if pose == "eat":
		if not zb.is_eating: return
		zb.set_meta("_is_real_bite", true); p.take_damage(zb.zombie_data.attack_damage * zb.custom_dmg_mult * BrainTraitService.get_zombie_bite_mult(), zb)
		if is_instance_valid(zb): zb.remove_meta("_is_real_bite")
		st["tyrant_rage"] = mini(RAGE_CAP, int(st.get("tyrant_rage", 0)) + 1)
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			Sfx.play("gargantuar_thump", 0.08, -6.0)
			ZombieRedEyeTyrantGait.spawn_melee_impact_fx(zb, p.position)
		return
	p.take_damage((110.0 if hit_idx == 1 else 165.0) * zb.custom_dmg_mult, zb)
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_ring_burst(zb.get_parent(), p.position, Color(1.0, 0.48 if hit_idx == 1 else 0.30, 0.18, 0.85), 54.0 if hit_idx == 1 else 78.0, 0.24)

static func process_state(zb: ZombieBase, delta: float) -> bool:
	if not is_tyrant(zb) or not zb.is_active or zb.is_stunned: return false
	var st := zb.trait_state
	var pose := str(st.get("tyrant_pose", ""))
	if pose != "":
		var dur := float(st.get("tyrant_duration", 1.0))
		var t := float(st.get("tyrant_elapsed", 0.0)) + delta
		st["tyrant_elapsed"] = t
		if pose in ["armor_break", "stance_break"]:
			_show(zb, pose, mini(7, int(t * (10.0 if pose == "armor_break" else 11.0))))
			if t >= dur: _walk(zb)
			return true
		if pose == "eat" and not zb.is_eating: _walk(zb); return false
		if pose == "eat":
			ZombieRedEyeTyrantGait.tick_settle(zb, delta)
			if not bool(st.get("tyrant_hit1", false)) and t >= dur * 0.5:
				st["tyrant_hit1"] = true; _show(zb, pose, 5); _resolve_hit(zb, pose, 1)
			else:
				_show(zb, pose, mini(9, int(t / maxf(0.01, dur) * 10.0)))
		elif pose == "dual_slam":
			var imp1 := WINDUP * 0.72
			if not bool(st.get("tyrant_hit1", false)) and t >= imp1:
				st["tyrant_hit1"] = true; _show(zb, pose, 4); _resolve_hit(zb, pose, 1)
				_record_skill(zb, pose); BossCinematicDirector.on_skill_execute(zb, pose, null, _phase(zb))
			elif not bool(st.get("tyrant_hit2", false)) and t >= WINDUP:
				st["tyrant_hit2"] = true; _show(zb, pose, 8); _resolve_hit(zb, pose, 2); _clear_marks(zb)
			elif t < dur:
				if t < imp1: BossCinematicDirector.on_skill_prepare_progress(zb, clampf(t / maxf(0.01, imp1), 0.0, 1.0), _phase(zb))
				_show(zb, pose, mini(3, int(t / maxf(0.01, imp1) * 4.0)) if t < imp1 else (mini(7, 4 + int((t - imp1) / maxf(0.01, WINDUP - imp1) * 4.0)) if t < WINDUP else mini(11, 8 + int((t - WINDUP) / maxf(0.01, dur - WINDUP) * 4.0))))
		else:
			if not bool(st.get("tyrant_hit1", false)) and t >= WINDUP:
				st["tyrant_hit1"] = true; _show(zb, pose, 6); _resolve_hit(zb, pose, 1)
				_record_skill(zb, pose); BossCinematicDirector.on_skill_execute(zb, pose, null, _phase(zb)); _clear_marks(zb)
			elif t < dur:
				if t < WINDUP: BossCinematicDirector.on_skill_prepare_progress(zb, clampf(t / maxf(0.01, WINDUP), 0.0, 1.0), _phase(zb))
				_show(zb, pose, mini(5, int(t / maxf(0.01, WINDUP) * 6.0)) if t < WINDUP else mini(11, 6 + int((t - WINDUP) / maxf(0.01, dur - WINDUP) * 6.0)))
		if t >= dur: _walk(zb)
		return true
	var in_grace: bool = BossPatrolHelper.consume_grace_timer(zb, delta)
	var target := nearest(zb)
	if not target.is_empty():
		var dx := float(target["dx"])
		if not in_grace and int(st.get("tyrant_rage", 0)) >= RAGE_CAP and dx <= GridManager.CELL_SIZE.x + MELEE:
			_select_special(zb, target); return true
		if dx <= MELEE:
			_begin(zb, "eat", zb.zombie_data.attack_cooldown * (1.0 if armored(zb) else 0.78) / maxf(0.1, IZombiePotionCombat.bite_speed(zb)), target)
			return true
	_walk(zb, delta)
	return false

static func _drop_remaining_armor(zb: ZombieBase) -> void:
	for part: Dictionary in [{"id": "helmet_broken", "offset": Vector2(-6.0, -72.0), "travel": Vector2(-42.0, -24.0)}, {"id": "shoulder_broken", "offset": Vector2(18.0, -40.0), "travel": Vector2(48.0, -18.0)}]:
		var tex := ZombieDamageVisuals.get_part_texture("red_eye_tyrant_" + str(part["id"]))
		if tex == null: continue
		var node := Sprite2D.new()
		node.texture = tex; node.scale = Vector2(0.45, 0.45) * zb.scale; node.z_index = 6
		node.position = zb.position + (part["offset"] as Vector2) * zb.scale
		zb.get_parent().add_child(node)
		var mid := node.position + (part["travel"] as Vector2) * zb.scale
		var tw := node.create_tween()
		tw.tween_property(node, "position", mid, 0.22)
		tw.tween_property(node, "position", Vector2(mid.x, zb.position.y + 34.0 * zb.scale.y), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.12); tw.tween_property(node, "modulate:a", 0.0, 0.3); tw.tween_callback(node.queue_free)

static func spawn_death(zb: ZombieBase) -> bool:
	if not is_tyrant(zb) or zb.get_parent() == null: return false
	var df := ZombieVisualAssets.get_death_frames(ID)
	if not df.has_animation("die"): return false
	if not zb.arm_dropped:
		zb.arm_dropped = true; ZombieDeathFX.spawn_arm_drop(zb.get_parent(), zb.position, zb._get_base_tint(), ID, zb.scale)
	if armored(zb) or (str(zb.trait_state.get("tyrant_pose", "")) == "armor_break" and float(zb.trait_state.get("tyrant_elapsed", 0.0)) < 0.2):
		_drop_remaining_armor(zb)
	var sp := AnimatedSprite2D.new()
	sp.name = "RedEyeTyrantDeath"; sp.sprite_frames = df; sp.z_index = 4; sp.modulate = zb._get_base_tint()
	sp.scale = (ZombieVisualAssets.get_sprite_layout(ID).get("scale", Vector2(0.78, 0.78)) as Vector2) * zb.scale
	sp.flip_h = zb.anim_sprite.flip_h if zb.anim_sprite != null else false
	var pos := zb._base_sprite_pos
	if sp.flip_h: pos.x = -pos.x
	sp.position = zb.position + pos * zb.scale
	zb.get_parent().add_child(sp)
	sp.animation_finished.connect(func() -> void:
		if is_instance_valid(sp):
			var tw := sp.create_tween()
			tw.tween_interval(0.3); tw.tween_property(sp, "modulate:a", 0.0, 0.35); tw.tween_callback(sp.queue_free)
	)
	sp.play("die")
	if zb._last_damage_type == "ice": FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.5, 0.92, 1.0, 0.92), 54.0, 0.32)
	return true
