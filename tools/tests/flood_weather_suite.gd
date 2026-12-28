extends RefCounted

const WATER_MAPS: Array[String] = ["flooded_yard", "roof_waterpark"]
const CLASSIC_WATER: Array[String] = ["duck_tube", "duck_cone", "duck_bucket", "dolphin_rider", "snorkel"]

static func run(r: Node) -> void:
	var rd := WaterTestFixture.start_run(r, 3307)
	_test_thresholds(r)
	_test_water_weather_policy(r)
	var samples := _test_generation(r)
	await _test_board_protection(r)
	for key: String in ["flood_rain", "flooded_yard", "roof_waterpark"]:
		var node := samples.get(key) as MapNode
		if node == null:
			r.call("_ok", false, "FW-REAL: missing generated sample " + key)
			continue
		await _test_real_battle(r, node, key)
	_test_rewards(r, rd, samples.get("roof_waterpark") as MapNode)
	rd.call("reset_run")
	await r.get_tree().process_frame
static func _test_water_weather_policy(r: Node) -> void:
	var legal := true; var dry_snow := false; var checked := 0
	for preset: String in WaterWeatherPolicy.WATER_PRESETS:
		for seed_idx in range(12):
			for season in [-1, 3]:
				var weather := WeatherCatalog.build_node_weather_plan(2, 7, MapNode.NodeType.BATTLE, preset, "day", RunRngService.derive_rng(8410+seed_idx,"wet_snow",season), "normal", season)
				for phase: Dictionary in weather.get("timeline", []): legal = legal and str(phase.get("primary","")) not in WaterWeatherPolicy.FROZEN_PRECIPITATION
				legal = legal and str(weather.get("primary","")) not in WaterWeatherPolicy.FROZEN_PRECIPITATION and "雪" not in str(weather.get("forecast_short",""))
				var dry := WeatherCatalog.build_node_weather_plan(2, 7, MapNode.NodeType.BATTLE, "ice_lanes", "day", RunRngService.derive_rng(8410+seed_idx,"wet_snow",season), "normal", season)
				dry_snow = dry_snow or str(dry.get("primary","")) in ["snow","blizzard"]
				checked += 1
	r.call("_ok",legal and dry_snow and checked==96,"WW-1: all 4 liquid presets exclude snow/blizzard/hail; dry ice lanes retain snow")
	var old := {"id":"snow","name":"纷飞降雪","primary":"snow","overlay":"none","forecast_short":"纷飞降雪","exp_mult":1.15,"timeline":[{"primary":"snow","overlay":"none","duration":23.0},{"primary":"blizzard","overlay":"none","duration":25.0},{"primary":"hail","overlay":"none","duration":30.0}]}
	var original := old.duplicate(true)
	var patched := WaterWeatherPolicy.sanitize(old,true,"day")
	var ok: bool = old==original and patched.get("primary")=="overcast" and patched.get("id")=="overcast" and patched.get("forecast_short")==WeatherCatalog.format_weather_title("overcast","none") and patched.get("timeline").size()==3 and float(patched.get("timeline")[1].get("duration"))==25.0
	for ph: Dictionary in patched.get("timeline"): ok=ok and ph.get("primary")=="overcast"
	r.call("_ok",ok and WaterWeatherPolicy.sanitize(old,false)==old,"WW-2: legacy snow timeline sanitized without mutating old forecast or dry maps")
	var winter_ok := true
	for ent: Dictionary in SeasonMapDirector.get_map_bag_weights(SeasonMapDirector.SEASON_WINTER):
		if str(ent.get("preset", "")) in WaterWeatherPolicy.WATER_PRESETS: winter_ok = false
	var ice_offer_blocked := true
	for ip: String in ["ice_lanes", "frost_basin", "frozen_lake"]:
		if FloodWeatherService.can_offer(2, 20, MapNode.NodeType.BATTLE, ip): ice_offer_blocked = false
	r.call("_ok", winter_ok and ice_offer_blocked, "WW-3: winter map bag excludes liquid water presets and flood rain excludes ice presets")


static func _test_thresholds(r: Node) -> void:
	var thresholds := [7, 13, 25]
	var valid := true; var deterministic := true
	for act in range(1,4):
		var floor_idx: int = thresholds[act-1]
		valid = valid and not FloodWeatherService.can_offer(act,floor_idx-1,MapNode.NodeType.BATTLE,"standard")
		valid = valid and FloodWeatherService.can_offer(act,floor_idx,MapNode.NodeType.BATTLE,"standard")
		valid = valid and not FloodWeatherService.can_offer(act,floor_idx,MapNode.NodeType.ELITE,"standard")
		valid = valid and not FloodWeatherService.can_offer(act,floor_idx,MapNode.NodeType.BATTLE,"graves")
		for num in range(12):
			var a := FloodWeatherService.build_plan(act,floor_idx,"standard",RunRngService.derive_rng(1000+num,"flood_test",act))
			var b := FloodWeatherService.build_plan(act,floor_idx,"standard",RunRngService.derive_rng(1000+num,"flood_test",act))
			deterministic = deterministic and a == b
			valid = valid and _plan_ok(a,act)
	r.call("_ok", valid, "FW-1: F7/F13/F25 weather gates, no elite/grave overlap, exact plan quotas and aquatic rates")
	r.call("_ok", deterministic, "FW-2: same campaign seed produces identical flood rows and puddles")

static func _plan_ok(plan: Dictionary, act: int) -> bool:
	var deep: Array = plan.get("deep_rows", [])
	var shallow: Array = plan.get("shallow_cells", [])
	var counts: bool = deep.size() >= [0,1,1][act-1] and deep.size() <= [1,1,2][act-1] and shallow.size() >= [2,3,4][act-1] and shallow.size() <= [3,5,6][act-1]
	var vals: bool = is_equal_approx(float(plan.get("spawn_rate",0.0)),float([0.10,0.15,0.20][act-1])) and is_equal_approx(float(plan.get("aquatic_speed_mult",1.0)),1.15 if act==3 else 1.10)
	var used: Dictionary = {}
	for raw: Variant in shallow:
		var cell := raw as Dictionary
		var row := int(cell.get("row",-1)); var col := int(cell.get("col",-1)); var k := Vector2i(col,row)
		if row < 0 or row>=5 or col<0 or col>=9 or row in deep or used.has(k): return false
		used[k]=true
	return counts and vals

static func _test_generation(r: Node) -> Dictionary:
	var samples: Dictionary = {}; var valid := true; var bypass := true; var stable := true; var spawn_ok := true; var observed := 0
	var counts_all := {"flood_rain":0,"flooded_yard":0,"roof_waterpark":0}
	for seed_idx in range(16):
		for act in range(1,4):
			var seed_val := 3307 + seed_idx * 17
			var map := MapGenerator.generate_run_map("day_frontyard",seed_val,"normal",act)
			var local_counts := {"flooded_yard":0,"roof_waterpark":0}
			for layer: Array in map:
				for n: MapNode in layer:
					if n.terrain_preset in WATER_MAPS:
						spawn_ok = spawn_ok and _spawn_plan_ok(n)
						local_counts[n.terrain_preset] += 1; counts_all[n.terrain_preset] += 1
						valid = valid and act >= 2 and n.node_type == MapNode.NodeType.BATTLE and not n.is_early_boss()
						if n.terrain_preset=="roof_waterpark": valid = valid and (act==3 or n.col>=7) and bool(n.wave_mod.get("waterpark_special",false))
						if not samples.has(n.terrain_preset): samples[n.terrain_preset]=n
						var safe_sibling := false
						for other: MapNode in layer:
							if other != n and other.is_combat_node() and not SeasonMapDirector.is_strong_mechanic_terrain(other.terrain_preset): safe_sibling = true
						bypass = bypass and safe_sibling
						for parent: MapNode in map[n.col-1]:
							if n in parent.connected_nodes:
								var alt := false
								for child: MapNode in parent.connected_nodes: alt = alt or child.terrain_preset not in WATER_MAPS
								bypass = bypass and alt
					if FloodWeatherService.is_flood_hazard(n.env_hazard):
						spawn_ok = spawn_ok and _spawn_plan_ok(n)
						counts_all["flood_rain"] += 1
						var plan := FloodWeatherService.get_plan(n.env_hazard)
						valid = valid and FloodWeatherService.can_offer(act,n.wave_num,n.node_type,n.terrain_preset,n.wave_mod) and _plan_ok(plan,act)
						if not samples.has("flood_rain") or (not plan.get("deep_rows",[]).is_empty() and FloodWeatherService.get_plan((samples["flood_rain"] as MapNode).env_hazard).get("deep_rows",[]).is_empty()): samples["flood_rain"]=n
			valid = valid and int(local_counts["flooded_yard"])<=1 and int(local_counts["roof_waterpark"])<=1
			if seed_idx < 3:
				stable = stable and _water_signature(map) == _water_signature(MapGenerator.generate_run_map("day_frontyard",seed_val,"normal",act))
			observed += 1
	r.call("_ok", valid and samples.size()==3, "FW-3: mainline water content generation, act restrictions and <=1 flooded map per act",str(counts_all))
	r.call("_ok", bypass, "FW-4: every water-special node has an alternate incoming route")
	r.call("_ok", stable and observed==48, "FW-5: deterministic route, plan and water spawn preview on same seed",str(counts_all))
	r.call("_ok",spawn_ok,"FW-5b: planned aquatic rates, classic-water-only IDs, correct deep lane and preview counts")
	return samples

static func _water_signature(map: Array) -> Array:
	var out: Array = []
	for layer: Array in map:
		for n: MapNode in layer:
			if n.terrain_preset in WATER_MAPS or FloodWeatherService.is_flood_hazard(n.env_hazard):
				out.append([n.node_id,n.terrain_preset,FloodWeatherService.get_plan(n.env_hazard),n.spawn_entries.duplicate(true)])
	return out

static func _spawn_plan_ok(n: MapNode) -> bool:
	var plan := FloodWeatherService.get_plan(n.env_hazard)
	var rows: Array = [0,1,2,3,4] if n.terrain_preset=="flooded_yard" else ([1,3] if n.terrain_preset=="roof_waterpark" else plan.get("deep_rows",[]))
	var rate := 1.0 if n.terrain_preset=="flooded_yard" else (0.40 if n.terrain_preset=="roof_waterpark" else float(plan.get("spawn_rate",0.0)))
	var eligible := 0; var aquatic := 0; var counts: Dictionary = {}
	for entry: Dictionary in n.spawn_entries:
		var zid := str(entry.get("id",""))
		if bool(entry.get("boss",false)) or zid in ["flag","balloon","yeti_treasure"]: continue
		eligible += 1
		if FloodSpawnHelper.is_planned_aquatic(entry):
			if zid not in CLASSIC_WATER or int(entry.get("row",-1)) not in rows: return false
			aquatic += 1; counts[zid]=int(counts.get(zid,0))+1
	var preview: Dictionary = {}
	for e: Dictionary in n.zombie_preview: preview[str(e.get("id",""))]=int(e.get("count",0))
	for zid in counts:
		if int(preview.get(zid,0)) != int(counts[zid]): return false
	return aquatic==(roundi(eligible*rate) if not rows.is_empty() else 0)

static func _test_board_protection(r: Node) -> void:
	WaterTestFixture.start_run(r,3311)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null: r.call("_ok",false,"FW-6: protection fixture created"); return
	var g := gm.grid_manager
	for row in range(5):
		for col in range(9): g.get_cell(row,col).set_terrain_type(TerrainRule.TerrainType.GRASS)
	var dr := r.get_node("/root/DataRegistry")
	var pea := dr.call("get_plant","peashooter") as PlantData
	var planted := WaterTestFixture.spawn_plant(gm,"peashooter",2,0,g)
	var hazard := {"id":"flood_rain","primary":"flood_rain","flood_plan":{"deep_rows":[2,4],"shallow_cells":[{"row":2,"col":0},{"row":1,"col":0}],"aquatic_speed_mult":1.10}}
	var rows := FloodWeatherService.apply_battle_plan(gm,hazard)
	var deep_ok := rows==[4] and g.get_terrain_at(2,0)==TerrainRule.TerrainType.GRASS and planted.is_active and g.get_terrain_at(4,3)==TerrainRule.TerrainType.WATER
	var soil := SoilEcologyService.new(); soil.reset(g)
	FloodWeatherService.tick_shallow_puddles(gm,soil,4.0,"flood_rain")
	var protected_ok := int(g.get_meta("flood_puddle_index",0))==1 and int(soil.get_cell_state(2,0).get("puddle_level",0))==0
	FloodWeatherService.tick_shallow_puddles(gm,soil,2.5,"flood_rain")
	var empty_warn := float(g.get_meta("flood_puddle_warned_at",-1.0))>=0.0 and soil.count_active_puddles()==0
	FloodWeatherService.tick_shallow_puddles(gm,soil,1.9,"flood_rain")
	var warned_before := soil.count_active_puddles()==0
	FloodWeatherService.tick_shallow_puddles(gm,soil,0.2,"flood_rain")
	r.call("_ok", deep_ok and protected_ok, "FW-6: deep row atomic skip and shallow puddle cannot overwrite existing plant")
	r.call("_ok", warned_before and empty_warn and soil.count_active_puddles()==1 and int(soil.get_cell_state(1,0).get("puddle_level",0))>=1 and g.can_place_at(1,0,pea), "FW-7: two-second puddle warning, shallow terrain remains plantable")
	await r.call("_free_game",gm)

static func _test_real_battle(r: Node, node: MapNode, key: String) -> void:
	var rd := WaterTestFixture.start_run(r,3313)
	rd.set("current_act",node.act_index);rd.call("ensure_map_initialized");rd.call("select_pending_node",node)
	var old_weather: Dictionary = node.env_hazard.duplicate(true)
	if key != "flood_rain": node.env_hazard = {"id":"snow","name":"纷飞降雪","primary":"snow","overlay":"none","timeline":[{"primary":"snow","overlay":"none","duration":24.0},{"primary":"blizzard","overlay":"none","duration":24.0}]}
	var arrival := RunTimeEncounter.at_arrival(rd,node)
	var same_plan := FloodWeatherService.get_plan(arrival.env_hazard)==FloodWeatherService.get_plan(node.env_hazard)
	var gm := await r.call("_spawn_game") as GameManager
	if gm==null: r.call("_ok",false,"FW-REAL: battle scene created "+key);return
	var g := gm.grid_manager
	if key != "flood_rain":
		var env := gm.environment_controller
		var correct: bool = arrival.env_hazard.get("primary")=="overcast" and env.current_primary=="overcast" and env.get_weather_state().get("next_primary")=="overcast" and not bool(env.get("_is_frost_theme"))
		# A debug or runtime force-transition cannot introduce snow to liquid maps either.
		env.force_transition_to("blizzard")
		r.call("_ok",correct and env.current_primary=="overcast","WW-REAL: actual wet scene/old forecast/forced transition " + key)
		node.env_hazard=old_weather
	var rows: Array = [0,1,2,3,4] if key=="flooded_yard" else ([1,3] if key=="roof_waterpark" else FloodWeatherService.get_plan(node.env_hazard).get("deep_rows",[]))
	var tiles_ok := true; var carriers_ok := true; var planting_ok := true
	var dr := r.get_node("/root/DataRegistry")
	var pea := dr.call("get_plant","peashooter") as PlantData
	for row in range(5):
		for col in range(9): tiles_ok = tiles_ok and ((g.get_terrain_at(row,col)==TerrainRule.TerrainType.WATER)==(row in rows))
		if row in rows:
			carriers_ok = carriers_ok and g.get_cell(row,0).has_carrier()
			planting_ok = planting_ok and g.can_place_at(row,0,pea)
	var raft_count := 0
	for p: Node in g.get_all_plants():
		if bool(p.get_meta("map_fallback_raft",false)): raft_count+=1
	var support_ok := gm.hud.get_node_or_null("TerrainSupportTray")==null and (raft_count==5 if key=="flooded_yard" else raft_count>0 or rows.is_empty())
	var planted := false
	gm.current_sun=999
	for card: PlantCard in gm.hud.plant_cards:
		if card.plant_data.plant_id!="peashooter": continue
		for row in range(5):
			for col in range(9):
				if not planted and g.can_place_at(row,col,pea):
					var before: int = int(rd.get("total_plants_placed")); gm.try_place_selected_at(Vector2i(col,row),card.slot_index);planted=int(rd.get("total_plants_placed"))>before
		if planted: break
	var visual_ok := true
	if key=="roof_waterpark": visual_ok=WaterUnitVisualHelper.is_waterpark_roof(g) and gm.background.texture.resource_path.contains("roof_waterpark")
	if key=="flooded_yard": visual_ok=FloodTerrainService.is_full_pool(g) and gm.background.texture.resource_path.contains("flooded_yard")
	r.call("_ok", same_plan and tiles_ok and carriers_ok and planting_ok and support_ok and planted and visual_ok,"FW-REAL: generated " + key + " actual battle rows/lilies/automatic rafts/valid land planting", "rows=%s tiles=%s carrier=%s placement=%s support=%s planted=%s visual=%s plan=%s" % [str(rows),str(tiles_ok),str(carriers_ok),str(planting_ok),str(support_ok),str(planted),str(visual_ok),str(same_plan)])
	await r.call("_free_game",gm)

static func _test_rewards(r: Node, rd: Node, node: MapNode) -> void:
	if node==null: r.call("_ok",false,"FW-8: roof reward sample");return
	var settle: Dictionary = {}; var again: Dictionary = {}
	WaterparkRewardService.grant(rd,node,settle)
	WaterparkRewardService.grant(rd,node,again)
	var items: Array = settle.get("waterpark_items",[])
	var good := items.size()==3 and again.is_empty()
	var picks: Dictionary = {}
	for item: Dictionary in items: picks[str(item.get("item_id",""))] = true
	good = good and picks.size()==3
	r.call("_ok",good,"FW-8: roof waterpark offers three legal bonus water items once",str(settle.keys()))
	if good:
		var old_path := RunSaveService.active_save_path
		RunSaveService.active_save_path = "user://flood_reward_test_%d.json" % Time.get_ticks_usec()
		rd.set("last_wave_settlement",settle)
		var moved := WaterparkRewardService.move_to_item(rd)
		var iid := str((items[0] as Dictionary).get("item_id",""))
		var picked := WaterparkRewardService.save_pick(rd,iid)
		var no_repeat := not WaterparkRewardService.save_pick(rd,iid)
		WaterparkRewardService.finish(rd)
		r.call("_ok",moved and picked and no_repeat and str(settle.get("waterpark_reward_stage",""))=="done" and iid in (rd.get("owned_items") as Array),"FW-9: bonus reward selection and duplicate-grant protection")
		SaveStorageHelper.remove_with_backup(RunSaveService.active_save_path);RunSaveService.active_save_path = old_path
	var owned: Array[String] = []
	for id: String in WaterparkRewardService.ITEM_IDS: owned.append(id);owned.append(id)
	rd.set("owned_items",owned)
	RunModifierHelper.set_mod(rd,"waterpark_reward_claims",{})
	var gold_before := int(rd.get("gold")); var fallback: Dictionary = {}
	WaterparkRewardService.grant(rd,node,fallback);WaterparkRewardService.grant(rd,node,{})
	r.call("_ok",int(fallback.get("waterpark_fallback_gold",0))==20 and int(rd.get("gold"))==gold_before+20 and not fallback.has("waterpark_items"),"FW-10: if three bonus items are unavailable grant +20G once")
