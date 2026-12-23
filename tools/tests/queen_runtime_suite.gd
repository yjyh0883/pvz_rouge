extends RefCounted

static func run(r: Node) -> void:
	var sf := ZombieVisualAssets.get_zombie_frames("pansidong_queen")
	var count := 0
	for n in sf.get_animation_names(): count += sf.get_frame_count(n)
	r.call("_ok", count == 156 and sf.get_animation_names().size() == 13 and sf.get_frame_count("walk") == 16 and sf.get_frame_count("die") == 12, "QUEEN-A: approved 156-frame atlas, 13 animations")
	var all_armless := true
	for sid in ["walk", "eat", "hit", "silk_bind_matrix", "summon_squad", "elemental_barrage"]:
		all_armless = all_armless and sf.has_animation(sid + "_armless") and sf.get_frame_count(sid) == sf.get_frame_count(sid + "_armless")
	r.call("_ok", all_armless and ResourceLoader.exists("res://assets/zombies/parts/pansidong_queen_arm.png"), "QUEEN-B: six permanent armless groups and independent arm debris")
	var df := ZombieVisualAssets.get_death_frames("pansidong_queen")
	var die_tex := df.get_frame_texture("die", 0) as AtlasTexture
	r.call("_ok", die_tex != null and die_tex.get_size() == Vector2(248,240) and df.get_frame_count("die") == 12 and not df.has_animation("head_drop") and not df.has_animation("lost_head_walk"), "QUEEN-C: baked single head drop and corpse, no separate generic head")
	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd", ["wallnut"], "day_frontyard", "normal", 3427)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "QUEEN-D: battle setup")
		ZombieNaturalPool.set_test_override(1)
		return
	gm.zombie_spawner.set_process(false)
	var p := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0)
	assert(gm.grid_manager.place_plant(p,2,4))
	gm.add_child(p);p.set_process(false)
	CheatPanel.execute_command("boss pansidong_queen 3")
	var z: ZombieBase = null
	for v in gm.get_tree().get_nodes_in_group("zombies"):
		var candidate := v as ZombieBase
		if candidate != null and ZombieQueenVisuals.is_queen(candidate): z = candidate;break
	r.call("_ok", z != null and z.is_boss and not ZombieNaturalPool.allows("pansidong_queen"), "QUEEN-D: F8 summons approved boss in original-only mode")
	if z == null:
		await r.call("_free_game",gm)
		RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	z.set_process(false);z.position = p.position + Vector2(24,0);z.speed = 0.0
	z.trait_state["queen_web_cd"] = 100.0
	var ctrl := z.get_node_or_null("BossFsmController") as BossFsmController
	r.call("_ok", ctrl != null and ctrl.config.profile_id == "spider_queen", "QUEEN-E: real boss profile and FSM attached")
	if ctrl == null:
		await r.call("_free_game",gm)
		RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	ctrl.set_process(false)
	var base_pos := z.anim_sprite.position
	ZombieMechanicAnimHelper.tick_locomotion(z,0.2)
	r.call("_ok", z.anim_sprite.position == base_pos and z.anim_sprite.rotation == 0.0 and z.anim_sprite.skew == 0.0, "QUEEN-F: baked locomotion no extra bob")
	z._process(0.01)
	var hp := p.current_health
	z._process(0.51)
	r.call("_ok", z.is_eating and z.anim_sprite.animation == "eat" and z.anim_sprite.frame == 6 and is_equal_approx(hp-p.current_health,75.0*z.custom_dmg_mult*BrainTraitService.get_zombie_bite_mult()), "QUEEN-G: claw strike frame matches original attack tick")
	ctrl._process(0.56)
	ctrl.fsm.request_state("skill_cast",{"skill_id":"silk_bind_matrix"})
	ctrl._process(0.0)
	ctrl._process(ctrl.config.prepare_duration*0.5)
	r.call("_ok", z.anim_sprite.animation == "silk_bind_matrix" and z.anim_sprite.frame == 2, "QUEEN-H: silk skill windup follows real prepare timer")
	var half := z.zombie_data.max_health*z.custom_hp_mult*0.5
	z.take_damage(maxf(1,z.current_health-half+1))
	r.call("_ok", z.arm_dropped and z.current_health > 0.0 and z.anim_sprite.animation == "silk_bind_matrix_armless" and z.anim_sprite.frame == 2, "QUEEN-I: half-HP arm drops mid-cast without resetting pose")
	var before := ctrl.skills_cast_count
	hp = p.current_health
	ctrl._process(ctrl.config.prepare_duration*0.5+0.02)
	r.call("_ok", ctrl.skills_cast_count == before+1 and z.anim_sprite.frame == 5 and z.anim_sprite.animation == "silk_bind_matrix_armless" and p.current_health < hp, "QUEEN-J: actual silk effect fires once on frame five")
	ctrl._process(ctrl.config.recover_duration*0.5)
	r.call("_ok", z.anim_sprite.frame > 5 and z.anim_sprite.animation == "silk_bind_matrix_armless", "QUEEN-K: recovery keeps armless skill poses")
	ctrl._process(ctrl.config.recover_duration)
	r.call("_ok", z.anim_sprite.animation == "eat_armless" and not ZombieQueenVisuals.has_pose(z), "QUEEN-L: return to armless melee after recovery")
	for sid in ["summon_squad","elemental_barrage"]:
		ctrl.fsm.request_state("skill_cast",{"skill_id":sid})
		ctrl._process(0.0)
		r.call("_ok", z.anim_sprite.animation == sid+"_armless", "QUEEN-M: %s armless prepare" % sid)
		before = ctrl.skills_cast_count
		ctrl._process(ctrl.config.prepare_duration+0.01)
		r.call("_ok", z.anim_sprite.frame == 5 and ctrl.skills_cast_count == before+1, "QUEEN-N: %s executes exactly once at cast pose" % sid)
		ctrl._process(ctrl.config.recover_duration+0.01)
	z.take_damage(z.current_health+1000.0)
	var corpses := 0
	for n in gm.get_children():
		if n is AnimatedSprite2D and n.animation == "die" and n.sprite_frames == df: corpses += 1
	r.call("_ok", not z.is_active and z.arm_dropped and corpses == 1, "QUEEN-O: death creates one baked forward corpse (no duplicate head)")
	await r.call("_free_game",gm)
	RunData.reset_run()
	ZombieNaturalPool.set_test_override(1)
