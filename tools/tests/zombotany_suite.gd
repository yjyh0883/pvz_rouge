extends RefCounted

const NORMAL := ["peashooter_zombie", "wallnut_zombie"]
const ELITE := ["gatling_zombie", "jalapeno_zombie"]


static func run(r: Node) -> void:
	_test_bucket_slots(r)
	_test_ranks(r)
	_test_map(r)
	await _test_combat(r)
	RunData.reset_run()


static func _test_bucket_slots(r: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4207
	var node := MapNode.new()
	node.col = 5
	var n := 1500
	for i in range(n):
		node.spawn_entries.append({"id": "bucket", "golden": false})
	node.spawn_entries.append({"id": "bucket", "golden": true})
	node.spawn_entries.append({"id": "cone", "golden": false})
	var start_state := rng.state
	ZombotanyEncounters.mix_bucket_slots(node, rng, DataRegistry)
	var counts := {"bucket": 0, "peashooter_zombie": 0, "wallnut_zombie": 0}
	var intact: bool = node.spawn_entries.size() == n + 2 and node.spawn_entries[n] == {"id": "bucket", "golden": true} and node.spawn_entries[n + 1]["id"] == "cone"
	var cap := DataRegistry.get_zombie("bucket").threat_cost
	for i in range(n):
		var zid := str(node.spawn_entries[i]["id"])
		intact = intact and counts.has(zid) and DataRegistry.get_zombie(zid).threat_cost <= cap
		counts[zid] = int(counts.get(zid, 0)) + 1
	var even := true
	for n_type: int in counts.values():
		even = even and absi(n_type - n / 3) < 80
	r.call("_ok", intact and even and rng.state == start_state, "ZB-11: normal bucket slots are shared equally without inflating threat", str(counts))


static func _test_ranks(r: Node) -> void:
	var none := func(_id: String) -> int: return 100000
	var normal := DataRegistry.get_zombie("basic")
	var veteran := DataRegistry.get_zombie("bucket")
	var elite := DataRegistry.get_zombie("gatling_zombie")
	var boss := DataRegistry.get_zombie("pansidong_queen")
	var plant := DataRegistry.get_zombie("peashooter_zombie")
	var classified := ZombieSpawnRanks.classify(normal) == ZombieSpawnRanks.Rank.T0 and ZombieSpawnRanks.classify(veteran) == ZombieSpawnRanks.Rank.T2 and ZombieSpawnRanks.classify(plant) == ZombieSpawnRanks.Rank.T2 and ZombieSpawnRanks.classify(elite) == ZombieSpawnRanks.Rank.T3 and ZombieSpawnRanks.classify(boss) == ZombieSpawnRanks.Rank.T4 and ZombieSpawnRanks.classify(veteran, true) == ZombieSpawnRanks.Rank.T4
	r.call("_ok", classified, "ZB-12: four threat ranks; Boss encounter flag overrides base type")
	var node := MapNode.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 14281
	var progresses := true
	for spec: Array in [[1, 3, MapNode.NodeType.BATTLE, 4], [1, 6, MapNode.NodeType.BATTLE, 9], [2, 1, MapNode.NodeType.BATTLE, 13], [3, 6, MapNode.NodeType.BATTLE, 28]]:
		node.act_index = spec[0]
		node.col = spec[1]
		node.node_type = spec[2]
		var high := 0
		for j in range(2000):
			var rolled := ZombieSpawnRanks.roll_rank(node, rng)
			progresses = progresses and rolled < ZombieSpawnRanks.Rank.T4
			high += 1 if rolled == ZombieSpawnRanks.Rank.T3 else 0
		progresses = progresses and absf(float(high) / 20.0 - float(spec[3])) < 3.0
	var gates := true
	for j in range(150):
		var cheap := ZombieSpawnRanks.pick([veteran, elite, boss], [normal], 10, {}, none, node, rng)
		var capped := ZombieSpawnRanks.pick([veteran, elite, boss], [normal], 1000, {"bucket": 100000, "gatling_zombie": 100000}, none, node, rng)
		gates = gates and cheap == normal and capped == normal
	r.call("_ok", progresses, "ZB-13: weighted spawn distribution grows with floor, elites, and never draws Boss")
	r.call("_ok", gates, "ZB-14: over-budget or capped types downgrade rather than upshift")


static func _test_map(r: Node) -> void:
	var rng := RandomNumberGenerator.new()
	var theme := DataRegistry.get_theme("day_frontyard")
	var seen: Dictionary = {}
	var valid := true
	var previews := true
	var later := true
	var optional := false
	var multiple := false
	for trial in range(32):
		for spec: Array in [[1, 3, MapNode.NodeType.BATTLE], [1, 4, MapNode.NodeType.BATTLE], [1, 5, MapNode.NodeType.BATTLE], [2, 4, MapNode.NodeType.ELITE], [2, 5, MapNode.NodeType.BATTLE], [2, 8, MapNode.NodeType.BOSS]]:
			rng.seed = trial
			var node := MapNode.new()
			node.col = spec[1]
			node.node_type = spec[2]
			MapEncounterBuilder.populate_node_blueprint(node, theme, rng, "normal", spec[0])
			var ids: Array[String] = []
			for entry in node.spawn_entries:
				var zid := str(entry["id"])
				if zid not in NORMAL and zid not in ELITE:
					continue
				ids.append(zid)
				seen[zid] = true
				var normal_ok := zid in NORMAL and node.node_type == MapNode.NodeType.BATTLE and (node.act_index >= 2 or node.col >= (5 if zid == NORMAL[1] else 4))
				var elite_ok := zid in ELITE and node.node_type == MapNode.NodeType.ELITE and node.act_index >= 2
				valid = valid and not bool(entry["golden"]) and ((normal_ok and entry.get("affix") == "") or elite_ok)
			multiple = multiple or (node.node_type == MapNode.NodeType.BATTLE and ids.size() > 1)
			if ids.is_empty():
				optional = optional or node.col == 5
				continue
			var restored := RunSaveService._deserialize_node(RunSaveService._serialize_node(node))
			var batches := WaveBatchSplitter.split_entries(restored.spawn_entries, restored.sub_waves)
			for zid: String in [NORMAL[0], NORMAL[1], ELITE[0], ELITE[1]]:
				var expected := ids.count(zid)
				if expected == 0:
					continue
				var displayed := false
				for preview in restored.zombie_preview:
					if preview["id"] == zid and preview["count"] == expected and not str(preview["trait_tag"]).is_empty():
						displayed = true
				previews = previews and displayed and restored.spawn_entries == node.spawn_entries
				var count := 0
				for i in range(batches.size()):
					for entry: Dictionary in batches[i]:
						if entry["id"] == zid:
							later = later and i > 0
							count += 1
				later = later and count == expected
	r.call("_ok", valid and optional and multiple and seen.size() == 4, "ZB-1: normal encounters can contain several plant zombies; strong variants exclusive to elite")
	r.call("_ok", previews, "ZB-2: preview and saved entries agree")
	r.call("_ok", later, "ZB-3: reinforcement kept out of opener")


static func _test_combat(r: Node) -> void:
	RunData.start_brain_run("ocd", ["wallnut", "sunflower"], "day_frontyard", "normal", 2421)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "ZB-4: battle startup")
		return
	var sp := gm.get_tree().get_first_node_in_group("zombie_spawner") as ZombieSpawner
	sp.set_process(false)
	var front := _plant(gm, "wallnut", 0, 6)
	var trap := _plant(gm, "spikeweed", 0, 7)
	var back := _plant(gm, "wallnut", 0, 2)
	var core := _plant(gm, "wallnut", 1, 5)
	var shell := _plant(gm, "pumpkin", 1, 5)
	var fire_a := _plant(gm, "wallnut", 4, 0)
	var fire_b := _plant(gm, "wallnut", 4, 8)
	var pea := _zombie(sp, NORMAL[0], 0, 1120.0)
	var gat := _zombie(sp, ELITE[0], 1, shell.position.x + 42.0)
	var nut := _zombie(sp, NORMAL[1], 3, 960.0)
	var pepper := _zombie(sp, ELITE[1], 4, 600.0)
	var art := true
	for z in [pea, gat, nut, pepper]:
		art = art and z.anim_sprite.sprite_frames.get_frame_count("walk") == 24
	r.call("_ok", art, "ZB-4: actual spawner uses all four new animation sheets")
	var h := [front.current_health, trap.current_health, back.current_health, core.current_health, shell.current_health, fire_a.current_health, fire_b.current_health]
	pea._process(2.0)
	var bullets := gm.get_tree().get_nodes_in_group("zombotany_enemy_pea")
	pea.free()
	for bullet in bullets:
		bullet.call("_process", 3.0)
	r.call("_ok", bullets.size() == 1 and front.current_health < h[0] and trap.current_health == h[1] and back.current_health == h[2], "ZB-5: swept pea skips trap, hits first target, survives caster removal")
	await gm.get_tree().process_frame
	gat._process(2.25)
	for i in range(3):
		gat._process(0.15)
	bullets = gm.get_tree().get_nodes_in_group("zombotany_enemy_pea")
	for bullet in bullets:
		bullet.call("_process", 2.0)
	r.call("_ok", bullets.size() == 4 and shell.current_health < h[4] and core.current_health == h[3] and not gat.is_eating, "ZB-6: four-shot burst at contact is blocked by pumpkin without biting")
	var armor := nut.current_armor_health
	nut.take_damage(armor * 0.45)
	var cracked := nut.anim_sprite.animation == "walk_dmg1"
	nut.take_damage(armor * 0.35)
	cracked = cracked and nut.anim_sprite.animation == "walk_dmg2"
	nut.take_damage(nut.current_armor_health + nut.current_health * 0.6)
	r.call("_ok", cracked and nut.armor_broken and nut.arm_dropped and nut.anim_sprite.animation == "walk_dmg2", "ZB-7: two cracks and no intact sprite after break")
	pepper._process(1.1)
	pepper._process(1.0)
	r.call("_ok", pepper.is_active and fire_a.current_health == h[5], "ZB-8: visible fuse has full counter window")
	pepper._process(0.3)
	r.call("_ok", not pepper.is_active and fire_a.current_health < h[5] and fire_b.current_health < h[6] and core.current_health == h[3], "ZB-9: self-destruct affects its row only")
	var cancel := _zombie(sp, ELITE[1], 2, 950.0)
	cancel.current_health = 100.0
	cancel._process(0.1)
	var started := bool(cancel.trait_state.get("zbot_fuse_on", false))
	var safe := _plant(gm, "wallnut", 2, 3)
	var hp := safe.current_health
	cancel.take_damage(5000.0)
	cancel._process(3.0)
	r.call("_ok", started and not cancel.is_active and safe.current_health == hp, "ZB-10: kill interrupts low-HP fuse")
	await gm.get_tree().process_frame
	var close_hp := front.current_health
	var close_pea := _zombie(sp, NORMAL[0], 0, front.position.x + 3.0)
	var stop := close_pea.position.x
	close_pea._process(2.0)
	var close_shots := gm.get_tree().get_nodes_in_group("zombotany_enemy_pea")
	var no_bite := not close_pea.is_eating and close_pea.position.x == stop and front.current_health == close_hp
	for bullet in close_shots:
		bullet.call("_process", 0.2)
	r.call("_ok", no_bite and close_shots.size() == 1 and front.current_health < close_hp, "ZB-15: point-blank pea never bites and cannot shoot behind target")
	var obstacle := _plant(gm, "wallnut", 3, 7)
	var obstacle_hp := obstacle.current_health
	nut.position.x = obstacle.position.x + 40.0
	var nut_x := nut.position.x
	for j in range(15):
		nut._process(0.5)
	r.call("_ok", nut.position.x == nut_x and obstacle.current_health == obstacle_hp and not nut.is_eating and ZombieTraits.on_before_bite(nut, obstacle), "ZB-16: Wall-nut stops at an obstacle without any bite")
	var hot := _zombie(sp, ELITE[1], 3, obstacle.position.x + 35.0)
	hot._process(0.1)
	r.call("_ok", bool(hot.trait_state.get("zbot_fuse_on", false)) and not hot.is_eating and obstacle.current_health == obstacle_hp, "ZB-17: front blocker arms pepper instead of biting")
	var hot_row := 1
	var frag := _plant(gm, "peashooter", hot_row, 1)
	var tank := _plant(gm, "wallnut", hot_row, 6)
	var tank_hp0 := tank.current_health
	var hot2 := _zombie(sp, ELITE[1], hot_row, tank.position.x + 35.0)
	hot2._process(0.1)
	hot2._process(1.3)
	var sfx_ok := ZombieZombotany.JALAPENO_SFX_ID == "jalapeno_flame" and ResourceLoader.exists("res://assets/audio/sfx/jalapeno_flame.ogg")
	var tank_hit_ok := absf((tank_hp0 - tank.current_health) - ZombieZombotany.JALAPENO_ROW_DMG) < 0.5 and PlantBadgePresenter.is_revealed(tank)
	var frag_dead := not is_instance_valid(frag) or not frag.is_active
	r.call("_ok", sfx_ok and tank_hit_ok and frag_dead, "ZB-17b: jalapeno kills fragile row plant, damages tank & reveals HP bar, uses jalapeno_flame SFX", "sfx=%s tank_dl=%.1f rev=%s frag_dead=%s" % [str(sfx_ok), tank_hp0 - tank.current_health, str(PlantBadgePresenter.is_revealed(tank)), str(frag_dead)])
	var death_ok := true
	for zid: String in NORMAL + ELITE:
		var anims := ZombieVisualAssets.get_death_frames(zid)
		death_ok = death_ok and (not anims.has_animation("head_drop")) and anims.has_animation("lost_head_walk") and anims.has_animation("die") and anims.has_animation("boom_die")
	var art_host := Node2D.new()
	gm.add_child(art_host)
	var current_frame := close_pea.anim_sprite.sprite_frames.get_frame_texture(close_pea.anim_sprite.animation, close_pea.anim_sprite.frame)
	ZombieDeathFX.spawn_normal_death(art_host, Vector2.ZERO, current_frame, Color.WHITE, Vector2.ONE, false, NORMAL[0])
	var head_debris := art_host.get_child(0) as Node2D if art_host.get_child_count() > 0 else null
	var corpse := art_host.get_child(1) as AnimatedSprite2D if art_host.get_child_count() > 1 else null
	var pea_head := load("res://assets/zombies/parts/peashooter_zombie_head.png") as Texture2D
	var head_ok: bool = head_debris != null and (head_debris.get("tex") as Texture2D) == pea_head
	var body_ok: bool = corpse != null and corpse.animation == "lost_head_walk"
	r.call("_ok", death_ok and head_ok and body_ok, "ZB-18: death drops plant head, staggers armlessly, and falls forward without normal face")
	await r.call("_free_game", gm)


static func _plant(gm: GameManager, id: String, row: int, col: int) -> PlantBase:
	var p := (load("res://scenes/plants/%s.tscn" % id) as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant(id), 1, 0, 0)
	assert(gm.grid_manager.place_plant(p, row, col))
	gm.add_child(p)
	p.set_process(false)
	return p


static func _zombie(sp: ZombieSpawner, id: String, row: int, x: float) -> ZombieBase:
	var found: Array[ZombieBase] = []
	var listener := func(z: ZombieBase) -> void: found.append(z)
	EventBus.zombie_spawned.connect(listener)
	sp._spawn_from_entry({"id": id, "affix": "", "row": row, "spawn_pos": Vector2(x, GridManager.GRID_START_Y + (row + 0.5) * GridManager.CELL_SIZE.y)})
	EventBus.zombie_spawned.disconnect(listener)
	assert(found.size() == 1)
	found[0].set_process(false)
	return found[0]
