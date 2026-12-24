extends RefCounted
class_name ZombieMarshalVisuals

## Baked visuals for the boss only; ordinary baiguling_banner keeps its own atlas.
const ID := "baiguling_marshal"
const SKILLS := ["bone_barricade", "bone_shatter", "bone_salvage"]
const CAST_FRAME := 3
const LAST_FRAME := 7


static func is_marshal(zb: ZombieBase) -> bool:
	return zb != null and zb.is_boss and zb.zombie_data != null and zb.zombie_data.zombie_id == "baiguling_banner"


static func asset_id(zb: ZombieBase) -> String:
	if EarlyBossCombat.is_sample(zb): return str(EarlyBossCatalog.config(zb.zombie_data.zombie_id).get("art","basic"))
	return ID if is_marshal(zb) else (zb.zombie_data.zombie_id if zb != null and zb.zombie_data != null else "basic")


static func damage_max_hp(zb: ZombieBase) -> float:
	return ZombieAffix.get_effective_max_hp(zb) if is_marshal(zb) or zb.zombie_data.zombie_id == "baiguling_lord" else (zb.zombie_data.max_health * zb.custom_hp_mult)


static func has_pose(zb: ZombieBase) -> bool:
	return is_marshal(zb) and zb.trait_state.has("marshal_pose")


static func prepare(zb: ZombieBase, sid: String) -> void:
	if is_marshal(zb) and zb.is_active and sid in SKILLS:
		zb.trait_state["marshal_pose"] = sid
		_show(zb, 0)


static func prepare_progress(zb: ZombieBase, progress: float) -> void:
	if has_pose(zb):
		_show(zb, mini(CAST_FRAME - 1, int(clampf(progress, 0.0, 1.0) * CAST_FRAME)))


static func impact(zb: ZombieBase, sid: String) -> void:
	if is_marshal(zb) and zb.is_active and sid in SKILLS:
		zb.trait_state["marshal_pose"] = sid
		_show(zb, CAST_FRAME)


static func recover_progress(zb: ZombieBase, progress: float) -> void:
	if has_pose(zb):
		_show(zb, CAST_FRAME + int(clampf(progress, 0.0, 1.0) * (LAST_FRAME - CAST_FRAME)))


static func finish(zb: ZombieBase) -> void:
	if not has_pose(zb):
		return
	zb.trait_state.erase("marshal_pose")
	zb.trait_state.erase("marshal_frame")
	if zb.is_active and zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null:
		var normal := ZombieTraits.get_eat_anim(zb) if zb.is_eating else ZombieTraits.get_walk_anim(zb)
		var anim := ZombieDamageVisuals.get_anim_name(zb, normal)
		if zb.anim_sprite.sprite_frames.has_animation(anim):
			zb.anim_sprite.play(anim)


static func sync_damage_pose(zb: ZombieBase) -> bool:
	if not has_pose(zb):
		return false
	_show(zb, int(zb.trait_state.get("marshal_frame", 0)))
	return true


static func ensure_armless_death(zb: ZombieBase) -> void:
	if not is_marshal(zb) or zb.arm_dropped or zb._last_damage_type == "burn":
		return
	zb.arm_dropped = true
	if not zb.is_hidden_in_fog():
		ZombieDeathFX.spawn_arm_drop(zb.get_parent(), zb.position, zb._get_base_tint(), ID, zb.scale)


static func _show(zb: ZombieBase, frame: int) -> void:
	var sp := zb.anim_sprite
	if not zb.is_active or sp == null or sp.sprite_frames == null:
		return
	var anim := ZombieDamageVisuals.get_anim_name(zb, str(zb.trait_state["marshal_pose"]))
	if not sp.sprite_frames.has_animation(anim):
		return
	if sp.animation != anim:
		sp.animation = anim
	sp.pause()
	sp.set_frame_and_progress(clampi(frame, 0, sp.sprite_frames.get_frame_count(anim) - 1), 0.0)
	zb.trait_state["marshal_frame"] = frame
