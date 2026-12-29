extends RefCounted

const ID := "red_eye_tyrant"


static func _near(a: float, b: float, eps: float = 0.02) -> bool:
	return absf(a - b) <= eps


static func run(r: Node, gm: GameManager, z: ZombieBase) -> void:
	var sf := ZombieVisualAssets.get_zombie_frames(ID)
	var total_frames := 0
	for n: String in sf.get_animation_names():
		total_frames += sf.get_frame_count(n)
	var walk_ok := total_frames == 260 and sf.get_animation_names().size() == 23
	for wn: String in ["walk", "walk_armless", "walk_alt", "walk_alt_armless"]:
		walk_ok = walk_ok and sf.has_animation(wn) and sf.get_frame_count(wn) == 16 and _near(sf.get_animation_speed(wn), 9.0, 0.01)
	r.call("_ok", walk_ok, "TYRANT-W1: 4 walk anims 16f@9fps, total 260f/23 anims")

	# Prepare clean walking state at base 18.0 px/s, standard boss scale 1.28
	z.set_process(false)
	z.trait_state.clear()
	z.is_eating = false
	z.current_target = null
	z.is_stunned = false
	z.stun_timer = 0.0
	z.stun_immune_timer = 0.0
	z.is_slowed = false
	z.slow_amount = 0.0
	z.slow_timer = 0.0
	z.arm_dropped = false
	z.armor_broken = false
	z.current_armor_health = 850.0
	z.speed = 18.0
	z.scale = Vector2(1.28, 1.28)
	z.speed_factors.reset()
	z.anim_sprite.play("walk")
	z.anim_sprite.set_frame_and_progress(0, 0.0)
	var ctrl := z.get_node_or_null("BossFsmController") as BossFsmController
	if ctrl != null:
		ctrl.set_process(false)
	var orig_row := z.row
	var row := 0 if orig_row != 0 else 1
	z.row = row
	var base_cell := gm.grid_manager.get_cell(row, 5)
	if base_cell != null:
		base_cell.set_terrain_type(TerrainRule.TerrainType.GRASS)
	var safe_pos := gm.grid_manager.grid_to_world(row, 5)

	# TYRANT-W2: offscreen 2.4x zero-lag on FIRST _process() tick, drops on crossing x<=1190
	z.position = Vector2(1240.0, safe_pos.y)
	z._process(0.01)
	var off_scale := z.anim_sprite.speed_scale
	z.position = Vector2(1100.0, safe_pos.y)
	z._process(0.01)
	var in_scale := z.anim_sprite.speed_scale
	r.call("_ok", _near(off_scale, 2.4, 0.05) and _near(in_scale, 1.0, 0.05), "TYRANT-W2: offscreen 2.4x & crossing x=1190 sync with zero 1-frame lag (off=%.3f in=%.3f)" % [off_scale, in_scale])

	# TYRANT-W3: boss_enter (0.35x) active and cleared
	z.position = safe_pos
	z.speed_factors.set_factor("boss_enter", 0.35)
	z._process(0.01)
	var ent_scale := z.anim_sprite.speed_scale
	z.speed_factors.clear_factor("boss_enter")
	z._process(0.01)
	var clr_scale := z.anim_sprite.speed_scale
	r.call("_ok", _near(ent_scale, 0.35, 0.03) and _near(clr_scale, 1.0, 0.03), "TYRANT-W3: boss_enter 0.35x & clear sync (ent=%.3f clr=%.3f)" % [ent_scale, clr_scale])

	# TYRANT-W4: Phase 2 (1.10x) & Phase 3 (1.18x)
	z.speed_factors.set_factor("boss_phase", 1.10)
	z._process(0.01)
	var p2_scale := z.anim_sprite.speed_scale
	z.speed_factors.set_factor("boss_phase", 1.18)
	z._process(0.01)
	var p3_scale := z.anim_sprite.speed_scale
	z.speed_factors.clear_factor("boss_phase")
	z._process(0.01)
	r.call("_ok", _near(p2_scale, 1.10, 0.03) and _near(p3_scale, 1.18, 0.03), "TYRANT-W4: phase2 1.10x & phase3 1.18x sync (p2=%.3f p3=%.3f)" % [p2_scale, p3_scale])

	# TYRANT-W5: Slow 25%, 50%, extreme 85% (no 0.35 floor!) and expiry
	z.position = safe_pos
	z.apply_slow(0.25, 5.0)
	z._process(0.01)
	var s25 := z.anim_sprite.speed_scale
	z.apply_slow(0.50, 5.0)
	z._process(0.01)
	var s50 := z.anim_sprite.speed_scale
	z.apply_slow(0.85, 5.0)
	z._process(0.01)
	var s85 := z.anim_sprite.speed_scale
	z.slow_timer = 0.001
	z._process(0.01)
	var s_exp := z.anim_sprite.speed_scale
	r.call("_ok", _near(s25, 0.75, 0.04) and _near(s50, 0.50, 0.04) and s85 < 0.25 and _near(s85, 0.15, 0.03) and _near(s_exp, 1.0, 0.03), "TYRANT-W5: slow 25/50/85%% (no 0.35 floor) & expiry (%.3f/%.3f/%.3f/%.3f)" % [s25, s50, s85, s_exp])

	# TYRANT-W6: Stun freezes speed_scale to 0.0 and expiry restores 1.0
	z.position = safe_pos
	z.stun_immune_timer = 0.0
	var stunned := z.apply_stun(2.0, "butter")
	z._process(0.01)
	var st_scale := z.anim_sprite.speed_scale
	z.stun_timer = 0.001
	z._process(0.01)
	var unst_scale := z.anim_sprite.speed_scale
	r.call("_ok", stunned and _near(st_scale, 0.0, 0.001) and _near(unst_scale, 1.0, 0.03), "TYRANT-W6: stun freezes & expiry restores walk speed_scale (st=%.3f unst=%.3f)" % [st_scale, unst_scale])

	# TYRANT-W7: Ice terrain 1.35x -> grass 1.0x
	var ice_cell := gm.grid_manager.get_cell(row, 5)
	if ice_cell != null:
		ice_cell.set_terrain_type(TerrainRule.TerrainType.ICE)
	z.position = safe_pos
	z._process(0.01)
	var ice_scale := z.anim_sprite.speed_scale
	if ice_cell != null:
		ice_cell.set_terrain_type(TerrainRule.TerrainType.GRASS)
	z._process(0.01)
	var grs_scale := z.anim_sprite.speed_scale
	r.call("_ok", _near(ice_scale, 1.35, 0.04) and _near(grs_scale, 1.0, 0.03), "TYRANT-W7: ice terrain 1.35x -> grass 1.0x (ice=%.3f grass=%.3f)" % [ice_scale, grs_scale])

	# TYRANT-W8: Engine.time_scale invariance (0.3/1.0/2.0), pause/unpause, scale compensation
	z.position = safe_pos
	FactorComposer.set_time_scale_factor("tyrant_gait_test", 0.3)
	z._process(0.01)
	var ts_low := z.anim_sprite.speed_scale
	FactorComposer.set_time_scale_factor("tyrant_gait_test", 2.0)
	z._process(0.01)
	var ts_hi := z.anim_sprite.speed_scale
	FactorComposer.clear_time_scale_factor("tyrant_gait_test")
	z._process(0.01)
	var ts_norm := z.anim_sprite.speed_scale
	FactorComposer.set_pause_factor(gm.get_tree(), "tyrant_gait_test", true)
	var p_anim := str(z.anim_sprite.animation)
	FactorComposer.set_pause_factor(gm.get_tree(), "tyrant_gait_test", false)
	z.scale = Vector2(1.0, 1.0)
	z._process(0.01)
	var sc_10 := z.anim_sprite.speed_scale
	z.scale = Vector2(1.28, 1.28)
	z._process(0.01)
	var sc_128 := z.anim_sprite.speed_scale
	r.call("_ok", _near(ts_low, 1.0, 0.03) and _near(ts_hi, 1.0, 0.03) and _near(ts_norm, 1.0, 0.03) and p_anim == "walk" and _near(sc_10, 1.28, 0.04) and _near(sc_128, 1.0, 0.03), "TYRANT-W8: time_scale invariant, pause safe, scale comp (ts=%.2f/%.2f sc=%.2f/%.2f)" % [ts_low, ts_hi, sc_10, sc_128])

	# TYRANT-W9: mid-walk arm_dropped & suppress_pop armor break preserve frame+progress;
	# normal armor_break recovers to walk_alt frame 0; pushback doesn't corrupt speed_scale
	z.position = safe_pos
	z.anim_sprite.play("walk")
	z.anim_sprite.set_frame_and_progress(7, 0.42)
	z.arm_dropped = true
	ZombieDamageVisuals.sync_damage_state(z)
	var arm_keep_ok := str(z.anim_sprite.animation) == "walk_armless" and z.anim_sprite.frame == 7 and _near(z.anim_sprite.frame_progress, 0.42, 0.02)
	z.apply_wind_pushback(18.0, 0.0)
	z._process(0.01)
	var pb_ok := _near(z.anim_sprite.speed_scale, 1.0, 0.04)
	z.anim_sprite.set_frame_and_progress(9, 0.35)
	z.current_armor_health = 0.0
	z.armor_broken = true
	ZombieRedEyeTyrant.begin_armor_break(z, true)
	var sup_ok := str(z.anim_sprite.animation) == "walk_alt_armless" and z.anim_sprite.frame == 9 and _near(z.anim_sprite.frame_progress, 0.35, 0.02)
	ZombieRedEyeTyrant.begin_armor_break(z, false)
	z._process(0.85)
	var rec_ok := str(z.anim_sprite.animation) == "walk_alt_armless" and z.anim_sprite.frame == 0
	r.call("_ok", arm_keep_ok and pb_ok and sup_ok and rec_ok, "TYRANT-W9: variant preserve, pushback safe, break->walk_alt f0 (arm=%s pb=%s sup=%s rec=%s)" % [arm_keep_ok, pb_ok, sup_ok, rec_ok])

	# TYRANT-W10: triggering eat from all 16 walk phases keeps hit timing & restores base pos
	z.arm_dropped = false
	z.armor_broken = false
	z.current_armor_health = 850.0
	var p := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0)
	gm.grid_manager.place_plant(p, row, 4)
	gm.add_child(p)
	p.set_process(false)
	p.current_health = 50000.0
	var phases_ok := true
	for fi: int in range(16):
		z.trait_state.clear()
		z.is_eating = false
		z.current_target = null
		z.position = p.position + Vector2(56.0, 0.0)
		z.anim_sprite.play("walk")
		z.anim_sprite.set_frame_and_progress(fi, 0.25)
		z.anim_sprite.position = z._base_sprite_pos
		var hp0 := p.current_health
		z._process(0.01)
		if str(z.trait_state.get("tyrant_pose", "")) != "eat" or z.anim_sprite.position.y <= z._base_sprite_pos.y:
			phases_ok = false
			break
		z._process(0.50)
		if p.current_health >= hp0 or int(z.trait_state.get("tyrant_frame", -1)) != 5:
			phases_ok = false
			break
		z._process(0.55)
		if str(z.trait_state.get("tyrant_pose", "")) != "" or not z.anim_sprite.position.is_equal_approx(z._base_sprite_pos):
			phases_ok = false
			break
	r.call("_ok", phases_ok, "TYRANT-W10: all 16 walk phases->eat keep f5 hit timing & restore base pos")
	gm.grid_manager.remove_plant(row, 4, p)
	p.queue_free()

	# TYRANT-W11: heavy footstep ground-stomp triggers strictly on f0<->f8 transitions,
	# drives micro-punch, spawns BossGroundFXLayer debris + TyrantFootStompFX node
	z.trait_state.clear()
	z.is_eating = false
	z.current_target = null
	z.is_stunned = false
	z.is_slowed = false
	z.speed = 18.0
	z.position = safe_pos
	z.anim_sprite.position = z._base_sprite_pos
	z.anim_sprite.play("walk")
	z.anim_sprite.set_frame_and_progress(0, 0.0)
	z._process(0.01) # seeds tyrant_step_idx = 0, no stomp yet
	var c0 := int(z.trait_state.get("tyrant_stomp_count", 0))
	z.anim_sprite.set_frame_and_progress(8, 0.0)
	z._process(0.01) # f0 -> f8 stomp #1
	var c1 := int(z.trait_state.get("tyrant_stomp_count", 0))
	var punched_down := z.anim_sprite.position.y > z._base_sprite_pos.y
	var stomp_node_ok := false
	for ch: Node in gm.get_children():
		if ch.name.begins_with("TyrantFootStompFX"):
			stomp_node_ok = true
			break
	var gfx := gm.get_node_or_null("BossGroundFXLayer") as BossGroundFXLayer
	var debris_ok := gfx != null and int(gfx.get_active_counts().get("particles", 0)) > 0 and BossCrackTileService.count_active() == 0
	z.anim_sprite.set_frame_and_progress(9, 0.0)
	z._process(0.01) # stays in step 1 -> no extra stomp
	var c2 := int(z.trait_state.get("tyrant_stomp_count", 0))
	z._process(0.16) # punch decays cleanly back to base_pos
	var punch_reset_ok := z.anim_sprite.position.is_equal_approx(z._base_sprite_pos)
	z.anim_sprite.set_frame_and_progress(0, 0.0)
	z._process(0.01) # f9 -> f0 stomp #2
	var c3 := int(z.trait_state.get("tyrant_stomp_count", 0))
	r.call("_ok", c0 == 0 and c1 == 1 and c2 == 1 and c3 == 2 and punched_down and punch_reset_ok and stomp_node_ok and debris_ok, "TYRANT-W11: footstep stomp on f0<->f8, punch, debris & node (c=%d/%d/%d/%d p=%s r=%s n=%s d=%s)" % [c0, c1, c2, c3, punched_down, punch_reset_ok, stomp_node_ok, debris_ok])

	# TYRANT-W12: no false stomps when offscreen, stunned, zero-speed, or switching variants
	var base_cnt := int(z.trait_state.get("tyrant_stomp_count", 0))
	z.position = Vector2(1240.0, safe_pos.y)
	z.anim_sprite.set_frame_and_progress(8, 0.0)
	z._process(0.01)
	z.position = safe_pos
	z.is_stunned = true
	z.stun_timer = 2.0
	z.anim_sprite.set_frame_and_progress(0, 0.0)
	z._process(0.01)
	z.is_stunned = false
	z.stun_timer = 0.0
	z.speed = 0.0
	z.anim_sprite.set_frame_and_progress(8, 0.0)
	z._process(0.01)
	z.speed = 18.0
	z.arm_dropped = true
	ZombieDamageVisuals.sync_damage_state(z)
	z._process(0.01)
	var after_guard := int(z.trait_state.get("tyrant_stomp_count", 0))
	r.call("_ok", after_guard == base_cnt, "TYRANT-W12: no false stomps offscreen/stunned/zero-speed/variant-switch (%d -> %d)" % [base_cnt, after_guard])

	# Clean up transient stomp nodes & restore tyrant state
	for ch: Node in gm.get_children():
		if ch.name.begins_with("TyrantFootStompFX"):
			ch.queue_free()
	ZombieRedEyeTyrantGait.reset_walk_fx(z, true)
	z.row = orig_row
	z.is_stunned = false
	z.stun_timer = 0.0
	z.stun_immune_timer = 0.0
	z.is_slowed = false
	z.slow_amount = 0.0
	z.slow_timer = 0.0
	z.tint_comp.clear_factor("slow", z.anim_sprite)
	z.tint_comp.clear_factor("stun", z.anim_sprite)
	ZombieCCVisuals.sync_stun_visual(z)
