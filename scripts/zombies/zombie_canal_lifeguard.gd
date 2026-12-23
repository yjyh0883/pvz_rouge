extends RefCounted
class_name ZombieCanalLifeguard

## Canal support: raise whistle, rally once at the audible frame, recover.
const COOLDOWN := 8.0
const CAST_DURATION := 0.8
const IMPACT := 0.3
const RADIUS := 240.0
const BUFF_DURATION := 3.0
const BUFF_MULT := 1.22


static func on_spawn(zb: ZombieBase) -> void:
	zb.trait_state["whistle_cd"] = 2.0
	zb.trait_state["whistle_elapsed"] = -1.0


static func process_state(zb: ZombieBase, delta: float) -> bool:
	if not zb.is_active or zb.is_stunned:
		return false
	var st := zb.trait_state
	var elapsed := float(st.get("whistle_elapsed", -1.0))
	if zb.is_eating or zb.position.x > 1240.0:
		return false
	st["whistle_cd"] = maxf(0.0, float(st.get("whistle_cd", 2.0)) - delta)
	if elapsed >= 0.0:
		var next := elapsed + delta
		st["whistle_elapsed"] = next
		if elapsed < IMPACT and next >= IMPACT:
			_rally(zb)
		if next >= CAST_DURATION:
			st["whistle_elapsed"] = -1.0
			if zb.anim_sprite != null:
				zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, ZombieTraits.get_walk_anim(zb)))
			return true
		sync_pose(zb)
		return true
	if float(st["whistle_cd"]) > 0.0:
		return false
	if _allies(zb).is_empty():
		st["whistle_cd"] = 1.2
		return false
	st["whistle_cd"] = COOLDOWN
	st["whistle_elapsed"] = 0.0
	sync_pose(zb)
	return true


static func _allies(zb: ZombieBase) -> Array[ZombieBase]:
	var allies: Array[ZombieBase] = []
	var tree := zb.get_tree()
	if tree == null:
		return allies
	for v in ZombieSpatialCache.get_near_rows(tree, zb.row, 1):
		var other := v as ZombieBase
		if other != null and is_instance_valid(other) and other != zb and other.is_active and other.zombie_data != null and absi(other.row - zb.row) <= 1 and absf(other.position.x - zb.position.x) <= RADIUS:
			allies.append(other)
	return allies


static func _rally(zb: ZombieBase) -> void:
	for other in _allies(zb):
		other.speed_factors.set_factor("whistle_rally", BUFF_MULT)
		other._sync_anim_speed()
		other.trait_state["whistle_buff_t"] = BUFF_DURATION
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		Sfx.play("lifeguard_whistle", 0.12, -4.0)
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -18), Color(1.0, 0.72, 0.30, 0.88), 88.0, 0.36)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -62), "集合哨!", Color(1.0, 0.86, 0.42), 16)


static func sync_pose(zb: ZombieBase) -> void:
	var elapsed := float(zb.trait_state.get("whistle_elapsed", -1.0))
	var sp := zb.anim_sprite
	if elapsed < 0.0 or sp == null or sp.sprite_frames == null:
		return
	var base := "whistle_alt" if zb.armor_broken else "whistle"
	var anim := ZombieDamageVisuals.get_anim_name(zb, base)
	if not sp.sprite_frames.has_animation(anim):
		return
	if sp.animation != anim:
		sp.play(anim)
	sp.pause()
	sp.set_frame_and_progress(mini(sp.sprite_frames.get_frame_count(anim) - 1, int(elapsed * 10.0)), 0.0)
