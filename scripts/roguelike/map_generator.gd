extends RefCounted
class_name MapGenerator




const TOTAL_STEPS: = BalanceCurveService.LAYERS_PER_ACT
const NUM_LANES: = 4
const MID_TREASURE_LAYER: = 6


static func _get_data_registry() -> Node:
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null
static func generate_run_map(theme_id: String = "day_frontyard", seed_val: int = 0, difficulty_id: String = "normal", act_index: int = 1, opts: Dictionary = {}) -> Array:
	var rng: = RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var act_steps: = EndingRouteService.get_layers_for_act(act_index)
	var skeleton: = MapTopologyHelper.build_planar_skeleton(act_steps, NUM_LANES, rng)
	var active_lanes: Array = skeleton["active_lanes"]
	var edges_by_layer: Array = skeleton["edges"]
	var act_cfg: = TowerActConfig.get_act(act_index)
	var map: Array = []
	var lane_lookup: Dictionary = {}

	var start: = MapNode.new()
	start.node_type = MapNode.NodeType.START;start.node_id = "start"
	start.node_name = "%s · 起点" % str(act_cfg["short"])
	start.col = 0;start.row = 1;start.act_index = act_index;start.is_visited = true
	start.description = str(act_cfg["subtitle"])
	map.append([start])

	for layer in range(1, act_steps):
		var layer_nodes: Array = []
		for lane_v in active_lanes[layer]:
			var lane: = int(lane_v)
			var n: = MapNode.new()
			n.col = layer;n.row = lane;n.act_index = act_index
			n.node_id = "node_%d_%d" % [layer, lane]
			layer_nodes.append(n);lane_lookup[Vector2i(layer, lane)] = n
		map.append(layer_nodes)

	var boss: = MapNode.new()
	boss.node_type = MapNode.NodeType.BOSS;boss.node_id = "boss"
	boss.col = act_steps;boss.row = 1;boss.act_index = act_index
	map.append([boss])

	for n1 in map[1]:
		start.connected_nodes.append(n1)
	for layer in range(1, act_steps - 1):
		var le: Array = edges_by_layer[layer]
		for ev in le:
			var edge: Vector2i = ev
			var src: MapNode = lane_lookup.get(Vector2i(layer, edge.x), null)
			var dst: MapNode = lane_lookup.get(Vector2i(layer + 1, edge.y), null)
			if src != null and dst != null and not (dst in src.connected_nodes):
				src.connected_nodes.append(dst)
		for src_node in map[layer]:
			src_node.connected_nodes.sort_custom( func(a: MapNode, b: MapNode) -> bool: return a.row < b.row)
	for n_last in map[act_steps - 1]:
		n_last.connected_nodes.append(boss)

	var min_elites: = 2 + maxi(0, int(opts.get("extra_elites", 0)))
	if act_steps <= 6:
		_assign_compact_act_nodes(map)
	else:
		_assign_node_types(map, rng, act_index)
		MapTopologyHelper.enforce_sibling_diversity(map, act_steps)
		_ensure_min_elites(map, min_elites, act_index)
		var protected_elites: = _place_guaranteed_shops(map, rng, min_elites, act_index)
		MapPathBalanceHelper.enforce_path_balance(map, act_steps, MID_TREASURE_LAYER, protected_elites, min_elites)
	for n in map[act_steps - 1]: (n as MapNode).node_type = MapNode.NodeType.REST
	var dr: = _get_data_registry()
	var theme: ThemeData = dr.call("get_theme", theme_id) as ThemeData if dr else null
	var used_squads: Array[String] = []
	var boss_rng: = RunRngService.derive_rng(seed_val, "boss", act_index) if seed_val != 0 else rng
	var ev_rng: = RunRngService.derive_rng(seed_val, "events", act_index) if seed_val != 0 else rng
	var end_map_v: Variant = opts.get("ending_boss_variants", {})
	var end_bv: Dictionary = ((end_map_v as Dictionary).get(act_index, {}) as Dictionary) if (end_map_v is Dictionary and (end_map_v as Dictionary).has(act_index)) else (opts.get("ending_boss_variant", {}) as Dictionary)
	var bp_opts: = {
		"ascension": int(opts.get("ascension", 0)), 
		"boss_variant": end_bv if not end_bv.is_empty() else BossRosterCatalog.roll_boss_for_act(act_index, boss_rng, opts.get("seen_bosses", []) as Array), 
		"used_events": (opts.get("seen_events", []) as Array).duplicate(), 
		"event_chains": (opts.get("event_chains", {}) as Dictionary).duplicate(true), 
		"water_event_eligible": bool(opts.get("water_event_eligible", false)),
		"event_rng": ev_rng, 
		"seen_elites": [],
	}
	if not act_cfg.has("ending_route_id"):
		var s_idx: = int(opts.get("season_index", SeasonMapDirector.resolve_season_for_act(act_index)))
		var map_rng: = RunRngService.derive_rng(seed_val, "season_maps", act_index) if seed_val != 0 else rng
		SeasonMapDirector.assign_layer_maps(map, s_idx, map_rng, opts)
	var water_rng: RandomNumberGenerator = RunRngService.derive_rng(rng.seed, "water_special_maps", act_index)
	bp_opts["water_seed"] = rng.seed
	if WaterMapDirector.assign_special_presets(map, act_index, water_rng, opts.get("deck", [])) > 0: bp_opts["water_event_eligible"] = true
	FrozenLakeDirector.assign_hard_battle_nodes(map, act_index, RunRngService.derive_rng(rng.seed, "frozen_lake_maps", act_index), opts.get("deck", []))
	for layer in range(1, map.size()):
		for node in map[layer]:
			MapEncounterBuilder.populate_node_blueprint(node, theme, rng, difficulty_id, act_index, used_squads, bp_opts)
	return map
static func _assign_compact_act_nodes(map: Array) -> void :
	for n in map[1]: (n as MapNode).node_type = MapNode.NodeType.BATTLE
	if map.size() > 2:
		for i in range((map[2] as Array).size()):
			((map[2] as Array)[i] as MapNode).node_type = MapNode.NodeType.ELITE if i == 0 else MapNode.NodeType.EVENT
	if map.size() > 3:
		for i in range((map[3] as Array).size()):
			((map[3] as Array)[i] as MapNode).node_type = MapNode.NodeType.SHOP if i == 0 else MapNode.NodeType.BATTLE


static func _assign_node_types(map: Array, rng: RandomNumberGenerator, act_index: int = 1) -> void :
	for n in map[1]: n.node_type = MapNode.NodeType.BATTLE
	var l2: Array = map[2]
	for n in l2: n.node_type = MapNode.NodeType.BATTLE if rng.randf() < 0.6 else MapNode.NodeType.EVENT
	if l2.size() >= 2:
		l2[0].node_type = MapNode.NodeType.BATTLE
		if l2[l2.size() - 1].node_type == MapNode.NodeType.BATTLE: l2[l2.size() - 1].node_type = MapNode.NodeType.EVENT
	var elite_min: = CombatPoolHelper.get_elite_min_layer(act_index)
	var rest_min: = CombatPoolHelper.get_rest_min_layer()
	var elite_count: = 0
	for layer in range(3, TOTAL_STEPS - 1):
		if layer == MID_TREASURE_LAYER:
			for n in map[layer]: n.node_type = MapNode.NodeType.TREASURE
			continue
		for n in map[layer]:
			var avoid_e: = (layer < elite_min) or _has_parent_type(map[layer - 1], n, MapNode.NodeType.ELITE)
			var avoid_r: = (layer < rest_min) or _has_parent_type(map[layer - 1], n, MapNode.NodeType.REST) or (layer == TOTAL_STEPS - 2)
			var avoid_t: = _has_parent_type(map[layer - 1], n, MapNode.NodeType.TREASURE) or absi(layer - MID_TREASURE_LAYER) <= 1
			var avoid_ev: = MapPathBalanceHelper.max_parent_streak(map, n, "event") >= 1
			var avoid_cb: = MapPathBalanceHelper.max_parent_streak(map, n, "combat") >= 2 or MapPathBalanceHelper.max_parent_streak(map, n, "battle") >= 2
			var elite_thr: = 0.62 if layer < MID_TREASURE_LAYER else 0.7
			var roll: = rng.randf()
			if avoid_cb and not avoid_ev:
				if roll < 0.78: n.node_type = MapNode.NodeType.EVENT
				elif roll < 0.88 and not avoid_t: n.node_type = MapNode.NodeType.TREASURE
				else: n.node_type = MapNode.NodeType.EVENT if avoid_r else MapNode.NodeType.REST
			elif roll < 0.44:
				n.node_type = MapNode.NodeType.BATTLE
			elif roll < elite_thr and not avoid_e and not avoid_cb:
				n.node_type = MapNode.NodeType.ELITE;elite_count += 1
			elif roll < 0.84 and not avoid_ev:
				n.node_type = MapNode.NodeType.EVENT
			elif roll < 0.9 and not avoid_t:
				n.node_type = MapNode.NodeType.TREASURE
			elif not avoid_r:
				n.node_type = MapNode.NodeType.REST
			else:
				n.node_type = MapNode.NodeType.EVENT if (not avoid_ev and avoid_cb) else MapNode.NodeType.BATTLE


static func _ensure_min_elites(map: Array, min_elites: int, act_index: int = 1) -> void :
	var elite_min: = CombatPoolHelper.get_elite_min_layer(act_index)
	var elite_count: = 0
	for l_i in range(elite_min, TOTAL_STEPS - 1):
		if l_i == MID_TREASURE_LAYER: continue
		for mn_v in map[l_i]:
			if (mn_v as MapNode).node_type == MapNode.NodeType.ELITE: elite_count += 1
	var order: Array[int] = [4, 8, 9, 5, 7, 10]
	if elite_min >= 5:
		order = [5, 8, 9, 7, 10]
	for pass_i in range(2):
		while elite_count < min_elites:
			var promoted: = false
			for layer_i in order:
				if layer_i < elite_min or layer_i >= map.size() - 1 or layer_i == MID_TREASURE_LAYER: continue
				for mn_v in map[layer_i]:
					var mn: = mn_v as MapNode
					if mn != null and mn.node_type in [MapNode.NodeType.BATTLE, MapNode.NodeType.EVENT, MapNode.NodeType.REST]:
						if _has_parent_type(map[layer_i - 1], mn, MapNode.NodeType.ELITE) or _has_child_type(mn, MapNode.NodeType.ELITE): continue
						mn.node_type = MapNode.NodeType.ELITE;elite_count += 1;promoted = true;break
				if promoted: break
			if not promoted:
				if pass_i == 0: continue
				break


static func _place_guaranteed_shops(map: Array, rng: RandomNumberGenerator, min_elites: int = 2, act_index: int = 1) -> Dictionary:
	var protected: = _collect_protected_elites(map, min_elites, act_index)
	var s1: = _pick_shop_in_range(map, 3, MID_TREASURE_LAYER - 1, protected, null, rng)
	_pick_shop_in_range(map, MID_TREASURE_LAYER + 1, TOTAL_STEPS - 2, protected, s1, rng)
	return protected


static func _collect_protected_elites(map: Array, min_elites: int, act_index: int = 1) -> Dictionary:
	var prot: = {}
	var elite_min: = CombatPoolHelper.get_elite_min_layer(act_index)
	for layer in range(elite_min, TOTAL_STEPS - 1):
		if layer == MID_TREASURE_LAYER: continue
		for mn_v in map[layer]:
			var mn: = mn_v as MapNode
			if mn != null and mn.node_type == MapNode.NodeType.ELITE and prot.size() < min_elites:
				prot[mn] = true
	return prot


static func _pick_shop_in_range(map: Array, l_from: int, l_to: int, protected: Dictionary, avoid_node: MapNode, rng: RandomNumberGenerator) -> MapNode:
	var pool: Array[MapNode] = []
	for layer in range(l_from, l_to + 1):
		if layer >= map.size() - 1 or layer == MID_TREASURE_LAYER: continue
		for mn_v in map[layer]:
			var mn: = mn_v as MapNode
			if mn != null and not protected.has(mn) and mn != avoid_node and mn.node_type!=MapNode.NodeType.BOSS:
				pool.append(mn)
	if pool.is_empty(): return null
	for i in range(pool.size() - 1, 0, -1):
		var j: = rng.randi_range(0, i); var tmp: = pool[i];pool[i] = pool[j];pool[j] = tmp
	for mn in pool:
		var conn: = (avoid_node != null and ((mn in avoid_node.connected_nodes) or (avoid_node in mn.connected_nodes))) or _has_parent_type(map[mn.col - 1], mn, MapNode.NodeType.SHOP) or _has_child_type(mn, MapNode.NodeType.SHOP)
		if not conn:
			mn.node_type = MapNode.NodeType.SHOP;return mn
	pool[0].node_type = MapNode.NodeType.SHOP
	return pool[0]


static func _has_parent_type(prev_layer: Array, target: MapNode, t: int) -> bool:
	for p in prev_layer:
		if target in p.connected_nodes and p.node_type == t:
			return true
	return false


static func _has_child_type(node: MapNode, t: int) -> bool:
	for c in node.connected_nodes:
		if c is MapNode and (c as MapNode).node_type == t:
			return true
	return false


static func get_upcoming_counter_tags(from_node: MapNode, max_depth: int = 3) -> Array:
	var tags: Array = []
	if from_node == null:
		return tags
	var seen: Dictionary = {}
	var queue: Array = [{"node": from_node, "d": 0}]
	while not queue.is_empty():
		var item: Dictionary = queue.pop_front()
		var cur: MapNode = item["node"]
		var d: = int(item["d"])
		if seen.has(cur) or d > max_depth:
			continue
		seen[cur] = true
		if d >= 1 and cur.is_combat_node():
			var hid: = str(cur.env_hazard.get("id", "clear"))
			var fc: = str(cur.env_hazard.get("forecast_short", ""))
			if (hid in ["fog", "light_fog", "fog_lightning", "haze_fog", "dense_fog"] or "雾" in fc) and not ("fog" in tags): tags.append("fog")
			if (hid in ["rain", "thunderstorm", "flood_rain"] or "雨" in fc or "雷" in fc) and not ("rain" in tags): tags.append("rain")
			if (hid == "thunderstorm" or "雷" in fc) and not ("thunder" in tags): tags.append("thunder")
			if (hid == "hail" or "雹" in fc) and not ("hail" in tags): tags.append("hail")
			if (hid == "heatwave" or "酷暑" in fc) and not ("heat" in tags): tags.append("heat")
			if cur.terrain_preset in ["ice_lanes", "frozen_lake"] and not ("ice" in tags): tags.append("ice")
			if cur.terrain_preset == "frozen_lake" and not ("frozen_lake" in tags): tags.append("frozen_lake")
			if cur.terrain_preset == "flooded_yard" and not "full_water" in tags: tags.append("full_water")
			if cur.terrain_preset == "roof_waterpark":
				for wt: String in ["pool", "waterpark"]:
					if not wt in tags: tags.append(wt)
			if cur.env_hazard.has("flood_plan"):
				if not "flood" in tags: tags.append("flood")
				if not (FloodWeatherService.get_plan(cur.env_hazard).get("deep_rows", []) as Array).is_empty() and not "pool" in tags: tags.append("pool")
			var terrain_tag: = SeasonMapDirector.get_terrain_counter_tag(cur.terrain_preset)
			if terrain_tag != "" and not (terrain_tag in tags): tags.append(terrain_tag)
			var biome_tag: = BiomeEnvCatalog.get_node_counter_tag(cur)
			if biome_tag != "" and not (biome_tag in tags): tags.append(biome_tag)
			if cur.time_of_day == "night" and not ("night" in tags): tags.append("night")
			for mt_v in (cur.wave_mod.get("mechanic_tags", []) as Array):
				var mt: = str(mt_v)
				if mt != "" and not (mt in tags): tags.append(mt)
			for zp_v in cur.zombie_preview:
				var hm: = SquadPoolExtended.get_hard_mechanic(str((zp_v as Dictionary).get("id", "")), EncounterSquadCatalog.HARD_MECHANIC_OF)
				if hm != "" and not (hm in tags): tags.append(hm)
		for nxt in cur.connected_nodes:
			if nxt is MapNode:
				queue.append({"node": nxt, "d": d + 1})
	return tags


static func apply_node_environment(node: MapNode, background: TextureRect, grid_manager: GridManager, theme: ThemeData) -> float:
	if background != null:
		var act_cfg: = TowerActConfig.get_act(node.act_index)
		var travel_bg: = str(node.wave_mod.get("travel_bg_path", ""))
		var bg_path: = travel_bg if travel_bg != "" else str(act_cfg.get("bg_path", theme.background_path if theme != null else "res://assets/backgrounds/lawn_day.jpg"))
		var base_tint: Color = act_cfg.get("ambient_tint", theme.ambient_tint if theme != null else Color.WHITE) as Color
		if node.wave_mod.has("travel_tint"):
			base_tint = SceneBackgroundCatalog.parse_tint(node.wave_mod.get("travel_tint"), base_tint)
		var visual_tod: String = "night" if bool(node.get_meta("clock_night_visual", false)) else node.time_of_day
		var resolved: = SceneBackgroundCatalog.resolve_background(bg_path, visual_tod, node.terrain_preset, base_tint)
		background.texture = VisualAssets.get_texture(str(resolved["path"]))
		background.modulate = resolved["tint"] as Color
	if grid_manager != null:
		grid_manager.apply_terrain_preset(node.terrain_preset, node.wave_mod)
	if str(node.wave_mod.get("id", "")) in ["conveyor", "wallnut_bowling"]: return 0.0
	return 0.0 if bool(node.get_meta("clock_night_visual", false)) else RunTimeService.get_sun_interval(node.time_of_day)
