extends RefCounted
class_name ZombieCanalHarpooner

## Canal T2: telegraphed, single-target reach attack. No projectile or backline piercing.
const MIN_REACH := 52.0
const MAX_REACH := 132.0
const COOLDOWN := 2.8
const WINDUP := 0.35
const RECOVERY := 0.40
const DAMAGE := 90.0
const CAST_ANIM := "harpoon_thrust"


static func on_spawn(zb: ZombieBase) -> void:
	zb.trait_state["harpoon_cd"] = 1.2
	zb.trait_state["harpoon_elapsed"] = -1.0


static func process_state(zb: ZombieBase, delta: float) -> bool:
	if not zb.is_active or zb.is_stunned:
		return false
	var st := zb.trait_state
	var elapsed := float(st.get("harpoon_elapsed", -1.0))
	if zb.is_eating:
		return false
	st["harpoon_cd"] = maxf(0.0, float(st.get("harpoon_cd", 1.2)) - delta)
	if elapsed >= 0.0:
		var next := elapsed + delta
		st["harpoon_elapsed"] = next
		if elapsed < WINDUP and next >= WINDUP:
			# Recheck actual lane and outermost protecting plant at the moment of impact.
			var target := find_target(zb)
			if target != null:
				ZombieAttackFX.spawn_harpoon_thrust(zb, target)
				if not zb.is_hidden_in_fog() and zb.get_parent() != null:
					FeedbackFX.spawn_floating_text(zb.get_parent(), target.position + Vector2(0, -44), "鱼叉突刺!", Color(0.62, 0.94, 0.96), 15)
				target.take_damage(DAMAGE * zb.custom_dmg_mult, zb)
		if next >= WINDUP + RECOVERY:
			st["harpoon_elapsed"] = -1.0
			if zb.anim_sprite != null:
				zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, ZombieTraits.get_walk_anim(zb)))
			return true
		_pose(zb, next)
		return true
	if float(st["harpoon_cd"]) > 0.0:
		return false
	if find_target(zb) == null:
		st["harpoon_cd"] = 0.5
		return false
	st["harpoon_cd"] = COOLDOWN
	st["harpoon_elapsed"] = 0.0
	_pose(zb, 0.0)
	return true


static func find_target(zb: ZombieBase) -> PlantBase:
	var grid := zb._get_grid_manager()
	if grid == null or zb.row < 0 or zb.row >= GridManager.ROWS:
		return null
	var nearest: PlantBase = null
	var nearest_dx := INF
	for col in range(GridManager.COLS):
		var p := grid.get_bite_target_at(zb.row, col) as PlantBase
		if p == null or not is_instance_valid(p) or not p.is_active:
			continue
		if p.plant_data != null and p.plant_data.plant_type == "trap":
			continue
		var dx := zb.position.x - p.position.x
		if dx >= 0.0 and dx < nearest_dx:
			nearest_dx = dx
			nearest = p
	# A close blocker cannot be bypassed merely because it is inside the minimum reach.
	return nearest if nearest_dx >= MIN_REACH and nearest_dx <= MAX_REACH else null


static func sync_pose(zb: ZombieBase) -> void:
	var elapsed := float(zb.trait_state.get("harpoon_elapsed", -1.0))
	if elapsed >= 0.0: _pose(zb, elapsed)


static func _pose(zb: ZombieBase, elapsed: float) -> void:
	var sp := zb.anim_sprite
	var anim := ZombieDamageVisuals.get_anim_name(zb, CAST_ANIM)
	if sp == null or sp.sprite_frames == null or not sp.sprite_frames.has_animation(anim):
		return
	if sp.animation != anim:
		sp.play(anim)
	sp.pause()
	# Frames 0–2 draw the spear back; 3–7 extend and recover.
	var frame := mini(2, int(elapsed / WINDUP * 3.0)) if elapsed < WINDUP else mini(7, 3 + int((elapsed - WINDUP) / RECOVERY * 5.0))
	sp.set_frame_and_progress(frame, 0.0)
