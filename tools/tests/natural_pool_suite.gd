extends RefCounted


static func run(r: Node) -> void:
	var dr := DataRegistry
	ZombieNaturalPool.set_test_override(0)
	r.call("_ok", not ZombieNaturalPool.expanded() and ZombieNaturalPool.ORIGINAL_IDS.size() == 25 and ("giga_gargantuar" in ZombieNaturalPool.ORIGINAL_IDS), "POOL-1: classic regular PvZ1 allowlist")
	var legal := true
	for data in dr.query_zombies_by_tags(["common", "aquatic", "mist_night", "frostbite_cave", "pansidong", "rainforest", "chinese_garden"], 999):
		legal = legal and (ZombieNaturalPool.is_original(data.zombie_id) or (data.zombie_id in ZombieNaturalPool.EXTRA_DEFAULT_IDS))
	r.call("_ok", legal and dr.get_zombie("canal_diver") != null and dr.get_all_zombie_ids().has("pansidong_queen"), "POOL-2: natural query restricted to default pool while registry and console catalog full")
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
					var eid := str(e["id"])
					if bool(e.get("boss", false)):
						checks = checks and ZombieNaturalPool.allows_boss(eid)
						bosses = bosses and eid == str(n.wave_mod.get("boss_id"))
					else:
						checks = checks and ZombieNaturalPool.allows(eid)
				for p in n.zombie_preview:
					var pid := str(p["id"])
					preview = preview and (ZombieNaturalPool.allows_boss(pid) if bool(p.get("is_boss", false)) else ZombieNaturalPool.allows(pid))
	r.call("_ok", checks and bosses and preview, "POOL-3: 540 actual generated normal/elite/boss nodes use default roster and authored bosses")
	var travel_ok := true
	for i in range(40):
		RunData.run_seed = 731 + i
		TravelRunService.set_state(RunData, {"active": true, "round": i + 1, "scene_id": "pool_canal"})
		var n := TravelRoundDirector.build_round_node(RunData, dr)
		for e in n.spawn_entries:
			var eid := str(e["id"])
			travel_ok = travel_ok and (ZombieNaturalPool.allows_boss(eid) if bool(e.get("boss", false)) else ZombieNaturalPool.allows(eid))
		for e in n.zombie_preview:
			var pid := str(e["id"])
			travel_ok = travel_ok and (ZombieNaturalPool.allows_boss(pid) if bool(e.get("is_boss", false)) else ZombieNaturalPool.allows(pid))
	TravelRunService.set_state(RunData, {})
	r.call("_ok", travel_ok, "POOL-3B: 40 travel rounds/preview use default roster and authored bosses")
	var old := MapNode.new()
	old.act_index = 2; old.col = 8; old.node_type = MapNode.NodeType.BOSS
	old.wave_mod = {"boss_id": "football", "boss_variant_id": "a1_football_captain", "boss_name": "old"}
	old.spawn_entries = [{"id":"football","boss":true},{"id":"canal_diver","golden":true},{"id":"frost_bucket"},{"id":"peashooter_zombie"},{"id":"flag","wave_lead":true}]
	old.zombie_preview = [{"id":"football","is_boss":true}]
	ZombieNaturalPool.sanitize_node(old)
	var restored := true
	for e in old.spawn_entries:
		var eid := str(e["id"])
		restored = restored and (ZombieNaturalPool.allows_boss(eid) if bool(e.get("boss", false)) else ZombieNaturalPool.allows(eid))
	r.call("_ok", restored and str(old.wave_mod["boss_id"]) == "baiguling_banner" and str(old.wave_mod["boss_variant_id"]) == "a3_baiguling_marshal" and old.zombie_preview.size() >= 3, "POOL-4: old blueprint replaces removed boss with authored boss and filters custom escorts")
	var q := ZombieQueueBuilder.build_spawn_queue([{"id":"canal_lifeguard"},{"id":"night_sprinter"},{"id":"flag","wave_lead":true}], 3, 0, {}, DifficultyConfig.get_tier("normal"), 1, 2.0, -1.0, RunData)
	var queue_ok := true
	for e in q["queue"]: queue_ok = queue_ok and ZombieNaturalPool.allows(str(e["id"]))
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
	var garden_ids: Array[String] = ["garden_official", "garden_lantern", "garden_fire_breather", "garden_face_changer", "garden_stilt_walker", "garden_tanghulu", "garden_taiji"]
	var garden_ok := true
	for gid in garden_ids:
		garden_ok = garden_ok and ZombieNaturalPool.allows(gid)
	r.call("_ok", not ZombieNaturalPool.expanded() and not ZombieNaturalPool.allows("canal_netter") and ZombieNaturalPool.allows("baiguling_skull") and ZombieNaturalPool.allows("baiguling_banner") and ZombieNaturalPool.allows("baiguling_acolyte") and ZombieNaturalPool.allows("baiguling_lord") and ZombieNaturalPool.allows("canal_diver") and ZombieNaturalPool.allows("canal_lifeguard") and ZombieNaturalPool.allows("canal_harpooner") and ZombieNaturalPool.allows("canal_sailor") and garden_ok, "POOL-7: classic pool blocks non-default extended zombies while allowing 4 baiguling + 4 canal + 7 garden zombies")
	ZombieNaturalPool.set_test_override(-1)
	var manual := CheatPanel.execute_command("pool classic")
	RunData.reset_run()
	var still_classic := not ZombieNaturalPool.expanded()
	var restored_mode := CheatPanel.execute_command("pool all")
	var config := ConfigFile.new()
	var saved := config.load(ZombieNaturalPool.CONFIG_PATH) == OK and bool(config.get_value("spawn", "expanded", false))
	r.call("_ok", still_classic and saved and manual.contains("原版") and restored_mode.contains("扩展"), "POOL-7B: actual console switch persists across run reset, explicit restore only")
	CheatPanel.execute_command("pool classic")
	ZombieNaturalPool.set_test_override(0)
	await _test_classic_variety_and_ui(r, dr)
	_test_chinese_garden_integration(r, dr)
	_test_act1_pacing_and_garden_gate(r, dr)
	await _test_stage1_bucket_rules(r, dr)
	_test_bucket_screendoor_rates(r, dr)
	ZombieNaturalPool.set_test_override(1)
	r.call("_ok", ZombieNaturalPool.allows("pansidong_queen") and ZombieNaturalPool.allows("canal_netter") and ZombieNaturalPool.allows("gatling_zombie"), "POOL-8: explicit expanded mode restores the whole catalog")
	# Leave historical full-catalog regression mode enabled, so existing design tests retain their intended scope.


static func _test_classic_variety_and_ui(r: Node, dr: Node) -> void:
	var presets := ["standard", "roof", "ice_lanes", "pool_canal", "graves", "chinese_garden"]
	var diffs := ["casual", "normal", "hard", "nightmare"]
	var th: ThemeData = dr.get_theme("day_frontyard") as ThemeData
	var rng := RandomNumberGenerator.new()
	var variety_ok := true
	var guard_ok := true
	var pacing_ok := true
	var first_err := ""
	var sample_act3_node: MapNode = null
	var min_a2 := 999
	var min_a3 := 999
	var max_a1_early := 0
	for act in [1, 2, 3]:
		for pi in range(presets.size()):
			var preset := str(presets[pi])
			for di in range(diffs.size()):
				var diff := str(diffs[di])
				var cols := [1, 3, 6, 12] if act == 1 else [1, 2, 3, 4, 6, 12]
				for col in cols:
					rng.seed = 202612 + act * 10000 + pi * 1000 + di * 100 + col
					var n := MapNode.new()
					n.col = col
					n.node_type = MapNode.NodeType.BOSS if col == 12 else (MapNode.NodeType.ELITE if col == 4 else MapNode.NodeType.BATTLE)
					n.set_meta(SeasonMapDirector.META_TERRAIN_PRESET, preset)
					MapEncounterBuilder.populate_node_blueprint(n, th, rng, diff, act)
					var seen: Dictionary = {}
					var prev_ids: Dictionary = {}
					for p in n.zombie_preview:
						prev_ids[str(p["id"])] = true
					var rules := n.wave_mod.get("spawn_rank_rules", {}) as Dictionary
					var budget := int(n.wave_mod.get("rank_budget", 0))
					var total_spent := 0
					var high_spent := 0
					var elite_spent := 0
					var elite_count := 0
					for e in n.spawn_entries:
						var zid := str(e["id"])
						seen[zid] = true
						if act == 1 and col <= 1 and zid in ["gargantuar", "zomboni", "catapult", "bobsled"]:
							variety_ok = false
							if first_err == "": first_err = "A1C%d illegal %s" % [col, zid]
						if act == 1 and zid in ["gargantuar", "zomboni", "catapult", "bobsled"] and not bool(e.get("boss", false)):
							variety_ok = false
							if first_err == "": first_err = "A1C%d early %s" % [col, zid]
						if act == 2 and col <= 3 and zid == "gargantuar" and not bool(e.get("boss", false)):
							variety_ok = false
							if first_err == "": first_err = "A2C%d early garg" % col
						if act == 2 and col <= 2 and zid == "catapult" and not bool(e.get("boss", false)):
							variety_ok = false
							if first_err == "": first_err = "A2C%d early catapult" % col
						if preset == "roof" and zid == "digger":
							variety_ok = false
							if first_err == "": first_err = "A%dC%d roof digger" % [act, col]
						if preset != "pool_canal" and zid == "dolphin_rider" and not WaterTestFixture.is_planned_water_row(n,e):
							variety_ok = false
							if first_err == "": first_err = "A%dC%d dry dolphin" % [act, col]
						if bool(e.get("boss", false)) or not e.has("spawn_rank"):
							continue
						var zd: ZombieData = dr.get_zombie(zid) as ZombieData
						var rk := int(e["spawn_rank"])
						var ax := str(e.get("affix", ""))
						var amt := maxi(8, zd.threat_cost) + (0 if ax == "" else (16 if ax in SpawnBudgetGuard.HIGH_AFFIX else 10))
						total_spent += amt
						if rk >= 2: high_spent += amt
						if rk == 3:
							elite_count += 1
							elite_spent += amt
					if seen.size() != prev_ids.size():
						variety_ok = false
						if first_err == "": first_err = "preview mismatch A%dC%d" % [act, col]
					if act == 1 and col <= 2:
						max_a1_early = maxi(max_a1_early, seen.size())
					if act == 2 and preset != "flooded_yard":
						min_a2 = mini(min_a2, seen.size())
						if seen.size() < 10:
							variety_ok = false
							if first_err == "": first_err = "A2C%d %s/%s only %d kinds: %s" % [col, preset, diff, seen.size(), str(seen.keys())]
					if act == 3 and preset != "flooded_yard":
						min_a3 = mini(min_a3, seen.size())
						if seen.size() < 20:
							variety_ok = false
							if first_err == "": first_err = "A3C%d %s/%s only %d kinds: %s" % [col, preset, diff, seen.size(), str(seen.keys())]
						if sample_act3_node == null and seen.size() >= 20:
							sample_act3_node = n
					if not rules.is_empty():
						var b_ok := total_spent <= budget and high_spent <= floori(budget * 0.72) and elite_spent <= floori(budget * float(rules["share"])) and elite_count <= int(rules["total"])
						if not b_ok:
							guard_ok = false
							if first_err == "": first_err = "budget A%dC%d %s/%s %d/%d high=%d elite=%d(%d/%d)" % [act, col, preset, diff, total_spent, budget, high_spent, elite_spent, elite_count, int(rules["total"])]
					var batches := WaveBatchSplitter.split_entries(n.spawn_entries, n.sub_waves)
					var majors := WaveBatchSplitter.get_major_wave_indices(n.sub_waves)
					for bi in range(batches.size()):
						for e in batches[bi]:
							var rk := int(e.get("spawn_rank", -1))
							if bi == 0 and rk >= 2:
								pacing_ok = false
								if first_err == "": first_err = "A%dC%d wave0 rank %d" % [act, col, rk]
							if majors.size() >= 2 and bi <= 1 and str(e.get("id", "")) == "gargantuar" and not bool(e.get("boss", false)):
								pacing_ok = false
								if first_err == "": first_err = "A%dC%d early wave %d garg" % [act, col, bi]
	r.call("_ok", variety_ok, "POOL-9: classic Act2>=10 (%d min), Act3>=20 (%d min), A1<=2 max=%d, terrain/timing legal" % [min_a2, min_a3, max_a1_early], first_err)
	r.call("_ok", guard_ok and pacing_ok, "POOL-10: classic variety nodes satisfy paid budgets, wave0 T0/T1 and late gargantuar pacing", first_err)
	var insp := MapNodeInspector.new()
	r.add_child(insp)
	await r.get_tree().process_frame
	var ui_ok := sample_act3_node != null
	if sample_act3_node != null:
		sample_act3_node.is_available = true
		insp.inspect_node(sample_act3_node, false, true)
		var ibtn := insp.get_node_or_null(BattleZombieIntelRenderer.INTEL_BTN_NAME) as Button
		var intel_ov := BattleZombieIntelOverlay.open(r, sample_act3_node)
		await r.get_tree().process_frame
		var ov_ok := intel_ov != null and intel_ov._grid.get_child_count() == sample_act3_node.zombie_preview.size() and intel_ov._grid.get_child_count() >= 20
		if intel_ov != null: intel_ov.queue_free()
		var grid_ok := insp._zombie_grid.get_child_count() == BattleZombieIntelRenderer.SIDEBAR_PREVIEW_LIMIT and ibtn != null and ibtn.visible and ov_ok
		var chooser := SeedChooserOverlay.open_for_node(r, sample_act3_node, Callable(), true)
		await r.get_tree().process_frame
		var box := chooser.get("_zombie_box") as Control
		var box_ok := box != null and box.get_child_count() == sample_act3_node.zombie_preview.size() and box.get_child_count() >= 20
		chooser.queue_free()
		ui_ok = grid_ok and box_ok
	insp.queue_free()
	await r.get_tree().process_frame
	r.call("_ok", ui_ok, "POOL-11: inspector & seed chooser render full 20+ classic roster without truncation")
	_test_hard_elite_boss_scaling(r, dr, th)


static func _test_hard_elite_boss_scaling(r: Node, dr: Node, th: ThemeData) -> void:
	var scale_ok := true
	var detail := ""
	for act in [2, 3]:
		for col in [4, 12]:
			var rng_nb := RandomNumberGenerator.new(); rng_nb.seed = 40000 + act * 100 + col
			var rng_hb := RandomNumberGenerator.new(); rng_hb.seed = 40000 + act * 100 + col
			var rng_el := RandomNumberGenerator.new(); rng_el.seed = 40000 + act * 100 + col
			var rng_bs := RandomNumberGenerator.new(); rng_bs.seed = 40000 + act * 100 + col
			var nb := MapNode.new(); nb.col = col; nb.node_type = MapNode.NodeType.BATTLE
			var hb := MapNode.new(); hb.col = col; hb.node_type = MapNode.NodeType.BATTLE
			var el := MapNode.new(); el.col = col; el.node_type = MapNode.NodeType.ELITE
			var bs := MapNode.new(); bs.col = col; bs.node_type = MapNode.NodeType.BOSS
			MapEncounterBuilder.populate_node_blueprint(nb, th, rng_nb, "normal", act)
			MapEncounterBuilder.populate_node_blueprint(hb, th, rng_hb, "hard", act)
			MapEncounterBuilder.populate_node_blueprint(el, th, rng_el, "normal", act)
			MapEncounterBuilder.populate_node_blueprint(bs, th, rng_bs, "normal", act)
			var r_nb := nb.wave_mod["spawn_rank_rules"] as Dictionary
			var r_hb := hb.wave_mod["spawn_rank_rules"] as Dictionary
			var r_el := el.wave_mod["spawn_rank_rules"] as Dictionary
			var r_bs := bs.wave_mod["spawn_rank_rules"] as Dictionary
			var has_boss_unit := false
			for be in bs.spawn_entries:
				if bool(be.get("boss", false)):
					has_boss_unit = true
					break
			var ok_case := (
				int(hb.wave_mod["rank_budget"]) > int(nb.wave_mod["rank_budget"])
				and int(el.wave_mod["rank_budget"]) > int(nb.wave_mod["rank_budget"])
				and int(bs.wave_mod["rank_budget"]) > int(nb.wave_mod["rank_budget"])
				and float(bs.wave_mod.get("count_mult", 1.0)) > 1.34
				and has_boss_unit
				and int(r_hb["total"]) > int(r_nb["total"])
				and int(r_el["total"]) > int(r_nb["total"])
				and int(r_bs["total"]) >= int(r_el["total"])
				and float(r_hb["share"]) > float(r_nb["share"])
				and float(r_el["share"]) > float(r_nb["share"])
				and float(r_bs["share"]) >= float(r_el["share"])
				and float(r_bs["icd"]) < float(r_nb["icd"])
			)
			var min_req := 10 if act == 2 else 20
			for node_chk in [nb, hb, el, bs]:
				var ids: Dictionary = {}
				for p in (node_chk as MapNode).zombie_preview:
					ids[str(p["id"])] = true
				ok_case = ok_case and ids.size() >= min_req
			if not ok_case:
				scale_ok = false
				if detail == "":
					detail = "A%dC%d nb=%d/%d/%.2f hb=%d/%d/%.2f el=%d/%d/%.2f bs=%d/%d/%.2f" % [
						act, col,
						int(nb.wave_mod["rank_budget"]), int(r_nb["total"]), float(r_nb["share"]),
						int(hb.wave_mod["rank_budget"]), int(r_hb["total"]), float(r_hb["share"]),
						int(el.wave_mod["rank_budget"]), int(r_el["total"]), float(r_el["share"]),
						int(bs.wave_mod["rank_budget"]), int(r_bs["total"]), float(r_bs["share"]),
					]
	r.call("_ok", scale_ok, "POOL-12: hard, elite & boss scale strictly above normal battle while keeping variety floors", detail)


static func _test_chinese_garden_integration(r: Node, dr: Node) -> void:
	var garden_ids: Array[String] = ["garden_official", "garden_lantern", "garden_fire_breather", "garden_face_changer", "garden_stilt_walker", "garden_tanghulu", "garden_taiji"]
	var bg_ok := dr.call("get_battle_map", "chinese_garden") != null
	for tod in ["day", "dusk", "night"]:
		var res := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_day.jpg", tod, "chinese_garden")
		bg_ok = bg_ok and str(res.get("path", "")).ends_with("lawn_chinese_garden.jpg")
	var bag_ok := true
	for si in range(4):
		var found := false
		for ent in SeasonMapDirector.get_map_bag_weights(si):
			if str(ent.get("preset", "")) == "chinese_garden":
				found = true
		bag_ok = bag_ok and found
	var map_seen := false
	for act_i in [1, 2, 3]:
		for sd in range(12):
			var mp := MapGenerator.generate_run_map("day_frontyard", 7700 + act_i * 100 + sd, "normal", act_i, {"deck": []})
			for l_v in mp:
				for n_v in (l_v as Array):
					if n_v is MapNode and (n_v as MapNode).terrain_preset == "chinese_garden":
						map_seen = true
	var th := dr.call("get_theme", "day_frontyard") as ThemeData
	var seen_a1: Dictionary = {}
	var seen_a23: Dictionary = {}
	var seen_tr: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	for sd in range(24):
		rng.seed = 8100 + sd
		for col in [7, 8, 9, 10]:
			var n1 := MapNode.new(); n1.col = col; n1.node_type = MapNode.NodeType.BATTLE
			n1.set_meta(SeasonMapDirector.META_TERRAIN_PRESET, "chinese_garden")
			MapEncounterBuilder.populate_node_blueprint(n1, th, rng, "normal", 1)
			for e in n1.spawn_entries:
				var eid := str(e.get("id", ""))
				if eid in garden_ids: seen_a1[eid] = true
		for act_i in [2, 3]:
			var n2 := MapNode.new(); n2.col = 5; n2.node_type = MapNode.NodeType.BATTLE
			n2.set_meta(SeasonMapDirector.META_TERRAIN_PRESET, "chinese_garden")
			MapEncounterBuilder.populate_node_blueprint(n2, th, rng, "normal", act_i)
			for e in n2.spawn_entries:
				var eid2 := str(e.get("id", ""))
				if eid2 in garden_ids: seen_a23[eid2] = true
		RunData.run_seed = 9200 + sd
		TravelRunService.set_state(RunData, {"active": true, "round": 6 + sd, "scene_id": "chinese_garden"})
		var nt := TravelRoundDirector.build_round_node(RunData, dr)
		for e in nt.spawn_entries:
			var eidt := str(e.get("id", ""))
			if eidt in garden_ids: seen_tr[eidt] = true
	TravelRunService.set_state(RunData, {})
	var mig_seen := false
	var mig_rng := RandomNumberGenerator.new(); mig_rng.seed = 20261225
	for _mi in range(40):
		for sc in TravelSceneCatalog.roll_migration_choices("sun_frontyard", null, 3, mig_rng):
			if str(sc.get("id", "")) == "chinese_garden":
				mig_seen = true
	var detail := "bg=%s bag=%s map=%s mig=%s a1=%d/7 a23=%d/7 tr=%d/7" % [str(bg_ok), str(bag_ok), str(map_seen), str(mig_seen), seen_a1.size(), seen_a23.size(), seen_tr.size()]
	r.call("_ok", bg_ok and bag_ok and map_seen and mig_seen and seen_a1.size() == 7 and seen_a23.size() == 7 and seen_tr.size() == 7,
		"POOL-13: chinese_garden map/bg/season bags/travel migration and all 7 garden zombies spawn naturally", detail)


static func _test_act1_pacing_and_garden_gate(r: Node, _dr: Node) -> void:
	var terrain_ok := true
	var species_ok := true
	var budget_ok := true
	var detail := ""
	for sd in range(20):
		var mp := MapGenerator.generate_run_map("day_frontyard", 9500 + sd, "normal", 1, {"deck": []})
		for l_i in range(1, mp.size()):
			for n_v in (mp[l_i] as Array):
				var mn := n_v as MapNode
				if mn == null or not mn.is_combat_node():
					continue
				if mn.col <= 6 and mn.terrain_preset == "chinese_garden":
					terrain_ok = false
					if detail == "": detail = "cg_early sd=%d col=%d" % [sd, mn.col]
				if mn.col <= 3 and mn.terrain_preset in ["pool_canal", "roof", "chinese_garden"]:
					terrain_ok = false
					if detail == "": detail = "preset_early sd=%d col=%d %s" % [sd, mn.col, mn.terrain_preset]
				var kind_cnt := 0
				for p in mn.zombie_preview:
					if str((p as Dictionary).get("id", "")) != "yeti_treasure":
						kind_cnt += 1
				var max_k := 99
				if mn.col == 1: max_k = 5
				elif mn.col == 2: max_k = 5
				elif mn.col == 3 and mn.node_type == MapNode.NodeType.BATTLE: max_k = 6
				elif mn.col in [4, 5] and mn.node_type == MapNode.NodeType.BATTLE: max_k = 7
				elif mn.col >= 7 and mn.col <= 10 and mn.node_type == MapNode.NodeType.BATTLE: max_k = 8
				if kind_cnt > max_k:
					species_ok = false
					var ids_dbg: Array[String] = []
					for p_d in mn.zombie_preview: ids_dbg.append(str((p_d as Dictionary).get("id", "")))
					if detail == "": detail = "kinds sd=%d col=%d t=%d tod=%s mod=%s preset=%s k=%d>%d %s" % [sd, mn.col, mn.node_type, mn.time_of_day, str(mn.wave_mod.get("id", "")), mn.terrain_preset, kind_cnt, max_k, str(ids_dbg)]
				var rb := int(mn.wave_mod.get("rank_budget", 0))
				var mid := str(mn.wave_mod.get("id", ""))
				if mn.col == 1 and (rb > 145 or mn.sub_waves != 4):
					budget_ok = false
					if detail == "": detail = "c1 sd=%d rb=%d sw=%d" % [sd, rb, mn.sub_waves]
				elif mn.col == 2 and mn.node_type == MapNode.NodeType.BATTLE and (rb < 175 or rb > 195 or mn.sub_waves != 4 or mid == "horde"):
					budget_ok = false
					if detail == "": detail = "c2 sd=%d rb=%d sw=%d mod=%s" % [sd, rb, mn.sub_waves, mid]
				elif mn.col == 3 and mn.node_type == MapNode.NodeType.BATTLE and (rb < 220 or rb > 255 or mn.sub_waves != 4 or mid == "horde"):
					budget_ok = false
					if detail == "": detail = "c3 sd=%d rb=%d sw=%d mod=%s" % [sd, rb, mn.sub_waves, mid]
				elif mn.col == 4 and mn.node_type == MapNode.NodeType.BATTLE and (rb < 290 or mn.sub_waves != 5):
					budget_ok = false
					if detail == "": detail = "c4 sd=%d rb=%d sw=%d" % [sd, rb, mn.sub_waves]
	r.call("_ok", terrain_ok and species_ok and budget_ok,
		"POOL-14: Act1 terrain gate (cg>=7, pool/roof>=4), smooth species cap & budget/wave ramp across 20 maps",
		"ter=%s sp=%s bud=%s %s" % [str(terrain_ok), str(species_ok), str(budget_ok), detail])

	var gzd: ZombieData = DataRegistry.get_zombie("giga_gargantuar")
	var bzd: ZombieData = DataRegistry.get_zombie("basic")
	var gdata_ok := gzd != null and is_equal_approx(gzd.max_health, 6000.0) and is_equal_approx(gzd.speed, 20.0) and gzd.threat_cost == 180 and gzd.trait_id == "gargantuar_smash"
	var gsf := ZombieVisualAssets.get_zombie_frames("giga_gargantuar")
	var ganim_ok := gsf != null and gsf.get_frame_count("walk") == 10 and gsf.get_frame_count("walk_alt") == 10 and gsf.get_frame_count("eat") == 9 and gsf.get_frame_count("smash") == 9 and gsf.get_frame_count("smash_alt") == 9 and gsf.get_frame_count("throw") == 9 and gsf.get_frame_count("die") == 10
	var gdf := ZombieVisualAssets.get_death_frames("giga_gargantuar")
	var gdie_ok := gdf != null and gdf.has_animation("die") and not gdf.has_animation("lost_head_walk") and not gdf.has_animation("head_drop")
	var ggate_ok := EncounterSquadCatalog.get_zombie_level_cap("giga_gargantuar", 1, true) == 0 and EncounterSquadCatalog.get_zombie_level_cap("giga_gargantuar", 2, true) == 0 and EncounterSquadCatalog.get_zombie_level_cap("giga_gargantuar", 3, false) == 1 and EncounterSquadCatalog.get_zombie_level_cap("giga_gargantuar", 3, true) == 2
	var g_act2_pool := TowerActConfig.filter_act_zombie_pool([bzd, gzd], 2, 6, "day", false)
	var g_act3_pool := TowerActConfig.filter_act_zombie_pool([bzd, gzd], 3, 6, "day", false)
	var gpool_ok := (not (gzd in g_act2_pool)) and (gzd in g_act3_pool) and not EncounterSquadCatalog._is_zombie_legal(gzd, 2, 6, "day", false) and EncounterSquadCatalog._is_zombie_legal(gzd, 3, 6, "day", false)
	var gimp_ok := false
	var gps := load("res://scenes/zombies/giga_gargantuar.tscn") as PackedScene
	if gps != null and gzd != null:
		var gnode := gps.instantiate() as ZombieBase
		gnode.setup(gzd)
		gnode.position = Vector2(700.0, 300.0)
		var heavy_ok := ZombieControlHelper.is_heavy_or_vehicle(gnode)
		gnode.current_health = 4000.0
		ZombieSiegeTraits.on_damaged(gnode, "gargantuar_smash", "normal")
		var no_early_throw := not bool(gnode.trait_state.get("imp_thrown", false))
		gnode.current_health = 3000.0
		ZombieSiegeTraits.on_damaged(gnode, "gargantuar_smash", "normal")
		var half_throw := bool(gnode.trait_state.get("imp_thrown", false))
		gimp_ok = heavy_ok and no_early_throw and half_throw
		gnode.free()
	r.call("_ok", gdata_ok and ganim_ok and gdie_ok and ggate_ok and gpool_ok and gimp_ok,
		"POOL-15: PvZ1 giga_gargantuar (6000 HP, 7 anims, Act3 gate, 50% HP imp throw)",
		"data=%s anim=%s die=%s gate=%s pool=%s imp=%s" % [str(gdata_ok), str(ganim_ok), str(gdie_ok), str(ggate_ok), str(gpool_ok), str(gimp_ok)])


static func _test_stage1_bucket_rules(r: Node, dr: Node) -> void:
	var th: ThemeData = dr.call("get_theme", "day_frontyard") as ThemeData
	var bzd: ZombieData = dr.call("get_zombie", "bucket") as ZombieData
	var expected_caps := {"casual": 1, "normal": 2, "hard": 2, "nightmare": 3}
	var spawn_ok := true
	var late_ok := true
	var not_elite_ok := bzd != null and ZombieSpawnRanks.classify(bzd) == ZombieSpawnRanks.Rank.T2
	var detail := ""
	for diff_id in ["casual", "normal", "hard", "nightmare"]:
		for sd in range(10):
			var rng := RandomNumberGenerator.new()
			rng.seed = 31000 + sd * 17 + diff_id.hash()
			var n := MapNode.new()
			n.col = 1
			n.node_type = MapNode.NodeType.BATTLE
			MapEncounterBuilder.populate_node_blueprint(n, th, rng, diff_id, 1)
			var b_count := 0
			var rules := n.wave_mod.get("spawn_rank_rules", {}) as Dictionary
			if int(rules.get("total", -1)) != 0 or int(n.wave_mod.get("rank_elite_spent", -1)) != 0:
				not_elite_ok = false
				if detail == "": detail = "rules_elite %s" % diff_id
			for e in n.spawn_entries:
				if str(e.get("id", "")) == "bucket":
					b_count += 1
					if int(e.get("spawn_rank", -1)) != 2 or bool(e.get("boss", false)):
						not_elite_ok = false
						if detail == "": detail = "bucket_rank=%s" % str(e.get("spawn_rank", -1))
			if b_count != int(expected_caps[diff_id]):
				spawn_ok = false
				if detail == "": detail = "%s sd=%d buckets=%d!=%d" % [diff_id, sd, b_count, int(expected_caps[diff_id])]
			var prev_found := false
			for p in n.zombie_preview:
				if str(p.get("id", "")) == "bucket":
					prev_found = true
					var badge := BattleZombieIntelRenderer.get_tier_badge(p, bzd)
					var f_bkt := BattleZombieIntelRenderer.classify_filter_bucket(p, bzd)
					if str(p.get("rank_label", "")) != "T2 强化" or bool(p.get("is_boss", false)) or str(badge.get("text", "")) != "" or f_bkt != "special":
						not_elite_ok = false
						if detail == "": detail = "prev_elite=%s badge=%s f=%s" % [str(p.get("rank_label", "")), str(badge.get("text", "")), f_bkt]
			if not prev_found:
				spawn_ok = false
				if detail == "": detail = "missing_preview %s" % diff_id
			var batches := WaveBatchSplitter.split_entries(n.spawn_entries, n.sub_waves)
			var late_lo := maxi(1, batches.size() - 2)
			var late_buckets := 0
			for bi in range(batches.size()):
				for be in (batches[bi] as Array):
					if str((be as Dictionary).get("id", "")) == "bucket":
						if bi < late_lo:
							late_ok = false
							if detail == "": detail = "%s sd=%d early_bucket w=%d/%d" % [diff_id, sd, bi, batches.size()]
						else:
							late_buckets += 1
			if late_buckets != b_count:
				late_ok = false
				if detail == "": detail = "%s sd=%d lost_bucket %d/%d" % [diff_id, sd, late_buckets, b_count]
	var life_ok := false
	RunData.start_brain_run("ocd", ["wallnut"], "day_frontyard", "normal", 9821)
	var gm := await r.call("_spawn_game") as GameManager
	if gm != null:
		gm.zombie_spawner.set_process(false)
		gm.lives = 4
		RunData.run_lives = 4
		var bps := load("res://scenes/zombies/bucket.tscn") as PackedScene
		var bz := bps.instantiate() as ZombieBase
		bz.setup(bzd)
		bz.position = Vector2(50.0, 300.0)
		gm.add_child(bz)
		bz.call("_reach_house")
		life_ok = (gm.lives == 3 and RunData.run_lives == 3)
		await r.call("_free_game", gm)
	RunData.reset_run()
	r.call("_ok", spawn_ok and late_ok and not_elite_ok and life_ok,
		"POOL-16: Stage 1 spawns buckets only in final 2 waves, T2 non-elite, house breach costs 1 life",
		"spawn=%s late=%s not_elite=%s life=%s %s" % [str(spawn_ok), str(late_ok), str(not_elite_ok), str(life_ok), detail])


static func _test_bucket_screendoor_rates(r: Node, dr: Node) -> void:
	var th: ThemeData = dr.call("get_theme", "day_frontyard") as ThemeData
	var rng := RandomNumberGenerator.new()
	var ratios_ok := true
	var a1c2_ok := false
	var a2_sd_full := true
	var detail := ""
	for spec: Array in [[1, 6], [2, 5], [2, 10], [3, 3], [3, 8]]:
		var act := int(spec[0])
		var col := int(spec[1])
		var c_sum := 0; var b_sum := 0; var s_sum := 0
		for sd in range(30):
			rng.seed = 95000 + act * 1000 + col * 100 + sd
			var n := MapNode.new()
			n.col = col
			n.node_type = MapNode.NodeType.BATTLE
			MapEncounterBuilder.populate_node_blueprint(n, th, rng, "normal", act)
			var hs := false
			for e in n.spawn_entries:
				var zid := str(e.get("id", ""))
				if zid == "cone": c_sum += 1
				elif zid == "bucket": b_sum += 1
				elif zid == "screendoor": s_sum += 1; hs = true
			if act == 2 and not hs:
				a2_sd_full = false
		var b_r := float(b_sum) / maxf(1.0, float(c_sum))
		var s_r := float(s_sum) / maxf(1.0, float(c_sum))
		if b_r < 0.55 or b_r >= 1.0 or s_r < 0.50 or s_r >= 1.0:
			ratios_ok = false
			if detail == "": detail = "A%dC%d b=%.2f s=%.2f" % [act, col, b_r, s_r]
	var a1c2_hits := 0
	for sd in range(15):
		rng.seed = 97000 + sd
		var n2 := MapNode.new()
		n2.col = 2
		n2.node_type = MapNode.NodeType.BATTLE
		MapEncounterBuilder.populate_node_blueprint(n2, th, rng, "normal", 1)
		for e in n2.spawn_entries:
			if str(e.get("id", "")) == "bucket":
				a1c2_hits += 1
				break
	a1c2_ok = a1c2_hits >= 10
	r.call("_ok", ratios_ok and a1c2_ok and a2_sd_full,
		"POOL-17: bucket & screendoor spawn just below cone across Acts 1-3, A1C2 unlocks bucket, A2 screendoor bypasses mech_cap",
		"ratios=%s a1c2=%d/15 a2_sd_full=%s %s" % [str(ratios_ok), a1c2_hits, str(a2_sd_full), detail])
