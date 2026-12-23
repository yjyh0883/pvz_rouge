extends RefCounted

const ID := "canal_lifeguard"


static func run(r: Node) -> void:
	var data := DataRegistry.get_zombie(ID)
	var sf := ZombieVisualAssets.get_zombie_frames(ID)
	var names := ["walk", "eat", "whistle", "walk_alt", "eat_alt", "whistle_alt", "walk_armless", "walk_alt_armless", "eat_armless", "eat_alt_armless", "whistle_armless", "whistle_alt_armless"]
	var count := 0
	var valid := true
	for name: String in names:
		if not sf.has_animation(name):
			valid = false
			continue
		var frames := sf.get_frame_count(name)
		count += frames
		valid = valid and frames == (16 if name.begins_with("walk") else 8) and sf.get_animation_loop(name) != name.begins_with("whistle") and sf.get_frame_texture(name, 0).get_size() == Vector2(200, 180)
	r.call("_ok", data != null and data.max_health == 240 and data.armor_health == 300 and data.speed == 23 and ZombieSpawnRanks.classify(data) == ZombieSpawnRanks.Rank.T1, "LIFE-1: balanced amphibious T1 resource unchanged")
	r.call("_ok", valid and count == 128, "LIFE-2: all 12 normal/broken/armless motion variants load, 128 aligned frames")
	r.call("_ok", AudioSynth.get_sfx("lifeguard_whistle").data.size() > 0, "LIFE-3: dedicated whistle sound loads")

	RunData.start_brain_run("ocd", ["wallnut"], "day_frontyard", "normal", 1421)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "LIFE-4: battle startup")
		return
	var sp := gm.get_tree().get_first_node_in_group("zombie_spawner") as ZombieSpawner
	sp.set_process(false)
	var z := _spawn(gm, ID, 2, 800.0)
	z.trait_state["whistle_cd"] = 0.0
	var before := z.position.x
	z._process(0.01)
	r.call("_ok", float(z.trait_state["whistle_elapsed"]) < 0.0 and z.position.x < before, "LIFE-4: no allies means no empty cast")
	z.position.x = 800.0
	var same := _spawn(gm, "basic", 2, 900.0)
	var adjacent := _spawn(gm, "basic", 1, 960.0)
	var far := _spawn(gm, "basic", 2, 1100.0)
	var other_row := _spawn(gm, "basic", 0, 820.0)
	z.trait_state["whistle_cd"] = 0.0
	z._process(0.01)
	z._process(0.20)
	r.call("_ok", z.position.x == 800.0 and z.anim_sprite.animation == "whistle" and not same.trait_state.has("whistle_buff_t"), "LIFE-5: windup is stationary and grants no early buff")
	z._process(0.11)
	r.call("_ok", z.anim_sprite.frame == 3 and is_equal_approx(float(same.trait_state.get("whistle_buff_t", 0)), 3.0) and is_equal_approx(same.speed_factors.get_product(), 1.22) and is_equal_approx(adjacent.speed_factors.get_product(), 1.22), "LIFE-6: F03 grants same and adjacent lane +22% for 3s")
	r.call("_ok", not z.trait_state.has("whistle_buff_t") and not far.trait_state.has("whistle_buff_t") and not other_row.trait_state.has("whistle_buff_t"), "LIFE-7: no self, distant or non-adjacent buff")
	ZombieDlcTraits.process_state(same, 0.5)
	z._process(0.25)
	r.call("_ok", is_equal_approx(float(same.trait_state["whistle_buff_t"]), 2.5), "LIFE-8: recovery frames cannot refresh buff")
	z.strip_metal_armor(z.current_armor_health)
	z._process(0.01)
	r.call("_ok", z.armor_broken and z.anim_sprite.animation == "whistle_alt", "LIFE-9: broken ring switches even during the whistle")
	z.take_damage(130.0)
	r.call("_ok", z.arm_dropped and z.anim_sprite.animation == "whistle_alt_armless", "LIFE-10: damage changes mid-cast to the armless version")
	z._process(0.25)
	r.call("_ok", z.anim_sprite.animation == "walk_alt_armless" and float(z.trait_state["whistle_cd"]) > 6.9, "LIFE-11: recovery restores proper walk and retains cooldown")
	ZombieDlcTraits.process_state(same, 2.5)
	r.call("_ok", is_equal_approx(same.speed_factors.get_product(), 1.0), "LIFE-12: buff expires without stacking")
	z.trait_state["whistle_cd"] = 0.0
	z._process(0.01)
	z.apply_stun(1.0)
	z._process(0.5)
	r.call("_ok", float(z.trait_state["whistle_elapsed"]) == 0.0 and is_equal_approx(same.speed_factors.get_product(), 1.0), "LIFE-13: stun pauses pre-impact cast")
	z.take_damage(5000.0)
	z._process(2.0)
	r.call("_ok", not z.is_active and is_equal_approx(same.speed_factors.get_product(), 1.0), "LIFE-14: killed windup never buffs")
	gm.grid_manager.apply_terrain_preset("pool_canal", {})
	var water := _spawn(gm, ID, 2, 810.0)
	water.trait_state["whistle_cd"] = 0.0
	water._process(0.01)
	water._process(0.31)
	r.call("_ok", water.anim_sprite.animation == "whistle" and gm.grid_manager.get_terrain_at(2, 5) == TerrainRule.TerrainType.WATER and is_equal_approx(same.speed_factors.get_product(), 1.22), "LIFE-15: water lane casts and buff refreshes without a second multiplier")
	await r.call("_free_game",gm)
	RunData.reset_run()


static func _spawn(gm: GameManager, id: String, row: int, x: float) -> ZombieBase:
	var z := (load("res://scenes/zombies/%s.tscn" % id) as PackedScene).instantiate() as ZombieBase
	z.setup(DataRegistry.get_zombie(id))
	z.row = row
	z.position = Vector2(x, gm.grid_manager.grid_to_world(row, 0).y)
	gm.add_child(z)
	z.set_process(false)
	return z
