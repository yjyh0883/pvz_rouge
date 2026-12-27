extends RefCounted
class_name MapTopologyHelper

## 《杀戮尖塔》式平面无交叉拓扑骨架与分支多样性助手（无 Autoload 直接引用）


static func build_planar_skeleton(total_steps: int, num_lanes: int, rng: RandomNumberGenerator) -> Dictionary:
	var active_lanes: Array = []
	for _i in range(total_steps + 1):
		active_lanes.append([])
	var edges: Array = []
	for _i in range(total_steps):
		edges.append([])

	# 首层固定 3 个入口，必含顶道(0)与底道(num_lanes - 1)，确保全图纵向展开不偏科
	var mid_lane := 1 if rng.randf() < 0.5 else maxi(1, num_lanes - 2)
	var l1_lanes: Array[int] = [0, mid_lane, num_lanes - 1]
	l1_lanes.sort()

	# 5 条平面漫步路径从首层展开（不交叉地逐层扩散）
	var walkers: Array[int] = [l1_lanes[0], l1_lanes[0], l1_lanes[1], l1_lanes[2], l1_lanes[2]]
	for layer in range(1, total_steps - 1):
		var le: Array[Vector2i] = []
		var occ_dst: Dictionary = {}
		var is_pre_rest := (layer == total_steps - 2)
		for w in range(walkers.size()):
			var u := walkers[w]
			var chosen := u
			var best_score := -1e9
			for d in [-1, 0, 1]:
				var v := clampi(u + d, 0, num_lanes - 1)
				if not edge_no_cross(le, u, v):
					continue
				var sc := rng.randf() * 2.5
				var e := Vector2i(u, v)
				if is_pre_rest:
					if not occ_dst.has(v) and occ_dst.size() < 2:
						sc += 18.0
					if v >= 1 and v <= num_lanes - 2:
						sc += 6.0
					if occ_dst.size() >= 3 and occ_dst.has(v):
						sc += 5.0
				else:
					if not occ_dst.has(v):
						sc += 30.0
					if v == 0 or v == num_lanes - 1:
						sc += 5.0
					if not (e in le):
						sc += 4.5
				if sc > best_score:
					best_score = sc
					chosen = v
			var picked_edge := Vector2i(u, chosen)
			if not (picked_edge in le):
				le.append(picked_edge)
			occ_dst[chosen] = true
			walkers[w] = chosen
		edges[layer] = le

	for layer in range(1, total_steps - 1):
		for ev in edges[layer]:
			var edge: Vector2i = ev
			if not (edge.x in active_lanes[layer]):
				active_lanes[layer].append(edge.x)
			if not (edge.y in active_lanes[layer + 1]):
				active_lanes[layer + 1].append(edge.y)
	for layer in range(1, total_steps):
		active_lanes[layer].sort()

	_ensure_forks_and_merges(active_lanes, edges, total_steps, rng)
	return {"active_lanes": active_lanes, "edges": edges}


static func edge_no_cross(le: Array, u: int, v: int) -> bool:
	for ev in le:
		var e: Vector2i = ev
		if (u < e.x and v > e.y) or (u > e.x and v < e.y):
			return false
	return true


static func _ensure_forks_and_merges(active_lanes: Array, edges: Array, total_steps: int, rng: RandomNumberGenerator) -> void:
	var min_forks := maxi(4, int(round(float(total_steps) * 0.60)))
	var min_merges := maxi(3, int(round(float(total_steps) * 0.45)))
	for _attempt in range(36):
		var stats := count_forks_merges(edges, total_steps)
		var need_fork := int(stats["forks"]) < min_forks
		var need_merge := int(stats["merges"]) < min_merges
		if not need_fork and not need_merge:
			return
		var candidates: Array[Dictionary] = []
		for layer in range(1, total_steps - 1):
			var le: Array = edges[layer]
			if le.size() >= 6:
				continue
			var out_d: Dictionary = stats["out_deg"][layer]
			var in_d: Dictionary = stats["in_deg"][layer]
			for u_v in active_lanes[layer]:
				var u := int(u_v)
				for v_v in active_lanes[layer + 1]:
					var v := int(v_v)
					if absi(u - v) <= 1 and not (Vector2i(u, v) in le) and edge_no_cross(le, u, v):
						var prio := rng.randf()
						if need_fork and int(out_d.get(u, 0)) == 1:
							prio += 8.0
						if need_merge and int(in_d.get(v, 0)) == 1:
							prio += 8.0
						candidates.append({"layer": layer, "edge": Vector2i(u, v), "prio": prio})
		if candidates.is_empty():
			return
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["prio"]) > float(b["prio"]))
		var pick: Dictionary = candidates[0]
		edges[int(pick["layer"])].append(pick["edge"])


static func count_forks_merges(edges: Array, total_steps: int) -> Dictionary:
	var forks := 0
	var merges := 0
	var out_list: Array = []
	var in_list: Array = []
	for _i in range(total_steps):
		out_list.append({})
		in_list.append({})
	for layer in range(1, total_steps - 1):
		var out_deg: Dictionary = {}
		var in_deg: Dictionary = {}
		for ev in edges[layer]:
			var e: Vector2i = ev
			out_deg[e.x] = int(out_deg.get(e.x, 0)) + 1
			in_deg[e.y] = int(in_deg.get(e.y, 0)) + 1
		out_list[layer] = out_deg
		in_list[layer] = in_deg
		for k in out_deg:
			if int(out_deg[k]) >= 2:
				forks += 1
		for k in in_deg:
			if int(in_deg[k]) >= 2:
				merges += 1
	return {"forks": forks, "merges": merges, "out_deg": out_list, "in_deg": in_list}


static func enforce_sibling_diversity(map: Array, total_steps: int) -> void:
	for layer in range(1, total_steps - 2):
		for parent_v in map[layer]:
			var p := parent_v as MapNode
			if p == null or p.connected_nodes.size() < 2:
				continue
			var first_n := p.connected_nodes[0] as MapNode
			var t0 := int(first_n.node_type)
			var all_same := true
			for ci in range(1, p.connected_nodes.size()):
				var cn := p.connected_nodes[ci] as MapNode
				if cn == null or int(cn.node_type) != t0:
					all_same = false
					break
			if not all_same:
				continue
			if t0 == MapNode.NodeType.BATTLE:
				var picked: MapNode = null
				for ci in range(p.connected_nodes.size() - 1, 0, -1):
					var cn := p.connected_nodes[ci] as MapNode
					if cn != null and cn.col >= 2 and cn.col < total_steps - 1 and cn.node_type == MapNode.NodeType.BATTLE and MapPathBalanceHelper.max_parent_streak(map, cn, "event") == 0:
						picked = cn
						break
				if picked != null:
					picked.node_type = MapNode.NodeType.EVENT
			elif t0 == MapNode.NodeType.EVENT:
				var picked_b: MapNode = null
				for ci in range(p.connected_nodes.size() - 1, 0, -1):
					var cn := p.connected_nodes[ci] as MapNode
					if cn != null and cn.col >= 2 and cn.col < total_steps - 1 and cn.node_type == MapNode.NodeType.EVENT and MapPathBalanceHelper.max_parent_streak(map, cn, "combat") < 2:
						picked_b = cn
						break
				if picked_b != null:
					picked_b.node_type = MapNode.NodeType.BATTLE
			elif t0 in [MapNode.NodeType.ELITE, MapNode.NodeType.REST]:
				for ci in range(p.connected_nodes.size() - 1, 0, -1):
					var cn := p.connected_nodes[ci] as MapNode
					if cn != null and cn.col >= 2 and cn.col < total_steps - 1 and cn.col != MapGenerator.MID_TREASURE_LAYER and int(cn.node_type) == t0:
						cn.node_type = MapNode.NodeType.BATTLE if MapPathBalanceHelper.max_parent_streak(map, cn, "combat") < 2 else MapNode.NodeType.EVENT
						break
