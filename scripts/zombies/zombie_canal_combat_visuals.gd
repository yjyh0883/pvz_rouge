extends RefCounted
class_name ZombieCanalCombatVisuals

## The approved atlas drives contact pose at the original damage tick.
## Anchor smash is a visual variation of the third strike, not bonus damage.
const BAKED_IDS := ["canal_diver", "canal_harpooner", "canal_lifeguard", "canal_netter", "canal_sailor"]
const CONTACT_IDS := ["canal_diver", "canal_sailor"]
const BREAK_DURATION := 0.8
const BREAK_IMPACT := 0.4
const DIVE_TRANSITION := 8.0 / 12.0


static func _id(zb: ZombieBase) -> String:
	return zb.zombie_data.zombie_id if zb != null and zb.zombie_data != null else ""


static func _has_original_armor(zb: ZombieBase) -> bool:
	return not zb.armor_broken and not bool(zb.trait_state.get("helmet_lost", false)) and zb.current_armor_health > 0.0


static func is_armored_melee_strike(zb: Node) -> bool:
	return (zb is ZombieBase) and (_id(zb as ZombieBase) in CONTACT_IDS) and _has_original_armor(zb as ZombieBase)


static func melee_sfx(zb: ZombieBase) -> String:
	if _has_original_armor(zb):
		match _id(zb):
			"canal_diver": return "hit_metal"
			"canal_sailor": return "gargantuar_thump"
	return "zombie_chomp"


static func begin_contact(zb: ZombieBase) -> void:
	if _id(zb) in CONTACT_IDS:
		zb.trait_state["canal_contact_count"] = 0
		zb.trait_state.erase("canal_contact_prev")
		zb.trait_state["canal_dive_phase"] = ""
		zb.trait_state["canal_dive_t"] = 0.0


static func _contact_base(zb: ZombieBase) -> String:
	if _id(zb) == "canal_sailor" and _has_original_armor(zb) and int(zb.trait_state.get("canal_contact_count", 0)) % 3 == 2:
		return "anchor_smash"
	return ZombieTraits.get_eat_anim(zb)


static func _impact_frame(zb: ZombieBase, base: String, frames: int) -> int:
	return mini(frames - 1, 6 if _id(zb) == "canal_diver" else 4)


static func sync_contact_pose(zb: ZombieBase) -> void:
	if not (_id(zb) in CONTACT_IDS) or not zb.is_eating or not zb.is_active:
		return
	if float(zb.trait_state.get("canal_anchor_break_t", -1.0)) >= 0.0:
		return
	var sp := zb.anim_sprite
	if sp == null or sp.sprite_frames == null:
		return
	var base := _contact_base(zb)
	var cd := maxf(0.001, ZombieTraits.get_bite_cooldown(zb))
	var progress := clampf(1.0 - zb.attack_timer / cd, 0.0, 1.0)
	var prev := str(zb.trait_state.get("canal_contact_prev", ""))
	# Preserve the previous strike recovery only while it still matches the armor state.
	var has_prev := prev != "" and (prev.ends_with("_alt") == base.ends_with("_alt"))
	var recovery := has_prev and progress < 0.30 and zb.attack_timer > 0.0
	var showing := prev if recovery else base
	var anim := ZombieDamageVisuals.get_anim_name(zb, showing)
	if not sp.sprite_frames.has_animation(anim):
		return
	var count := sp.sprite_frames.get_frame_count(anim)
	var hit := _impact_frame(zb, showing, count)
	var f := hit
	if recovery:
		f = mini(count - 1, hit + 1 + int(progress / 0.30 * float(maxi(1, count - hit - 1))))
	elif zb.attack_timer > 0.0:
		var wind := (progress - 0.30) / 0.70 if has_prev else progress
		f = clampi(int(wind * float(hit)), 0, maxi(0, hit - 1))
	_pose(zb, anim, f)


static func on_melee_hit(zb: ZombieBase, target: Node) -> bool:
	if not (_id(zb) in CONTACT_IDS):
		return false
	zb.trait_state["canal_contact_prev"] = _contact_base(zb)
	zb.trait_state["canal_contact_count"] = int(zb.trait_state.get("canal_contact_count", 0)) + 1
	if not _has_original_armor(zb):
		return false
	var parent := zb.get_parent()
	if parent != null and not zb.is_hidden_in_fog():
		var dest := (target as Node2D).position if is_instance_valid(target) and target is Node2D else zb.position + Vector2(-35.0, 0.0)
		var col := Color(1.0, 0.78, 0.35, 0.95)
		FeedbackFX.spawn_hit_spark(parent, dest + Vector2(0.0, -16.0), col)
		FeedbackFX.spawn_ring_burst(parent, dest + Vector2(0.0, -16.0), col, 32.0, 0.20)
	return true


static func begin_armor_break(zb: ZombieBase, suppress_pop: bool) -> bool:
	if _id(zb) != "canal_sailor":
		return false
	zb.trait_state["canal_anchor_break_t"] = 0.0
	zb.trait_state["canal_anchor_pop"] = not suppress_pop
	_pose(zb, ZombieDamageVisuals.get_anim_name(zb, "anchor_break"), 0)
	return true


static func tick_anchor_break(zb: ZombieBase, delta: float) -> bool:
	var elapsed := float(zb.trait_state.get("canal_anchor_break_t", -1.0))
	if elapsed < 0.0:
		return false
	var next := elapsed + delta
	zb.trait_state["canal_anchor_break_t"] = next
	if elapsed < BREAK_IMPACT and next >= BREAK_IMPACT and bool(zb.trait_state.get("canal_anchor_pop", false)):
		zb.trait_state["canal_anchor_pop"] = false
		if not zb.is_hidden_in_fog():
			ZombieDeathFX.spawn_armor_pop(zb.get_parent(), zb.position, "canal_sailor", zb._get_base_tint(), zb.scale)
	if next >= BREAK_DURATION:
		zb.trait_state["canal_anchor_break_t"] = -1.0
		zb.trait_state.erase("canal_contact_prev")
		if zb.anim_sprite != null:
			var base := ZombieTraits.get_eat_anim(zb) if zb.is_eating else ZombieTraits.get_walk_anim(zb)
			zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, base))
		return true
	_pose(zb, ZombieDamageVisuals.get_anim_name(zb, "anchor_break"), mini(7, int(next * 10.0)))
	return true


static func process_diver(zb: ZombieBase, delta: float) -> void:
	if zb.is_eating:
		return
	var grid := zb._get_grid_manager()
	if grid == null:
		return
	var col := int(floor((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x))
	var on_water := (col >= 0 and col < GridManager.COLS) and grid.get_terrain_at(zb.row, col) == TerrainRule.TerrainType.WATER
	var near := false
	for i in range(GridManager.COLS):
		var p := grid.get_bite_target_at(zb.row, i) as PlantBase
		if p != null and is_instance_valid(p) and p.is_active and (p.plant_data == null or p.plant_data.plant_type != "trap"):
			var dx := zb.position.x - p.position.x
			if dx >= 0.0 and dx <= 80.0:
				near = true
				break
	var wants_dive := on_water and not near
	var st := zb.trait_state
	var phase := str(st.get("canal_dive_phase", ""))
	var t := float(st.get("canal_dive_t", 0.0))
	if wants_dive and (phase == "" or phase == "dive_exit"):
		phase = "dive_enter"; t = 0.0
	elif not wants_dive and phase in ["dive_enter", "dive_loop"]:
		phase = "dive_exit"; t = 0.0
	elif phase != "":
		t += delta
		if phase == "dive_enter" and t >= DIVE_TRANSITION:
			phase = "dive_loop"; t = 0.0
		elif phase == "dive_exit" and t >= DIVE_TRANSITION:
			phase = ""; t = 0.0
			if zb.anim_sprite != null:
				zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, ZombieTraits.get_walk_anim(zb)))
		elif phase == "dive_loop":
			t = fmod(t, 0.8)
	st["canal_dive_phase"] = phase; st["canal_dive_t"] = t
	sync_diver_pose(zb)


static func sync_diver_pose(zb: ZombieBase) -> void:
	var phase := str(zb.trait_state.get("canal_dive_phase", ""))
	if phase == "" or zb.is_eating:
		return
	var t := float(zb.trait_state.get("canal_dive_t", 0.0))
	var base := phase + ("_alt" if not _has_original_armor(zb) else "")
	var anim := ZombieDamageVisuals.get_anim_name(zb, base)
	_pose(zb, anim, mini(7, int(t * (10.0 if phase == "dive_loop" else 12.0))))


static func sync_after_damage(zb: ZombieBase) -> void:
	if _id(zb) == "canal_diver":
		sync_diver_pose(zb)
	elif _id(zb) == "canal_sailor":
		var elapsed := float(zb.trait_state.get("canal_anchor_break_t", -1.0))
		if elapsed >= 0.0:
			_pose(zb, ZombieDamageVisuals.get_anim_name(zb, "anchor_break"), mini(7, int(elapsed * 10.0)))


static func is_baked_transient(anim: String) -> bool:
	return anim.begins_with("dive_") or anim.begins_with("anchor_") or anim.begins_with("harpoon_thrust") or anim.begins_with("whistle")


static func _pose(zb: ZombieBase, name: String, frame: int) -> void:
	var sp := zb.anim_sprite
	if sp == null or sp.sprite_frames == null or not sp.sprite_frames.has_animation(name):
		return
	if sp.animation != name:
		sp.play(name)
	sp.pause()
	sp.set_frame_and_progress(clampi(frame, 0, sp.sprite_frames.get_frame_count(name) - 1), 0.0)
