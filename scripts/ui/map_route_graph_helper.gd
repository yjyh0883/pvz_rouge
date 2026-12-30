extends RefCounted
class_name MapRouteGraphHelper

## 远征路线图纯图拓扑分析与单路径资源范围预估（零 Autoload 静态引用）

const TRACKED_TYPES: Array[int] = [
	MapNode.NodeType.SHOP,
	MapNode.NodeType.REST,
	MapNode.NodeType.TREASURE,
	MapNode.NodeType.ELITE,
]
const TRACKED_LABELS: Dictionary = {
	MapNode.NodeType.SHOP: "商店",
	MapNode.NodeType.REST: "营地",
	MapNode.NodeType.TREASURE: "宝箱",
	MapNode.NodeType.ELITE: "精英",
}
const TRACKED_COLORS: Dictionary = {
	MapNode.NodeType.SHOP: Color(0.95, 0.78, 0.24),
	MapNode.NodeType.REST: Color(0.42, 0.86, 0.56),
	MapNode.NodeType.TREASURE: Color(0.62, 0.84, 0.98),
	MapNode.NodeType.ELITE: Color(0.96, 0.56, 0.22),
}


static func collect_reachable(root_node: MapNode) -> Dictionary:
	var seen: Dictionary = {}
	if root_node == null:
		return seen
	var queue: Array[MapNode] = [root_node]
	while not queue.is_empty():
		var cur: MapNode = queue.pop_front()
		if cur == null or seen.has(cur):
			continue
		seen[cur] = true
		for nxt_v in cur.connected_nodes:
			var nxt: MapNode = nxt_v as MapNode
			if nxt != null and not seen.has(nxt):
				queue.append(nxt)
	return seen


static func collect_ancestors(target_node: MapNode, map_data: Array) -> Dictionary:
	var seen: Dictionary = {}
	if target_node == null or map_data.is_empty():
		return seen
	var rev_adj: Dictionary = {}
	for layer_v in map_data:
		for src_v in (layer_v as Array):
			var src: MapNode = src_v as MapNode
			if src == null:
				continue
			for dst_v in src.connected_nodes:
				var dst: MapNode = dst_v as MapNode
				if dst == null:
					continue
				if not rev_adj.has(dst):
					var arr: Array[MapNode] = []
					rev_adj[dst] = arr
				(rev_adj[dst] as Array).append(src)
	var queue: Array[MapNode] = [target_node]
	while not queue.is_empty():
		var cur: MapNode = queue.pop_front()
		if cur == null or seen.has(cur):
			continue
		seen[cur] = true
		if not rev_adj.has(cur):
			continue
		for prev_v in (rev_adj[cur] as Array):
			var prev_n: MapNode = prev_v as MapNode
			if prev_n != null and not seen.has(prev_n):
				queue.append(prev_n)
	return seen


static func compute_min_steps(from_node: MapNode, target_node: MapNode) -> int:
	if from_node == null or target_node == null:
		return -1
	if from_node == target_node:
		return 0
	var dist: Dictionary = {from_node: 0}
	var queue: Array[MapNode] = [from_node]
	while not queue.is_empty():
		var cur: MapNode = queue.pop_front()
		var d: int = int(dist[cur])
		for nxt_v in cur.connected_nodes:
			var nxt: MapNode = nxt_v as MapNode
			if nxt == null or dist.has(nxt):
				continue
			if nxt == target_node:
				return d + 1
			dist[nxt] = d + 1
			queue.append(nxt)
	return -1


static func branch_reaches_target(branch_root: MapNode, target_node: MapNode) -> bool:
	if branch_root == null or target_node == null:
		return false
	return collect_reachable(branch_root).has(target_node)


static func compute_scout_corridor(cur: MapNode, target: MapNode, map_data: Array, reachable_from_cur: Dictionary) -> Dictionary:
	var is_reach: bool = target != null and reachable_from_cur.has(target)
	var prefix: Dictionary = {}
	var downstream: Dictionary = {}
	var corridor: Dictionary = {}
	if is_reach:
		var ancestors: Dictionary = collect_ancestors(target, map_data)
		for nv in ancestors:
			if reachable_from_cur.has(nv):
				prefix[nv] = true
				corridor[nv] = true
		downstream = collect_reachable(target)
		for dv in downstream:
			corridor[dv] = true
	return {
		"reachable": is_reach,
		"prefix": prefix,
		"downstream": downstream,
		"corridor": corridor,
		"steps": compute_min_steps(cur, target) if is_reach else -1,
	}


static func compute_route_resource_ranges(start_node: MapNode, map_data: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if start_node == null or map_data.is_empty():
		return out
	var downstream: Dictionary = collect_reachable(start_node)
	var dp_min: Dictionary = {}
	var dp_max: Dictionary = {}
	for layer_i in range(map_data.size() - 1, -1, -1):
		for nv in (map_data[layer_i] as Array):
			var u: MapNode = nv as MapNode
			if u == null or not downstream.has(u):
				continue
			var has_child: bool = false
			var mins: Dictionary = {}
			var maxs: Dictionary = {}
			for nxt_v in u.connected_nodes:
				var v: MapNode = nxt_v as MapNode
				if v == null or not downstream.has(v) or not dp_min.has(v):
					continue
				var v_min: Dictionary = dp_min[v] as Dictionary
				var v_max: Dictionary = dp_max[v] as Dictionary
				for t: int in TRACKED_TYPES:
					var add: int = 1 if int(v.node_type) == t else 0
					var c_min: int = int(v_min[t]) + add
					var c_max: int = int(v_max[t]) + add
					if not has_child:
						mins[t] = c_min
						maxs[t] = c_max
					else:
						mins[t] = mini(int(mins[t]), c_min)
						maxs[t] = maxi(int(maxs[t]), c_max)
				has_child = true
			if not has_child:
				for t: int in TRACKED_TYPES:
					mins[t] = 0
					maxs[t] = 0
			dp_min[u] = mins
			dp_max[u] = maxs
	if not dp_min.has(start_node):
		return out
	var s_min: Dictionary = dp_min[start_node] as Dictionary
	var s_max: Dictionary = dp_max[start_node] as Dictionary
	for t: int in TRACKED_TYPES:
		var mn: int = int(s_min.get(t, 0))
		var mx: int = int(s_max.get(t, 0))
		if mx <= 0:
			continue
		var lbl: String = str(TRACKED_LABELS[t])
		var txt: String = ("%s %d" % [lbl, mx]) if mn == mx else ("%s %d~%d" % [lbl, mn, mx])
		out.append({
			"type": t,
			"label": lbl,
			"min": mn,
			"max": mx,
			"text": txt,
			"color": TRACKED_COLORS[t] as Color,
		})
	return out
