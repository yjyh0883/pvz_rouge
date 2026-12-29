extends RefCounted
class_name ZombieQueenVisuals

## V4 baked left-arm damage, contact, and boss-cast poses.
## Gameplay cooldowns, target selection and damage remain in their original handlers.
const ID := "pansidong_queen"
const SKILLS := ["silk_bind_matrix", "summon_squad", "elemental_barrage"]
const CAST_FRAME := 5
const MELEE_FRAME := 6


static func is_queen(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and zb.zombie_data.zombie_id == ID


static func has_pose(zb: ZombieBase) -> bool:
	return is_queen(zb) and str(zb.trait_state.get("queen_pose", "")) != ""


static func _show(zb: ZombieBase, base: String, frame: int) -> void:
	if not is_queen(zb) or zb.anim_sprite == null or zb.anim_sprite.sprite_frames == null:
		return
	var sp := zb.anim_sprite
	var anim := ZombieDamageVisuals.get_anim_name(zb, base)
	if not sp.sprite_frames.has_animation(anim):
		return
	if sp.animation != anim:
		sp.play(anim)
	sp.set_frame_and_progress(clampi(frame, 0, sp.sprite_frames.get_frame_count(anim) - 1), 0.0)
	sp.pause()
	zb.trait_state["queen_frame"] = frame


static func _normal(zb: ZombieBase) -> void:
	if not is_queen(zb) or not zb.is_active or zb.anim_sprite == null:
		return
	var anim := ZombieDamageVisuals.get_anim_name(zb, "eat" if zb.is_eating else "walk")
	if zb.anim_sprite.sprite_frames.has_animation(anim):
		zb.anim_sprite.play(anim)
	zb._sync_anim_speed()


static func prepare(zb: ZombieBase, sid: String) -> void:
	if not is_queen(zb) or not zb.is_active or sid not in SKILLS:
		return
	zb.trait_state["queen_pose"] = sid
	zb.trait_state["queen_fsm_cast"] = true
	zb.trait_state["queen_visual_t"] = 0.0
	_show(zb, sid, 0)


static func prepare_progress(zb: ZombieBase, progress: float) -> void:
	if not has_pose(zb) or not bool(zb.trait_state.get("queen_fsm_cast", false)):
		return
	_show(zb, str(zb.trait_state["queen_pose"]), mini(CAST_FRAME - 1, int(clampf(progress, 0.0, 1.0) * CAST_FRAME)))


static func impact(zb: ZombieBase, sid: String) -> void:
	if not is_queen(zb) or not zb.is_active or sid not in SKILLS:
		return
	if bool(zb.trait_state.get("queen_fsm_cast", false)):
		# Do not interrupt a different FSM cast with a concurrent trait proc.
		if str(zb.trait_state.get("queen_pose", "")) == sid:
			_show(zb, sid, CAST_FRAME)
		return
	zb.trait_state["queen_pose"] = sid
	zb.trait_state["queen_visual_t"] = 7.0 / 12.0
	_show(zb, sid, CAST_FRAME)


static func recover_progress(zb: ZombieBase, progress: float) -> void:
	if not has_pose(zb) or not bool(zb.trait_state.get("queen_fsm_cast", false)):
		return
	_show(zb, str(zb.trait_state["queen_pose"]), CAST_FRAME + mini(6, int(clampf(progress, 0.0, 1.0) * 7.0)))


static func finish(zb: ZombieBase) -> void:
	if not is_queen(zb):
		return
	zb.trait_state.erase("queen_pose")
	zb.trait_state.erase("queen_fsm_cast")
	zb.trait_state.erase("queen_visual_t")
	zb.trait_state.erase("queen_frame")
	_normal(zb)


static func sync_damage_pose(zb: ZombieBase) -> bool:
	if not has_pose(zb):
		return false
	_show(zb, str(zb.trait_state["queen_pose"]), int(zb.trait_state.get("queen_frame", 0)))
	return true


static func on_damage(zb: ZombieBase) -> void:
	if not is_queen(zb) or not zb.is_active or zb.current_health <= 0.0 or zb.is_eating or has_pose(zb):
		return
	zb.trait_state["queen_pose"] = "hit"
	zb.trait_state["queen_visual_t"] = 8.0 / 12.0
	_show(zb, "hit", 0)


static func tick(zb: ZombieBase, delta: float) -> bool:
	if not is_queen(zb):
		return false
	if zb.anim_sprite == null:
		return true
	if BossPatrolHelper.is_visual_controlled(zb):
		return true
	# Already foot-locked in the atlas, no extra procedural leaning, skew or hop.
	ZombieMechanicAnimHelper.reset_pose(zb)
	if zb.anim_sprite.flip_h:
		zb.anim_sprite.position.x = -zb._base_sprite_pos.x
	if has_pose(zb):
		if bool(zb.trait_state.get("queen_fsm_cast", false)):
			sync_damage_pose(zb)
		else:
			var t := maxf(0.0, float(zb.trait_state.get("queen_visual_t", 0.0)) - delta)
			zb.trait_state["queen_visual_t"] = t
			if t <= 0.0:
				finish(zb)
			else:
				var base := str(zb.trait_state["queen_pose"])
				_show(zb, base, 8 - int(ceil(t * 12.0)) if base == "hit" else 12 - int(ceil(t * 12.0)))
	elif not zb.is_eating:
		var sp := zb.anim_sprite
		var anim := ZombieDamageVisuals.get_anim_name(zb, "walk")
		if sp.animation != anim or not sp.is_playing():
			sp.play(anim)
		var eff := zb.speed * zb.speed_factors.get_product()
		sp.speed_scale = clampf(eff / maxf(1.0, zb.zombie_data.speed), 0.0, 3.0)
	return true


static func sync_melee(zb: ZombieBase) -> void:
	if not is_queen(zb) or not zb.is_eating or has_pose(zb):
		return
	var cd := maxf(0.001, ZombieTraits.get_bite_cooldown(zb))
	var progress := clampf(1.0 - zb.attack_timer / cd, 0.0, 1.0)
	var f := MELEE_FRAME if zb.attack_timer <= 0.0 else mini(MELEE_FRAME - 1, int(progress * MELEE_FRAME))
	if bool(zb.trait_state.get("queen_melee_hit", false)) and progress < 0.35 and zb.attack_timer > 0.0:
		f = mini(11, MELEE_FRAME + 1 + int(progress / 0.35 * 5.0))
	if zb.attack_timer <= 0.0:
		zb.trait_state["queen_melee_hit"] = true
	_show(zb, "eat", f)


static func ensure_armless_death(zb: ZombieBase) -> void:
	if not is_queen(zb) or zb.arm_dropped or zb._last_damage_type == "burn":
		return
	zb.arm_dropped = true
	if not zb.is_hidden_in_fog():
		ZombieDeathFX.spawn_arm_drop(zb.get_parent(), zb.position, zb._get_base_tint(), ID, zb.scale)


static func spawn_grave_visual(parent: Node, target_pos: Vector2, col: Color) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	# Cosmetic only; the skill executor owns the original instant hit.
	var rock := Polygon2D.new()
	rock.polygon = PackedVector2Array([Vector2(-14,-4), Vector2(-9,-14), Vector2(8,-16), Vector2(16,-3), Vector2(7,13), Vector2(-7,10)])
	rock.color = Color(0.45, 0.27, 0.66, 1.0)
	rock.position = target_pos + Vector2(0,-155)
	rock.z_index = 12
	parent.add_child(rock)
	var tw := rock.create_tween()
	tw.tween_property(rock, "position", target_pos + Vector2(0,-12), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(rock):
			FeedbackFX.spawn_ring_burst(parent, target_pos, col, 64.0, 0.24)
			rock.queue_free()
	)
