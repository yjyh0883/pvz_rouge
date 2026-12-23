extends RefCounted


static func run(r: Node) -> void:
	var dr := DataRegistry
	ZombieNaturalPool.set_test_override(0)
	r.call("_ok", not ZombieNaturalPool.expanded() and ZombieNaturalPool.ORIGINAL_IDS.size() == 24, "POOL-1: classic regular PvZ1 allowlist")
	var legal := true
	for data in dr.query_zombies_by_tags(["common", "aquatic", "mist_night", "frostbite_cave", "pansidong", "rainforest"], 999):
		legal = legal and ZombieNaturalPool.is_original(data.zombie_id)
	r.call("_ok", legal and dr.get_zombie("canal_diver") != null and dr.get_all_zombie_ids().has("pansidong_queen"), "POOL-2: natural query restricted but registry and console catalog full")
	var rng := RandomNumberGenerator.new()
	var checks := true
	var bosses := true
	var preview := true
	for i in range(60):
		rng.seed = i + 124
		for act in range(1, 4):
			for spec: Array in [[1,MapNode.NodeType.BATTLE],[4,MapNode.NodeType.ELITE],[8,MapNode.NodeType.BOSS]]:
				var n := MapNode.new()
				n.col = spec[0]; n.node_type = spec[1]
				n.set_meta(SeasonMapDirector.META_TERRAIN_PRESET, "pool_canal")
				MapEncounterBuilder.populate_node_blueprint(n, dr.get_theme("day_frontyard"), rng, "normal", act)
				checks = checks and not n.spawn_entries.is_empty()
				for e in n.spawn_entries:
					checks = checks and ZombieNaturalPool.is_original(str(e["id"]))
					if bool(e.get("boss", false)):
						bosses = bosses and str(e["id"]) == str(n.wave_mod.get("boss_id"))
				for p in n.zombie_preview:
					preview = preview and ZombieNaturalPool.is_original(str(p["id"]))
	r.call("_ok", checks and bosses and preview, "POOL-3: 540 actual generated normal/elite/boss nodes and previews are original-only")
	var travel_ok := true
	for i in range(40):
		RunData.run_seed = 731 + i
		TravelRunService.set_state(RunData, {"active": true, "round": i + 1, "scene_id": "pool_canal"})
		var n := TravelRoundDirector.build_round_node(RunData, dr)
		for e in n.spawn_entries:
			travel_ok = travel_ok and ZombieNaturalPool.is_original(str(e["id"]))
		for e in n.zombie_preview:
			travel_ok = travel_ok and ZombieNaturalPool.is_original(str(e["id"]))
	TravelRunService.set_state(RunData, {})
	r.call("_ok", travel_ok, "POOL-3B: 40 travel rounds/preview original-only")
	var old := MapNode.new()
	old.act_index = 2; old.col = 8; old.node_type = MapNode.NodeType.BOSS
	old.wave_mod = {"boss_id": "pansidong_queen", "boss_variant_id": "a2_spider_queen", "boss_name": "old", "boss_skill_config_path": "res://resources/boss/a2_spider_queen.tres"}
	old.spawn_entries = [{"id":"pansidong_queen","boss":true},{"id":"canal_diver","golden":true},{"id":"frost_bucket"},{"id":"peashooter_zombie"},{"id":"flag","wave_lead":true}]
	old.zombie_preview = [{"id":"pansidong_queen"}]
	ZombieNaturalPool.sanitize_node(old)
	var restored := true
	for e in old.spawn_entries: restored = restored and ZombieNaturalPool.is_original(str(e["id"]))
	r.call("_ok", restored and str(old.wave_mod["boss_id"]) == str(old.spawn_entries[0]["id"]) and str(old.wave_mod["boss_variant_id"]) != "a2_spider_queen" and old.zombie_preview.size() >= 3, "POOL-4: old blueprint replaces custom boss, escorts, variants and preview without deleting level")
	var q := ZombieQueueBuilder.build_spawn_queue([{"id":"canal_lifeguard"},{"id":"night_sprinter"},{"id":"flag","wave_lead":true}], 3, 0, {}, DifficultyConfig.get_tier("normal"), 1, 2.0, -1.0, RunData)
	var queue_ok := true
	for e in q["queue"]: queue_ok = queue_ok and ZombieNaturalPool.is_original(str(e["id"]))
	r.call("_ok", queue_ok and not q["queue"].is_empty(), "POOL-5: old waves filtered at actual queue")
	RunData.start_brain_run("ocd", ["wallnut"], "day_frontyard", "normal", 9812)
	var gm := await r.call("_spawn_game") as GameManager
	if gm != null:
		var sp := gm.zombie_spawner
		sp.set_process(false)
		var before := gm.get_tree().get_nodes_in_group("zombies").size()
		var result := CheatPanel.execute_command("spawn canal_diver 2 1")
		var found := false
		for v in gm.get_tree().get_nodes_in_group("zombies"):
			var z := v as ZombieBase
			if z != null and z.zombie_data != null and z.zombie_data.zombie_id == "canal_diver" and z.row == 1: found = true
		r.call("_ok", found and gm.get_tree().get_nodes_in_group("zombies").size() == before + 1 and result.contains("canal_diver"), "POOL-6: F8 console summons exact extended zombie and chosen land row")
		await r.call("_free_game",gm)
	else:
		r.call("_ok", false, "POOL-6: battle startup")
	RunData.reset_run()
	r.call("_ok", not ZombieNaturalPool.expanded() and not ZombieNaturalPool.allows("canal_harpooner"), "POOL-7: a new run does not restore expansion")
	ZombieNaturalPool.set_test_override(-1)
	var manual := CheatPanel.execute_command("pool classic")
	RunData.reset_run()
	var still_classic := not ZombieNaturalPool.expanded()
	var restored_mode := CheatPanel.execute_command("pool all")
	var config := ConfigFile.new()
	var saved := config.load(ZombieNaturalPool.CONFIG_PATH) == OK and bool(config.get_value("spawn", "expanded", false))
	r.call("_ok", still_classic and saved and manual.contains("原版") and restored_mode.contains("扩展"), "POOL-7B: actual console switch persists across run reset, explicit restore only")
	CheatPanel.execute_command("pool classic")
	ZombieNaturalPool.set_test_override(1)
	r.call("_ok", ZombieNaturalPool.allows("pansidong_queen") and ZombieNaturalPool.allows("canal_harpooner") and ZombieNaturalPool.allows("gatling_zombie"), "POOL-8: explicit expanded mode restores the whole catalog")
	# Leave historical full-catalog regression mode enabled, so existing design tests retain their intended scope.
