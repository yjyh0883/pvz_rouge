extends RefCounted
class_name ZombieLongneck

## The head attacks at a one-cell gap, or bites a tall intervening plant first.
## The body never tunnels through an occupied low-plant cell.
const ID := "baiguling_skull"
const TALL_IDS := ["tall_nut", "giant_wallnut"]
const CLOSE_REACH := 132.0
const BODY_CONTACT := 52.0
const IMPACT := 0.55
const BREAK_TIME := 8.0 / 12.0


static func is_longneck(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and zb.zombie_data.zombie_id == ID


static func armor_stage(zb: ZombieBase) -> int:
	if zb.armor_broken or zb.current_armor_health <= 0.0: return 3
	var ratio := zb.current_armor_health / maxf(1.0, zb.zombie_data.armor_health * zb.custom_hp_mult)
	return 2 if ratio < 0.33 else (1 if ratio < 0.66 else 0)


static func anim_name(zb: ZombieBase, base: String) -> String:
	var root := base
	for suffix in ["_armless", "_dmg1", "_dmg2", "_alt"]:
		if root.ends_with(suffix): root = root.trim_suffix(suffix)
	if root == "eat" and str(zb.trait_state.get("neck_kind", "")) == "near":
		root = "eat_near"
	var state_suffix: String = ["", "_dmg1", "_dmg2", "_alt"][armor_stage(zb)] if root != "helmet_break" else ""
	return root + state_suffix + ("_armless" if zb.arm_dropped else "")


static func _active(p: PlantBase) -> bool:
	return p != null and is_instance_valid(p) and p.is_active and p.plant_data != null and p.plant_data.plant_type != "trap"


static func _tall(p: PlantBase) -> bool:
	return _active(p) and p.plant_data.plant_id in TALL_IDS


static func _target(grid: GridManager, r: int, c: int) -> PlantBase:
	if r < 0 or r >= GridManager.ROWS or c < 0 or c >= GridManager.COLS: return null
	var p := grid.get_bite_target_at(r,c) as PlantBase
	return p if _active(p) else null


static func _high_cell(grid: GridManager, r: int, c: int) -> bool:
	var cell := grid.get_cell(r,c)
	if cell == null: return false
	# A tall main plant remains a high obstacle even if protected by a pumpkin.
	return _tall(cell.current_plant as PlantBase) or _tall(_target(grid,r,c))


static func _body_col(zb: ZombieBase) -> int:
	return floori((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x)


static func choose_target(zb: ZombieBase) -> Dictionary:
	var grid := zb._get_grid_manager()
	if grid == null or zb.row < 0 or zb.row >= GridManager.ROWS: return {}
	var col := _body_col(zb)
	if col < 0 or col > GridManager.COLS: return {}
	# Any tall object in the immediate/intermediate tile intercepts the long bite.
	for c in [col, col-1]:
		var p := _target(grid,zb.row,c)
		if p == null or not _high_cell(grid,zb.row,c): continue
		var dx := zb.position.x-grid.grid_to_world(zb.row,c).x
		if dx < -12.0: continue
		if dx <= CLOSE_REACH or MultiCellHelper.is_in_bite_range(zb.position,p,BODY_CONTACT):
			return {"target":p,"kind":"near","col":c}
		# Too far to bite the intervening tall plant yet: advance, do not hit behind it.
		return {}
	var far := _target(grid,zb.row,col-2)
	if far != null:
		return {"target":far,"kind":"far","col":col-2}
	return {}


static func _body_blocked(zb: ZombieBase) -> bool:
	var grid := zb._get_grid_manager()
	if grid == null: return false
	var col := _body_col(zb)
	for c in [col,col-1]:
		var p := _target(grid,zb.row,c)
		if p == null: continue
		var dx := zb.position.x-grid.grid_to_world(zb.row,c).x
		if dx >= -12.0 and MultiCellHelper.is_in_bite_range(zb.position,p,BODY_CONTACT): return true
	return false


static func _show(zb: ZombieBase, root: String, frame: int) -> void:
	var sp := zb.anim_sprite
	var name := anim_name(zb,root)
	if sp == null or sp.sprite_frames == null or not sp.sprite_frames.has_animation(name): return
	if sp.animation != name: sp.play(name)
	sp.pause()
	sp.set_frame_and_progress(clampi(frame,0,sp.sprite_frames.get_frame_count(name)-1),0.0)
	zb.trait_state["neck_pose"] = root
	zb.trait_state["neck_frame"] = frame


static func _walk(zb: ZombieBase, blocked: bool = false) -> void:
	var sp := zb.anim_sprite
	if sp == null or sp.sprite_frames == null: return
	var name := anim_name(zb,"walk")
	if not sp.sprite_frames.has_animation(name): return
	if blocked:
		_show(zb,"walk",0)
	else:
		zb.trait_state.erase("neck_pose")
		if sp.animation != name or not sp.is_playing(): sp.play(name)
		zb._sync_anim_speed()


static func _end_attack(zb: ZombieBase) -> void:
	zb.trait_state.erase("neck_attack")
	zb.trait_state.erase("neck_kind")
	zb.trait_state.erase("neck_elapsed")
	zb.trait_state.erase("neck_pose")
	zb.is_eating = false
	zb.current_target = null


static func begin_helmet_break(zb: ZombieBase, suppress_pop: bool) -> bool:
	if not is_longneck(zb): return false
	if suppress_pop: return true
	_end_attack(zb)
	zb.trait_state["neck_break_elapsed"] = 0.0
	_show(zb,"helmet_break",0)
	return true


static func sync_damage(zb: ZombieBase) -> bool:
	if not is_longneck(zb): return false
	if zb.trait_state.has("neck_pose"):
		_show(zb,str(zb.trait_state["neck_pose"]),int(zb.trait_state.get("neck_frame",0)))
		return true
	return false


static func _start(zb: ZombieBase, choice: Dictionary) -> void:
	var p := choice["target"] as PlantBase
	zb.trait_state["neck_attack"] = choice
	zb.trait_state["neck_kind"] = choice["kind"]
	zb.trait_state["neck_elapsed"] = 0.0
	zb.trait_state["neck_duration"] = maxf(.1,ZombieTraits.get_bite_cooldown(zb))
	zb.current_target = p
	zb.is_eating = true
	zb.attack_timer = float(zb.trait_state["neck_duration"])
	IZombiePotionCombat.reveal(zb)
	_show(zb,"eat",0)


static func _hit(zb: ZombieBase, choice: Dictionary) -> bool:
	var raw: Variant = choice.get("target")
	if not is_instance_valid(raw): return false
	var target := raw as PlantBase
	if not _active(target): return false
	# Revalidate the exact same target and gap at impact; a glove, new tall nut,
	# destroyed target or lane change cancels this hit. No instant retarget.
	var now := choose_target(zb)
	if now.is_empty() or now.get("target") != target or now.get("kind") != choice.get("kind") or now.get("col") != choice.get("col"):
		return false
	Sfx.play("zombie_chomp",.12,-3.0)
	IZombiePotionCombat.bite_plant(zb,target,zb.zombie_data.attack_damage*zb.custom_dmg_mult*BrainTraitService.get_zombie_bite_mult())
	ZombieAttackFX.on_bite(zb,target)
	return true


static func process_state(zb: ZombieBase, delta: float) -> bool:
	if not zb.is_active or zb.is_stunned: return false
	var st := zb.trait_state
	if st.has("neck_break_elapsed"):
		var t := float(st["neck_break_elapsed"])+delta
		if t >= BREAK_TIME:
			st.erase("neck_break_elapsed");st.erase("neck_pose")
			_walk(zb,_body_blocked(zb))
		else:
			st["neck_break_elapsed"] = t
			_show(zb,"helmet_break",mini(7,int(t/BREAK_TIME*8)))
		return true
	if st.has("neck_attack"):
		if not zb.is_eating:
			_end_attack(zb);_walk(zb);return false
		var prev := float(st.get("neck_elapsed",0.0))
		var dur := float(st.get("neck_duration",.5))
		var next := prev+delta*IZombiePotionCombat.bite_speed(zb)
		st["neck_elapsed"] = next
		zb.attack_timer = maxf(0.0,dur-next)
		if prev < dur*IMPACT and next >= dur*IMPACT:
			# Frame four is the maximum stretch and exact damage tick.
			_show(zb,"eat",4)
			_hit(zb,st["neck_attack"] as Dictionary)
		elif next < dur:
			var progress := next/dur
			var f := mini(3,int(progress/IMPACT*4.0)) if progress < IMPACT else mini(7,4+int((progress-IMPACT)/(1.0-IMPACT)*4.0))
			_show(zb,"eat",f)
		if next >= dur:
			_end_attack(zb);_walk(zb,_body_blocked(zb))
		return true
	# Never allow the generic close bite path, even if no eligible target exists.
	var choice := choose_target(zb)
	if not choice.is_empty():
		_start(zb,choice);return true
	if _body_blocked(zb):
		_walk(zb,true);return true
	_walk(zb)
	return false


static func spawn_death(zb: ZombieBase) -> bool:
	if not is_longneck(zb) or zb.get_parent() == null: return false
	if not zb.arm_dropped:
		zb.arm_dropped = true
		ZombieDeathFX.spawn_arm_drop(zb.get_parent(),zb.position,zb._get_base_tint(),ID,zb.scale)
	var df := ZombieVisualAssets.get_death_frames(ID)
	var name: String = ["die_helmet","die_dmg1","die_dmg2","die"][armor_stage(zb)]
	if not df.has_animation(name): return false
	var sp := AnimatedSprite2D.new()
	sp.name = "LongneckDeath"
	sp.sprite_frames = df;sp.z_index = 4;sp.modulate = zb._get_base_tint()
	var actual := ZombieVisualAssets.get_sprite_layout(ID)
	sp.scale = (actual.get("scale",Vector2(.78,.78)) as Vector2)*zb.scale
	sp.flip_h = zb.anim_sprite.flip_h if zb.anim_sprite != null else false
	var pos := zb._base_sprite_pos
	if sp.flip_h:pos.x = -pos.x
	sp.position = zb.position+pos*zb.scale
	zb.get_parent().add_child(sp)
	sp.animation_finished.connect(func():
		if is_instance_valid(sp):
			var tw := sp.create_tween()
			tw.tween_interval(.3)
			tw.tween_property(sp,"modulate:a",0.0,.35)
			tw.tween_callback(sp.queue_free)
	)
	sp.play(name)
	if zb._last_damage_type == "ice": FeedbackFX.spawn_ring_burst(zb.get_parent(),zb.position,Color(.5,.92,1,.92),54.0,.32)
	return true
