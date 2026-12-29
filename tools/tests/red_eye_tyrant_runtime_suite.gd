extends RefCounted

const ID := "red_eye_tyrant"


static func _wall(gm: GameManager, row: int, col: int) -> PlantBase:
	var p := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0)
	assert(gm.grid_manager.place_plant(p, row, col))
	gm.add_child(p)
	p.set_process(false)
	p.current_health = 10000.0
	return p


static func run(r: Node) -> void:
	var data := DataRegistry.get_zombie(ID)
	var cfg := load("res://resources/boss/a3_red_eye_tyrant.tres") as BossSkillConfig
	r.call("_ok", data != null and ZombieSpawnRanks.classify(data) == ZombieSpawnRanks.Rank.T4 and ID in SquadPoolExtended.BOSS_ONLY_IDS and cfg != null and cfg.skill_rotation == ["dual_slam", "ground_quake"] and cfg.summon_zombie_ids.is_empty(), "TYRANT-A: independent boss-only T4, no summons")

	var sf := ZombieVisualAssets.get_zombie_frames(ID)
	var frame_count := 0
	for n: String in sf.get_animation_names():
		frame_count += sf.get_frame_count(n)
	var f8 := sf.get_frame_texture("walk", 8) as AtlasTexture if sf.get_frame_count("walk") >= 9 else null
	r.call("_ok", frame_count == 260 and sf.get_animation_names().size() == 23 and f8 != null and f8.region.position == Vector2(0, 250), "TYRANT-B: 260 frames / 23 anims, multi-row atlas addressing")

	var df := ZombieVisualAssets.get_death_frames(ID)
	r.call("_ok", df.get_animation_names().size() == 1 and df.has_animation("die") and df.get_frame_count("die") == 12, "TYRANT-C: unique 12f death sheet")

	var arm_tex := ZombieDamageVisuals.get_part_texture("red_eye_tyrant_arm")
	r.call("_ok", arm_tex != null and arm_tex.get_size() == Vector2(72, 66), "TYRANT-V1: detached arm matches assembled scale")
	var death_tex := df.get_frame_texture("die", 11) as AtlasTexture
	r.call("_ok", death_tex != null and death_tex.region.size == Vector2(480, 360), "TYRANT-V2: expanded death atlas cell preserves complete corpse")
	var portrait_tex := VisualAssets.get_boss_portrait(ID)
	r.call("_ok", portrait_tex != null and portrait_tex.get_width() == 256, "TYRANT-P: 256x256 portrait registered")

	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd", ["wallnut"], "day_frontyard", "normal", 9021)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "TYRANT-D: battle setup")
		ZombieNaturalPool.set_test_override(1)
		return
	gm.zombie_spawner.set_process(false)
	var p := _wall(gm, 2, 5)
	var back := _wall(gm, 2, 4)
	CheatPanel.execute_command("boss red_eye_tyrant 3")
	var z: ZombieBase = null
	for n: Node in gm.get_tree().get_nodes_in_group("zombies"):
		if n is ZombieBase and ZombieRedEyeTyrant.is_tyrant(n):
			z = n
			break
	r.call("_ok", z != null and z.is_boss and not ZombieNaturalPool.allows(ID), "TYRANT-D: F8 boss spawns cleanly from classic-only pool")
	if z == null:
		await r.call("_free_game", gm)
		RunData.reset_run()
		ZombieNaturalPool.set_test_override(1)
		return
	z.set_process(false)
	preload("res://tools/tests/red_eye_tyrant_gait_suite.gd").run(r, gm, z)
	z.position = p.position + Vector2(56.0, 0.0)
	z.speed = 0.0
	z.trait_state.clear()
	z.is_eating = false
	z.current_target = null
	z.arm_dropped = false
	z.armor_broken = false
	z.current_armor_health = 850.0
	z.speed_factors.reset()
	var ctrl := z.get_node_or_null("BossFsmController") as BossFsmController
	r.call("_ok", ctrl != null and ctrl.config.profile_id == ID, "TYRANT-E: bespoke BossSkillConfig attached")
	if ctrl != null:
		ctrl.set_process(false)
		ctrl._process(0.56)
		ctrl._process(30.0)
		r.call("_ok", ctrl.get_skills_cast_count() == 0 and ctrl.get_state_id() == "advance", "TYRANT-F: generic FSM timer cannot override tyrant")

	# Ordinary melee builds rage to 3/3
	var hp_before := p.current_health
	for _i: int in range(3):
		z._process(0.01)
		z._process(0.60)
		z._process(0.60)
	r.call("_ok", p.current_health < hp_before and int(z.trait_state.get("tyrant_rage", 0)) == 3, "TYRANT-G: real melee hits build rage to 3/3")

	# Triggers dual_slam windup, interruptible by burst damage
	z._process(0.01)
	r.call("_ok", str(z.trait_state.get("tyrant_pose", "")) == "dual_slam", "TYRANT-H: full rage starts dual_slam windup")
	ZombieRedEyeTyrant.on_damage(z, ZombieRedEyeTyrant.interrupt_threshold(z) + 10.0)
	r.call("_ok", str(z.trait_state.get("tyrant_pose", "")) == "stance_break" and int(z.trait_state.get("tyrant_rage", 0)) == 0, "TYRANT-I: burst during windup triggers stance_break")

	# Test ground_quake when armless (2-tile shockwave hits target & cell behind)
	z.trait_state.erase("tyrant_pose")
	z.arm_dropped = true
	z.trait_state["tyrant_rage"] = 3
	var p_hp2 := p.current_health
	var b_hp2 := back.current_health
	z._process(0.01)
	r.call("_ok", str(z.trait_state.get("tyrant_pose", "")) == "ground_quake", "TYRANT-J: armless rage triggers ground_quake")
	z._process(1.6)
	r.call("_ok", p.current_health < p_hp2 and back.current_health < b_hp2, "TYRANT-K: ground_quake damages target & tile behind")

	# Armor break & death
	z.take_damage(5000.0, "normal")
	r.call("_ok", z.armor_broken and str(z.trait_state.get("tyrant_pose", "")) == "armor_break", "TYRANT-L: armor break switches to armor_break pose")
	z.take_damage(99999.0, "normal")
	var corpse_ok := false
	for n: Node in gm.get_children():
		if n is AnimatedSprite2D and n.name == "RedEyeTyrantDeath":
			corpse_ok = true
	r.call("_ok", corpse_ok, "TYRANT-M: death spawns RedEyeTyrantDeath sprite")

	await r.call("_free_game", gm)
	RunData.reset_run()
	ZombieNaturalPool.set_test_override(1)
