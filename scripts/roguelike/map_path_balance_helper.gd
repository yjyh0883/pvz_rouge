extends RefCounted
class_name MapPathBalanceHelper

## 路径节奏均衡器：在拓扑与必选节点（宝箱/商店/精英/休整）落位后，
## 用 O(V+E) 前向 DP 检测所有根到 Boss 路径的战斗/事件数量与连击，
## 通过单点翻转、相邻边互换与保底休整回退消除“全战斗路 / 全事件路 / 长连战 / 长连事件”。
## 不引用任何 Autoload，可安全在 --script 校验工具中运行。


static func is_combat_type(t: int) -> bool:
	return t == MapNode.NodeType.BATTLE or t == MapNode.NodeType.ELITE


static func max_parent_streak(map: Array, target: MapNode, mode: String) -> int:
	if target == null or target.col <= 1:
		return 0
	var end_l := target.col - 1
	var streak: Dictionary = {}
	for layer in range(1, mini(end_l + 1, map.size())):
		for mn_v in map[layer]:
			var mn := mn_v as MapNode
			if mn == null:
				continue
			if not _matches_mode(int(mn.node_type), mode):
				streak[mn] = 0
				continue
			var best_prev := 0
			if layer > 1:
				for p_v in map[layer - 1]:
					var p := p_v as MapNode
					if p != null and (mn in p.connected_nodes):
						best_prev = maxi(best_prev, int(streak.get(p, 0)))
			streak[mn] = best_prev + 1
	var out := 0
	for p_v in map[end_l]:
		var p := p_v as MapNode
		if p != null and (target in p.connected_nodes):
			out = maxi(out, int(streak.get(p, 0)))
	return out


static func enforce_path_balance(map: Array, total_steps: int, mid_treasure_layer: int, protected: Dictionary, min_elites: int = 2) -> void:
	var end_layer := total_steps - 2
	if end_layer < 3 or map.size() <= end_layer:
		return
	var stats := compute_path_stats(map, end_layer, mid_treasure_layer)
	var cur_score := float(stats["score"])
	var cur_hard := float(stats["hard_score"])
	for _step in range(36):
		if cur_score <= 0.0:
			break
		var next_st := _try_single_flip(map, end_layer, mid_treasure_layer, protected, min_elites, cur_score, false)
		if bool(next_st["changed"]):
			cur_score = float(next_st["score"]); cur_hard = float(next_st["hard_score"])
			continue
		if cur_hard > 0.0:
			var swap_st := _try_edge_swap(map, end_layer, mid_treasure_layer, protected, cur_score)
			if bool(swap_st["changed"]):
				cur_score = float(swap_st["score"]); cur_hard = float(swap_st["hard_score"])
				continue
			var rest_st := _try_single_flip(map, end_layer, mid_treasure_layer, protected, min_elites, cur_score, true)
			if bool(rest_st["changed"]):
				cur_score = float(rest_st["score"]); cur_hard = float(rest_st["hard_score"])
				continue
		break


static func _try_single_flip(map: Array, end_layer: int, mid_treasure_layer: int, protected: Dictionary, min_elites: int, cur_score: float, allow_rest: bool) -> Dictionary:
	var elite_count := _count_type(map, 1, end_layer, MapNode.NodeType.ELITE)
	var rest_count := _count_type(map, 3, end_layer, MapNode.NodeType.REST)
	var best_node: MapNode = null
	var best_type := -1
	var best_score := cur_score
	var best_hard := 0.0
	for layer in range(2, end_layer + 1):
		if layer == mid_treasure_layer:
			continue
		for mn_v in map[layer]:
			var mn := mn_v as MapNode
			if mn == null or protected.has(mn):
				continue
			var orig_t := int(mn.node_type)
			if orig_t in [MapNode.NodeType.SHOP, MapNode.NodeType.TREASURE,MapNode.NodeType.BOSS]:
				continue
			if orig_t == MapNode.NodeType.REST and (not allow_rest or rest_count <= 1):
				continue
			if orig_t == MapNode.NodeType.ELITE and elite_count <= min_elites:
				continue
			for cand_t: int in [MapNode.NodeType.BATTLE, MapNode.NodeType.EVENT]:
				if cand_t == orig_t:
					continue
				mn.node_type = cand_t
				var st := compute_path_stats(map, end_layer, mid_treasure_layer)
				var sc := float(st["score"])
				if sc < best_score - 0.01:
					best_score = sc; best_hard = float(st["hard_score"])
					best_node = mn; best_type = cand_t
				mn.node_type = orig_t
	if best_node == null:
		return {"changed": false}
	best_node.node_type = best_type
	return {"changed": true, "score": best_score, "hard_score": best_hard}


static func _try_edge_swap(map: Array, end_layer: int, mid_treasure_layer: int, protected: Dictionary, cur_score: float) -> Dictionary:
	var best_a: MapNode = null
	var best_b: MapNode = null
	var best_score := cur_score
	var best_hard := 0.0
	for layer in range(2, end_layer):
		if layer == mid_treasure_layer or layer + 1 == mid_treasure_layer:
			continue
		for a_v in map[layer]:
			var a := a_v as MapNode
			if a == null or protected.has(a) or not (a.node_type in [MapNode.NodeType.BATTLE, MapNode.NodeType.EVENT]):
				continue
			for b_v in a.connected_nodes:
				var b := b_v as MapNode
				if b == null or b.col != layer + 1 or protected.has(b) or not (b.node_type in [MapNode.NodeType.BATTLE, MapNode.NodeType.EVENT]):
					continue
				if a.node_type == b.node_type:
					continue
				var ta := int(a.node_type); var tb := int(b.node_type)
				a.node_type = tb; b.node_type = ta
				var st := compute_path_stats(map, end_layer, mid_treasure_layer)
				var sc := float(st["score"])
				if sc < best_score - 0.01:
					best_score = sc; best_hard = float(st["hard_score"])
					best_a = a; best_b = b
				a.node_type = ta; b.node_type = tb
	if best_a == null:
		return {"changed": false}
	var tmp := int(best_a.node_type)
	best_a.node_type = best_b.node_type; best_b.node_type = tmp
	return {"changed": true, "score": best_score, "hard_score": best_hard}


static func compute_path_stats(map: Array, end_layer: int, mid_treasure_layer: int) -> Dictionary:
	var in_min_c: Dictionary = {}; var in_max_c: Dictionary = {}
	var in_min_e: Dictionary = {}; var in_max_e: Dictionary = {}
	var in_str_c: Dictionary = {}; var in_str_b: Dictionary = {}; var in_str_e: Dictionary = {}
	var half_max_c: Dictionary = {}
	var score := 0.0; var hard_score := 0.0
	var max_c_str := 0; var max_b_str := 0; var max_e_str := 0
	var path_min_c := 999; var path_max_c := 0
	var path_min_e := 999; var path_max_e := 0

	for layer in range(1, mini(end_layer + 1, map.size())):
		for mn_v in map[layer]:
			var mn := mn_v as MapNode
			if mn == null:
				continue
			var t := int(mn.node_type)
			var self_c := 1 if is_combat_type(t) else 0
			var self_b := 1 if t == MapNode.NodeType.BATTLE else 0
			var self_e := 1 if t == MapNode.NodeType.EVENT else 0
			var p_min_c := 0; var p_max_c := 0; var p_min_e := 0; var p_max_e := 0
			var p_str_c := 0; var p_str_b := 0; var p_str_e := 0; var p_half_c := 0
			var has_p := false
			if layer > 1:
				for p_v in map[layer - 1]:
					var p := p_v as MapNode
					if p == null or not (mn in p.connected_nodes):
						continue
					if not has_p:
						p_min_c = int(in_min_c.get(p, 0)); p_max_c = int(in_max_c.get(p, 0))
						p_min_e = int(in_min_e.get(p, 0)); p_max_e = int(in_max_e.get(p, 0))
						p_str_c = int(in_str_c.get(p, 0)); p_str_b = int(in_str_b.get(p, 0))
						p_str_e = int(in_str_e.get(p, 0)); p_half_c = int(half_max_c.get(p, 0))
						has_p = true
					else:
						p_min_c = mini(p_min_c, int(in_min_c.get(p, 0))); p_max_c = maxi(p_max_c, int(in_max_c.get(p, 0)))
						p_min_e = mini(p_min_e, int(in_min_e.get(p, 0))); p_max_e = maxi(p_max_e, int(in_max_e.get(p, 0)))
						p_str_c = maxi(p_str_c, int(in_str_c.get(p, 0))); p_str_b = maxi(p_str_b, int(in_str_b.get(p, 0)))
						p_str_e = maxi(p_str_e, int(in_str_e.get(p, 0))); p_half_c = maxi(p_half_c, int(half_max_c.get(p, 0)))

			var cur_min_c := p_min_c + self_c; var cur_max_c := p_max_c + self_c
			var cur_min_e := p_min_e + self_e; var cur_max_e := p_max_e + self_e
			var cur_str_c := (p_str_c + 1) if self_c == 1 else 0
			var cur_str_b := (p_str_b + 1) if self_b == 1 else 0
			var cur_str_e := (p_str_e + 1) if self_e == 1 else 0
			in_min_c[mn] = cur_min_c; in_max_c[mn] = cur_max_c
			in_min_e[mn] = cur_min_e; in_max_e[mn] = cur_max_e
			in_str_c[mn] = cur_str_c; in_str_b[mn] = cur_str_b; in_str_e[mn] = cur_str_e
			half_max_c[mn] = 0 if layer == mid_treasure_layer else (p_half_c + self_c)

			max_c_str = maxi(max_c_str, cur_str_c)
			max_b_str = maxi(max_b_str, cur_str_b)
			max_e_str = maxi(max_e_str, cur_str_e)
			if cur_str_e >= 2: hard_score += 140.0 * float(cur_str_e - 1)
			if cur_str_b >= 3: hard_score += 110.0 * float(cur_str_b - 2)
			if cur_str_c >= 4: hard_score += 120.0 * float(cur_str_c - 3)
			elif cur_str_c == 3: score += 24.0
			if layer == mid_treasure_layer - 1 and int(half_max_c[mn]) >= 4:
				hard_score += 65.0 * float(int(half_max_c[mn]) - 3)
			if layer == end_layer:
				path_min_c = mini(path_min_c, cur_min_c); path_max_c = maxi(path_max_c, cur_max_c)
				path_min_e = mini(path_min_e, cur_min_e); path_max_e = maxi(path_max_e, cur_max_e)
				if cur_max_c > 6: hard_score += 95.0 * float(cur_max_c - 6)
				if cur_min_c < 3: hard_score += 95.0 * float(3 - cur_min_c)
				if cur_max_e > 4: hard_score += 75.0 * float(cur_max_e - 4)
				if cur_min_e < 1: hard_score += 110.0 * float(1 - cur_min_e)
				if int(half_max_c[mn]) >= 4: hard_score += 80.0 * float(int(half_max_c[mn]) - 3)
				if int(cur_max_c - cur_min_c) >= 3: score += 12.0
			if layer < end_layer and mn.connected_nodes.size() >= 2:
				var first_c := mn.connected_nodes[0] as MapNode
				if first_c != null and first_c.node_type in [MapNode.NodeType.BATTLE, MapNode.NodeType.EVENT]:
					var all_same := true
					for ci in range(1, mn.connected_nodes.size()):
						var cn := mn.connected_nodes[ci] as MapNode
						if cn == null or cn.node_type != first_c.node_type:
							all_same = false; break
					if all_same:
						score += 6.0
	return {
		"score": score + hard_score,
		"hard_score": hard_score,
		"max_combat_streak": max_c_str,
		"max_battle_streak": max_b_str,
		"max_event_streak": max_e_str,
		"min_combat": 0 if path_min_c == 999 else path_min_c,
		"max_combat": path_max_c,
		"min_event": 0 if path_min_e == 999 else path_min_e,
		"max_event": path_max_e,
	}


static func _matches_mode(t: int, mode: String) -> bool:
	if mode == "combat": return is_combat_type(t)
	if mode == "battle": return t == MapNode.NodeType.BATTLE
	if mode == "event": return t == MapNode.NodeType.EVENT
	return false


static func _count_type(map: Array, l_from: int, l_to: int, t: int) -> int:
	var c := 0
	for layer in range(l_from, mini(l_to + 1, map.size())):
		for mn_v in map[layer]:
			var mn := mn_v as MapNode
			if mn != null and int(mn.node_type) == t:
				c += 1
	return c
