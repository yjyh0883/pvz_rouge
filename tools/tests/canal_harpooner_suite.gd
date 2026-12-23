extends RefCounted

const ID := "canal_harpooner"


static func run(r: Node) -> void:
	var data := DataRegistry.get_zombie(ID)
	r.call("_ok", data != null and ZombieSpawnRanks.classify(data) == ZombieSpawnRanks.Rank.T2 and data.lane_affinity == "both" and data.threat_cost == 35, "HAR-1: T2 amphibious resource retains balanced threat")
	var rng := RandomNumberGenerator.new()
	var seen := 0
	var valid := true
	for i in range(80):
		rng.seed = i + 811
		var node := MapNode.new()
		node.col = 5
		node.node_type = MapNode.NodeType.BATTLE
		node.set_meta(SeasonMapDirector.META_TERRAIN_PRESET, "pool_canal")
		MapEncounterBuilder.populate_node_blueprint(node, DataRegistry.get_theme("day_frontyard"), rng, "normal", 2)
		for e: Dictionary in node.spawn_entries:
			if str(e.get("id")) == ID:
				seen += 1
				valid = valid and int(e.get("spawn_rank", -1)) >= ZombieSpawnRanks.Rank.T2
	r.call("_ok", seen > 0 and valid, "HAR-2: normal canal encounters generate budgeted Harpooners", str(seen))
	RunData.start_brain_run("ocd", ["wallnut", "sunflower"], "day_frontyard", "normal", 2314)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "HAR-3: battle startup")
		return
	var sp := gm.get_tree().get_first_node_in_group("zombie_spawner") as ZombieSpawner
	sp.set_process(false)
	var back := _plant(gm, "wallnut", 0, 3)
	var core := _plant(gm, "wallnut", 0, 4)
	var shell := _plant(gm, "pumpkin", 0, 4)
	var trap := _plant(gm, "spikeweed", 0, 5)
	var other := _plant(gm, "wallnut", 1, 4)
	var z := _zombie(gm, 0, core.position.x + 120.0)
	var hp := shell.current_health
	var core_hp := core.current_health
	var back_hp := back.current_health
	var trap_hp := trap.current_health
	var other_hp := other.current_health
	var start := z.position.x
	z._process(0.02)
	var art := z.anim_sprite.sprite_frames
	r.call("_ok", art.has_animation("harpoon_thrust") and art.get_frame_count("harpoon_thrust") == 8 and not art.get_animation_loop("harpoon_thrust") and z.anim_sprite.animation == "harpoon_thrust", "HAR-3: real scene uses dedicated non-looping skill frames")
	z._process(0.20)
	r.call("_ok", z.position.x == start and shell.current_health == hp and z.anim_sprite.frame < 3, "HAR-4: planted windup causes no damage")
	z._process(0.16)
	r.call("_ok", absf(hp - shell.current_health - 90.0 * z.custom_dmg_mult) < 0.1 and core.current_health == core_hp and back.current_health == back_hp and trap.current_health == trap_hp and other.current_health == other_hp and z.anim_sprite.frame >= 3, "HAR-5: same-row outer shell alone receives one thrust")
	var hit_hp := shell.current_health
	z._process(0.20)
	z._process(0.25)
	r.call("_ok", shell.current_health == hit_hp and z.anim_sprite.animation == "walk", "HAR-6: recovery cannot hit twice; returns to walk")
	z._process(0.05)
	r.call("_ok", z.position.x < start and float(z.trait_state["harpoon_cd"]) > 0.0, "HAR-7: movement resumes before cooldown")
	z.free()

	var near := _plant(gm, "wallnut", 1, 5)
	var close := _zombie(gm, 1, near.position.x + 25.0)
	var close_hp := near.current_health
	r.call("_ok", ZombieCanalHarpooner.find_target(close) == null, "HAR-8: close blocker prevents spearing a rear plant")
	close._process(0.01)
	close._process(0.55)
	r.call("_ok", close.is_eating and near.current_health < close_hp and other.current_health == other_hp, "HAR-9: close range uses ordinary melee, not rear strike")
	close.free()

	var pushed := _zombie(gm, 0, core.position.x + 120.0)
	pushed._process(0.01)
	pushed.apply_wind_pushback(100.0)
	pushed._process(0.40)
	r.call("_ok", shell.current_health == hit_hp, "HAR-10: pushback out of range makes windup miss")
	pushed.free()
	var frozen := _zombie(gm, 0, core.position.x + 120.0)
	frozen._process(0.01)
	frozen.apply_stun(1.0)
	frozen._process(0.5)
	r.call("_ok", shell.current_health == hit_hp and float(frozen.trait_state["harpoon_elapsed"]) == 0.0, "HAR-11: stun freezes the windup")
	frozen.take_damage(10000.0)
	frozen._process(2.0)
	r.call("_ok", not frozen.is_active and shell.current_health == hit_hp, "HAR-12: kill cancels wound-up attack")
	gm.grid_manager.apply_terrain_preset("pool_canal", {})
	var pad := _plant(gm, "lily_pad", 2, 4)
	var on_water := _zombie(gm, 2, pad.position.x + 100.0)
	var pad_hp := pad.current_health
	on_water._process(0.01)
	on_water._process(0.36)
	r.call("_ok", gm.grid_manager.get_terrain_at(2, 4) == TerrainRule.TerrainType.WATER and pad.current_health < pad_hp, "HAR-13: active skill functions in water lane")
	await r.call("_free_game", gm)
	RunData.reset_run()


static func _plant(gm: GameManager, id: String, row: int, col: int) -> PlantBase:
	var p := (load("res://scenes/plants/%s.tscn" % id) as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant(id), 1, 0, 0)
	assert(gm.grid_manager.place_plant(p, row, col))
	gm.add_child(p)
	p.set_process(false)
	return p


static func _zombie(gm: GameManager, row: int, x: float) -> ZombieBase:
	var z := (load("res://scenes/zombies/canal_harpooner.tscn") as PackedScene).instantiate() as ZombieBase
	z.setup(DataRegistry.get_zombie(ID))
	z.row = row
	z.position = Vector2(x, gm.grid_manager.grid_to_world(row, 0).y)
	gm.add_child(z)
	z.set_process(false)
	z.trait_state["harpoon_cd"] = 0.0
	return z
