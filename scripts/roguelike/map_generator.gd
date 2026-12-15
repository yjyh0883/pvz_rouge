extends RefCounted
class_name MapGenerator

## 《杀戮尖塔》式平面无交叉分支/汇合 DAG 地图生成器
## 负责 8 层平面分叉与汇合拓扑生成及战场环境应用，战前具体蓝图交由 MapEncounterBuilder 填充

const TOTAL_STEPS := 7
const NUM_LANES := 4


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func generate_run_map(theme_id: String = "day_frontyard", seed_val: int = 0, difficulty_id: String = "normal", act_index: int = 1) -> Array:
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var skeleton := _build_planar_skeleton(rng)
	var active_lanes: Array = skeleton["active_lanes"]
	var edges_by_layer: Array = skeleton["edges"]
	var act_cfg := TowerActConfig.get_act(act_index)
	var map: Array = []
	var lane_lookup: Dictionary = {}

	var start := MapNode.new()
	start.node_type = MapNode.NodeType.START; start.node_id = "start"
	start.node_name = "%s · 起点" % str(act_cfg["short"])
	start.col = 0; start.row = 1; start.act_index = act_index; start.is_visited = true
	start.description = str(act_cfg["subtitle"])
	map.append([start])

	for layer in range(1, TOTAL_STEPS):
		var layer_nodes: Array = []
		for lane_v in active_lanes[layer]:
			var lane := int(lane_v)
			var n := MapNode.new()
			n.col = layer; n.row = lane; n.act_index = act_index
			n.node_id = "node_%d_%d" % [layer, lane]
			layer_nodes.append(n); lane_lookup[Vector2i(layer, lane)] = n
		map.append(layer_nodes)

	var boss := MapNode.new()
	boss.node_type = MapNode.NodeType.BOSS; boss.node_id = "boss"
	boss.col = TOTAL_STEPS; boss.row = 1; boss.act_index = act_index
	map.append([boss])

	for n1 in map[1]:
		start.connected_nodes.append(n1)
	for layer in range(1, TOTAL_STEPS - 1):
		var le: Array = edges_by_layer[layer]
		for ev in le:
			var edge: Vector2i = ev
			var src: MapNode = lane_lookup.get(Vector2i(layer, edge.x), null)
			var dst: MapNode = lane_lookup.get(Vector2i(layer + 1, edge.y), null)
			if src != null and dst != null and not (dst in src.connected_nodes):
				src.connected_nodes.append(dst)
		for src_node in map[layer]:
			src_node.connected_nodes.sort_custom(func(a: MapNode, b: MapNode) -> bool: return a.row < b.row)
	for n_last in map[TOTAL_STEPS - 1]:
		n_last.connected_nodes.append(boss)

	_assign_node_types(map, rng)
	var dr := _get_data_registry()
	var theme: ThemeData = dr.call("get_theme", theme_id) as ThemeData if dr else null
	for layer in range(1, map.size()):
		for node in map[layer]:
			MapEncounterBuilder.populate_node_blueprint(node, theme, rng, difficulty_id, act_index)

	return map


static func _build_planar_skeleton(rng: RandomNumberGenerator) -> Dictionary:
	var active_lanes: Array = []
	for _i in range(TOTAL_STEPS + 1):
		active_lanes.append([])
	var edges: Array = []
	for _i in range(TOTAL_STEPS):
		edges.append([])

	var l1_count := rng.randi_range(2, 3)
	var lane_pool: Array[int] = [0, 1, 2, 3]
	lane_pool.shuffle()
	var l1_lanes: Array[int] = []
	for i in range(l1_count):
		l1_lanes.append(lane_pool[i])
	l1_lanes.sort()

	var walkers: Array[int] = []
	for i in range(4):
		walkers.append(l1_lanes[i % l1_lanes.size()])

	for layer in range(1, TOTAL_STEPS - 1):
		var le: Array[Vector2i] = []
		for w in range(walkers.size()):
			var u := walkers[w]
			var dirs: Array[int] = [-1, 0, 1]
			for i in range(dirs.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp := dirs[i]; dirs[i] = dirs[j]; dirs[j] = tmp
			var chosen := u
			for d in dirs:
				var v := clampi(u + d, 0, NUM_LANES - 1)
				if _edge_no_cross(le, u, v):
					chosen = v
					break
			var edge := Vector2i(u, chosen)
			if not (edge in le):
				le.append(edge)
			walkers[w] = chosen
		edges[layer] = le

	for layer in range(1, TOTAL_STEPS - 1):
		for ev in edges[layer]:
			var edge: Vector2i = ev
			if not (edge.x in active_lanes[layer]):
				active_lanes[layer].append(edge.x)
			if not (edge.y in active_lanes[layer + 1]):
				active_lanes[layer + 1].append(edge.y)
	for layer in range(1, TOTAL_STEPS):
		active_lanes[layer].sort()

	_ensure_forks_and_merges(active_lanes, edges, rng)
	return {"active_lanes": active_lanes, "edges": edges}


static func _edge_no_cross(le: Array, u: int, v: int) -> bool:
	for ev in le:
		var e: Vector2i = ev
		if (u < e.x and v > e.y) or (u > e.x and v < e.y):
			return false
	return true


static func _ensure_forks_and_merges(active_lanes: Array, edges: Array, rng: RandomNumberGenerator) -> void:
	for _attempt in range(12):
		var stats := _count_forks_merges(edges)
		if int(stats["forks"]) >= 2 and int(stats["merges"]) >= 2:
			return
		var candidates: Array[Dictionary] = []
		for layer in range(1, TOTAL_STEPS - 1):
			var le: Array = edges[layer]
			for u_v in active_lanes[layer]:
				var u := int(u_v)
				for v_v in active_lanes[layer + 1]:
					var v := int(v_v)
					if absi(u - v) <= 1 and not (Vector2i(u, v) in le) and _edge_no_cross(le, u, v):
						candidates.append({"layer": layer, "edge": Vector2i(u, v)})
		if candidates.is_empty():
			return
		var pick: Dictionary = candidates[rng.randi() % candidates.size()]
		edges[int(pick["layer"])].append(pick["edge"])


static func _count_forks_merges(edges: Array) -> Dictionary:
	var forks := 0
	var merges := 0
	for layer in range(1, TOTAL_STEPS - 1):
		var out_deg: Dictionary = {}
		var in_deg: Dictionary = {}
		for ev in edges[layer]:
			var e: Vector2i = ev
			out_deg[e.x] = int(out_deg.get(e.x, 0)) + 1
			in_deg[e.y] = int(in_deg.get(e.y, 0)) + 1
		for k in out_deg:
			if int(out_deg[k]) >= 2:
				forks += 1
		for k in in_deg:
			if int(in_deg[k]) >= 2:
				merges += 1
	return {"forks": forks, "merges": merges}


static func _assign_node_types(map: Array, rng: RandomNumberGenerator) -> void:
	for n in map[1]:
		n.node_type = MapNode.NodeType.BATTLE

	var l2: Array = map[2]
	for n in l2:
		var r := rng.randf()
		n.node_type = MapNode.NodeType.BATTLE if r < 0.50 else (MapNode.NodeType.EVENT if r < 0.80 else MapNode.NodeType.SHOP)
	if l2.size() >= 2:
		l2[0].node_type = MapNode.NodeType.BATTLE
		if l2[l2.size() - 1].node_type == MapNode.NodeType.BATTLE:
			l2[l2.size() - 1].node_type = MapNode.NodeType.EVENT if rng.randf() < 0.6 else MapNode.NodeType.SHOP

	var elite_count := 0
	var mid_anchor := false
	for layer in range(3, TOTAL_STEPS - 1):
		for n in map[layer]:
			var avoid_e := _has_parent_type(map[layer - 1], n, MapNode.NodeType.ELITE)
			var avoid_r := _has_parent_type(map[layer - 1], n, MapNode.NodeType.REST)
			var avoid_s := _has_parent_type(map[layer - 1], n, MapNode.NodeType.SHOP)
			var avoid_t := _has_parent_type(map[layer - 1], n, MapNode.NodeType.TREASURE)
			var roll := rng.randf()
			if roll < 0.34:
				n.node_type = MapNode.NodeType.BATTLE
			elif roll < 0.58 and not avoid_e:
				n.node_type = MapNode.NodeType.ELITE; elite_count += 1
			elif roll < 0.72:
				n.node_type = MapNode.NodeType.EVENT
			elif roll < 0.82 and not avoid_s:
				n.node_type = MapNode.NodeType.SHOP
				if layer == 3 or layer == 4:
					mid_anchor = true
			elif roll < 0.91 and not avoid_t:
				n.node_type = MapNode.NodeType.TREASURE
				if layer == 3 or layer == 4:
					mid_anchor = true
			else:
				n.node_type = MapNode.NodeType.BATTLE if avoid_r else MapNode.NodeType.REST

	if elite_count == 0 and map[4].size() > 0:
		map[4][rng.randi() % map[4].size()].node_type = MapNode.NodeType.ELITE
	mid_anchor = false
	for l_mid in [3, 4]:
		for mn in map[l_mid]:
			if mn.node_type == MapNode.NodeType.TREASURE or mn.node_type == MapNode.NodeType.SHOP:
				mid_anchor = true
	if not mid_anchor and map[3].size() > 0:
		map[3][rng.randi() % map[3].size()].node_type = MapNode.NodeType.TREASURE if rng.randf() < 0.5 else MapNode.NodeType.SHOP

	# Boss 前一层强制全员休整节点（回复大脑生命或核心植物升星）
	for n in map[TOTAL_STEPS - 1]:
		n.node_type = MapNode.NodeType.REST


static func _has_parent_type(prev_layer: Array, target: MapNode, t: int) -> bool:
	for p in prev_layer:
		if target in p.connected_nodes and p.node_type == t:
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
		var d := int(item["d"])
		if seen.has(cur) or d > max_depth:
			continue
		seen[cur] = true
		if d >= 1 and cur.is_combat_node():
			var hid := str(cur.env_hazard.get("id", "clear"))
			var fc := str(cur.env_hazard.get("forecast_short", ""))
			if (hid in ["fog", "light_fog", "fog_lightning", "haze_fog", "dense_fog"] or "雾" in fc) and not ("fog" in tags): tags.append("fog")
			if (hid in ["rain", "thunderstorm"] or "雨" in fc or "雷" in fc) and not ("rain" in tags): tags.append("rain")
			if (hid == "thunderstorm" or "雷" in fc) and not ("thunder" in tags): tags.append("thunder")
			if (hid == "hail" or "雹" in fc) and not ("hail" in tags): tags.append("hail")
			if (hid == "heatwave" or "酷暑" in fc) and not ("heat" in tags): tags.append("heat")
			if cur.terrain_preset == "ice_lanes" and not ("ice" in tags): tags.append("ice")
			if cur.time_of_day == "night" and not ("night" in tags): tags.append("night")
		for nxt in cur.connected_nodes:
			if nxt is MapNode:
				queue.append({"node": nxt, "d": d + 1})
	return tags


static func apply_node_environment(node: MapNode, background: TextureRect, grid_manager: GridManager, theme: ThemeData) -> float:
	if background != null:
		var act_cfg := TowerActConfig.get_act(node.act_index)
		var bg_path := str(act_cfg.get("bg_path", theme.background_path if theme != null else "res://assets/backgrounds/lawn_day.jpg"))
		var tint: Color = act_cfg.get("ambient_tint", theme.ambient_tint if theme != null else Color.WHITE) as Color
		if node.time_of_day == "night":
			bg_path = "res://assets/backgrounds/lawn_night.jpg"
			tint = Color(0.84, 0.88, 1.0, 1.0)
		elif node.time_of_day == "dusk":
			tint = tint * Color(1.0, 0.80, 0.64, 1.0)
		background.texture = VisualAssets.get_texture(bg_path)
		background.modulate = tint
	if grid_manager != null:
		grid_manager.apply_terrain_preset(node.terrain_preset, node.wave_mod)
	if node.time_of_day == "night": return 17.0
	if node.time_of_day == "dusk": return 12.5
	return 10.5
