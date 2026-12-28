extends RefCounted
class_name PlantFamilyService



const FAMILY_OF: = {

	"peashooter": "pea", "repeater": "pea", "threepeater": "pea", "snow_pea": "pea", "torchwood": "pea", "split_pea": "pea", 

	"puff_shroom": "mushroom", "sun_shroom": "mushroom", "fume_shroom": "mushroom", 
	"gloom_shroom": "mushroom", "ice_shroom": "mushroom", "magnet_shroom": "mushroom", "sea_shroom": "mushroom", 

	"kernel_pult": "pult", "melon_pult": "pult", "winter_melon": "pult", "cabbage_pult": "pult", 

	"wallnut": "fort", "tall_nut": "fort", "giant_wallnut": "fort", "pumpkin": "fort", "chomper": "fort", "garlic": "fort", "spikeweed": "fort", "umbrella_leaf": "fort", "cactus": "fort", 

	"sunflower": "sun", "marigold": "sun", "plantern": "sun", "starfruit": "sun", 

	"lily_pad": "aquatic", "cattail": "aquatic", 

	"cherry_bomb": "blast", "jalapeno": "blast", "squash": "blast", "potato_mine": "blast", "blover": "blast", "explode_o_nut": "blast", 
}

const FAMILY_NAMES: = {
	"pea": "豌豆家族", 
	"mushroom": "蘑菇家族", 
	"pult": "投掷家族", 
	"fort": "坚壁家族", 
	"sun": "向阳家族", 
	"aquatic": "水生家族", 
	"blast": "爆破家族", 
}

const FAMILY_COLORS: = {
	"pea": Color(0.42, 0.94, 0.44), 
	"mushroom": Color(0.76, 0.56, 1.0), 
	"pult": Color(1.0, 0.7, 0.24), 
	"fort": Color(0.86, 0.68, 0.36), 
	"sun": Color(1.0, 0.9, 0.28), 
	"aquatic": Color(0.36, 0.86, 1.0), 
	"blast": Color(1.0, 0.44, 0.28), 
}


const ADJ_BONUS_PER_LINK: = {
	"pea": {"dmg": 0.06, "spd": 0.05, "hp": 0.0, "sun": 0.0}, 
	"mushroom": {"dmg": 0.05, "spd": 0.0, "hp": 0.1, "sun": 0.0}, 
	"pult": {"dmg": 0.08, "spd": 0.04, "hp": 0.0, "sun": 0.0}, 
	"fort": {"dmg": 0.0, "spd": 0.0, "hp": 0.12, "sun": 0.0}, 
	"sun": {"dmg": 0.05, "spd": 0.0, "hp": 0.0, "sun": 0.08}, 
	"aquatic": {"dmg": 0.06, "spd": 0.06, "hp": 0.0, "sun": 0.0}, 
	"blast": {"dmg": 0.1, "spd": 0.0, "hp": 0.0, "sun": 0.0}, 
}

const PENALTY_EXEMPT_FAMILIES: Array[String] = ["blast", "special", ""]
const RESONANCE_ONLY_EXEMPT_IDS: Array[String] = ["split_pea", "cabbage_pult", "cactus"]


static func get_family_id(pd: PlantData) -> String:
	if pd == null:
		return ""
	if FAMILY_OF.has(pd.plant_id):
		return str(FAMILY_OF[pd.plant_id])
	if pd.upgrade_from != "" and FAMILY_OF.has(pd.upgrade_from):
		return str(FAMILY_OF[pd.upgrade_from])
	if "mushroom" in pd.tags:
		return "mushroom"
	if "bomber" in pd.tags:
		return "blast"
	if "defender" in pd.tags:
		return "fort"
	if "producer" in pd.tags:
		return "sun"
	return "special"


static func get_family_name(fid: String) -> String:
	return str(FAMILY_NAMES.get(fid, "其他家族"))


static func get_family_color(fid: String) -> Color:
	return FAMILY_COLORS.get(fid, Color(0.85, 0.85, 0.85)) as Color


static func is_penalty_countable(pd: PlantData) -> bool:
	if pd == null or CarrierHelper.is_carrier_data(pd) or pd.plant_type == "bomber" or (pd.plant_id in RESONANCE_ONLY_EXEMPT_IDS):
		return false
	return not (get_family_id(pd) in PENALTY_EXEMPT_FAMILIES)


static func count_active_families(grid: Node) -> Dictionary:
	var counts: Dictionary = {}
	if grid == null or not grid.has_method("get_all_plants"):
		return counts
	for p_v in (grid.call("get_all_plants") as Array):
		var p: = p_v as Node
		if p == null or not is_instance_valid(p):
			continue
		var pd: = p.get("plant_data") as PlantData
		if not is_penalty_countable(pd):
			continue
		var fid: = get_family_id(pd)
		counts[fid] = int(counts.get(fid, 0)) + 1
	return counts


static func get_adjacent_family_count(plant: Node, grid: Node, allow_diag: bool) -> int:
	if plant == null or grid == null or not is_instance_valid(plant):
		return 0
	var pd: = plant.get("plant_data") as PlantData
	var fid: = get_family_id(pd)
	if fid == "" or fid == "special":
		return 0
	var gp: Vector2i = plant.get("grid_pos") if plant.get("grid_pos") is Vector2i else Vector2i(-1, -1)
	if gp.x < 0 or gp.y < 0:
		return 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if allow_diag:
		dirs.append_array([Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)])
	var adj: = 0
	for d: Vector2i in dirs:
		var cell: = grid.call("get_cell", gp.y + d.y, gp.x + d.x) as Node if grid.has_method("get_cell") else null
		var matched: = false
		if cell != null:
			for slot_key in ["current_plant", "shell_plant", "carrier_plant"]:
				var nb: = cell.get(slot_key) as Node
				if nb != null and is_instance_valid(nb) and nb != plant and bool(nb.get("is_active")):
					if get_family_id(nb.get("plant_data") as PlantData) == fid:
						matched = true
						break
		if matched:
			adj += 1
	return adj


static func get_adj_bonus(family_id: String, adj_count: int) -> Dictionary:
	if adj_count <= 0 or not ADJ_BONUS_PER_LINK.has(family_id):
		return {"dmg": 0.0, "spd": 0.0, "hp": 0.0, "sun": 0.0}
	var per: Dictionary = ADJ_BONUS_PER_LINK[family_id] as Dictionary
	var n: = float(adj_count)
	return {
		"dmg": float(per["dmg"]) * n, 
		"spd": float(per["spd"]) * n, 
		"hp": float(per["hp"]) * n, 
		"sun": float(per["sun"]) * n, 
	}


static func format_bonus_short(bonus: Dictionary) -> String:
	var parts: Array[String] = []
	var d: = int(round(float(bonus.get("dmg", 0.0)) * 100.0))
	var s: = int(round(float(bonus.get("spd", 0.0)) * 100.0))
	var h: = int(round(float(bonus.get("hp", 0.0)) * 100.0))
	var u: = int(round(float(bonus.get("sun", 0.0)) * 100.0))
	if d > 0: parts.append("伤+%d%%" % d)
	if s > 0: parts.append("速+%d%%" % s)
	if h > 0: parts.append("血+%d%%" % h)
	if u > 0: parts.append("阳+%d%%" % u)
	return " ".join(parts)


static func _collect_cell_family_plants(cell: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cell == null:
		return out
	for slot_key: String in ["current_plant", "shell_plant", "carrier_plant"]:
		var nb: = cell.get(slot_key) as Node
		if nb != null and is_instance_valid(nb) and bool(nb.get("is_active")):
			var pd: = nb.get("plant_data") as PlantData
			var fid: = get_family_id(pd)
			if fid != "" and fid != "special":
				out.append({"plant": nb, "pd": pd, "fid": fid})
	return out


static func _cell_world_pos(grid: Node, r: int, c: int) -> Vector2:
	if grid != null and grid.has_method("grid_to_world"):
		return grid.call("grid_to_world", r, c) as Vector2
	return Vector2(160.0 + (float(c) + 0.5) * 100.0, 104.0 + (float(r) + 0.5) * 114.0)


static func _neighbor_dirs(allow_diag: bool) -> Array[Vector2i]:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if allow_diag:
		dirs.append_array([Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)])
	return dirs


static func build_family_graph(grid: Node, allow_diag: bool) -> Dictionary:
	var links: Array[Dictionary] = []
	var nodes: Array[Dictionary] = []
	var adj_by_id: Dictionary = {}
	var fam_counts: = count_active_families(grid)
	if grid == null or not grid.has_method("get_cell"):
		return {"links": links, "nodes": nodes, "adj_by_id": adj_by_id, "family_counts": fam_counts}
	var rows: = 5; var cols: = 9
	var cell_map: Array = []
	cell_map.resize(rows * cols)
	for r: int in range(rows):
		for c: int in range(cols):
			cell_map[r * cols + c] = _collect_cell_family_plants(grid.call("get_cell", r, c) as Node)
	var dirs: = _neighbor_dirs(allow_diag)
	var seen_edges: Dictionary = {}
	for r: int in range(rows):
		for c: int in range(cols):
			var here: Array = cell_map[r * cols + c] as Array
			if here.is_empty():
				continue
			var gp: = Vector2i(c, r)
			var wpos: = _cell_world_pos(grid, r, c)
			var cell_best_adj: Dictionary = {}
			var cell_rep: Dictionary = {}
			for item_v in here:
				var item: = item_v as Dictionary
				var p: = item["plant"] as Node
				var pd: = item["pd"] as PlantData
				var fid: = str(item["fid"])
				var adj: = 0
				for d: Vector2i in dirs:
					var nr: = r + d.y; var nc: = c + d.x
					if nr < 0 or nr >= rows or nc < 0 or nc >= cols:
						continue
					var nlist: Array = cell_map[nr * cols + nc] as Array
					var matched: = false
					for ni_v in nlist:
						if str((ni_v as Dictionary)["fid"]) == fid:
							matched = true
							break
					if matched:
						adj += 1
						var idx_a: = r * cols + c
						var idx_b: = nr * cols + nc
						var lo_idx: = mini(idx_a, idx_b)
						var hi_idx: = maxi(idx_a, idx_b)
						var ekey: = "%s:%d-%d" % [fid, lo_idx, hi_idx]
						if not seen_edges.has(ekey):
							seen_edges[ekey] = true
							var lo_gp: = Vector2i(lo_idx % cols, lo_idx / cols)
							var hi_gp: = Vector2i(hi_idx % cols, hi_idx / cols)
							links.append({
								"a": lo_gp, "b": hi_gp, 
								"pos_a": _cell_world_pos(grid, lo_gp.y, lo_gp.x), 
								"pos_b": _cell_world_pos(grid, hi_gp.y, hi_gp.x), 
								"family_id": fid, 
								"is_diag": (lo_gp.x != hi_gp.x and lo_gp.y != hi_gp.y), 
								"key": ekey, 
							})
				adj_by_id[p.get_instance_id()] = adj
				if not cell_best_adj.has(fid) or adj > int(cell_best_adj[fid]):
					cell_best_adj[fid] = adj
					cell_rep[fid] = {"gp": gp, "pos": wpos, "family_id": fid, "adj": adj, "plant": p, "countable": is_penalty_countable(pd)}
			for fid_k in cell_rep:
				nodes.append(cell_rep[fid_k] as Dictionary)
	return {"links": links, "nodes": nodes, "adj_by_id": adj_by_id, "family_counts": fam_counts}


static func predict_placement_delta(grid: Node, pd: PlantData, gp: Vector2i, allow_diag: bool, free_lim: int) -> Dictionary:
	if grid == null or pd == null or gp.x < 0 or gp.y < 0 or not grid.has_method("get_cell"):
		return {}
	var fid: = get_family_id(pd)
	var countable: = is_penalty_countable(pd)
	var cur_fams: = count_active_families(grid)
	var adds_new: = countable and not cur_fams.has(fid)
	var after_n: = cur_fams.size() + (1 if adds_new else 0)
	var neighbors: Array[Dictionary] = []
	if fid != "" and fid != "special":
		for d: Vector2i in _neighbor_dirs(allow_diag):
			var nr: = gp.y + d.y; var nc: = gp.x + d.x
			if nr < 0 or nr >= 5 or nc < 0 or nc >= 9:
				continue
			for ni: Dictionary in _collect_cell_family_plants(grid.call("get_cell", nr, nc) as Node):
				if str(ni["fid"]) == fid:
					neighbors.append({
						"gp": Vector2i(nc, nr), 
						"pos": _cell_world_pos(grid, nr, nc), 
						"plant": ni["plant"], 
						"is_diag": (d.x != 0 and d.y != 0), 
					})
					break
	return {
		"family_id": fid, 
		"family_name": get_family_name(fid), 
		"countable": countable, 
		"neighbors": neighbors, 
		"new_links": neighbors.size(), 
		"bonus": get_adj_bonus(fid, neighbors.size()), 
		"before_families": cur_fams.size(), 
		"after_families": after_n, 
		"free_lim": free_lim, 
		"adds_new_family": adds_new, 
		"triggers_penalty": adds_new and after_n > free_lim, 
		"penalty_pct": maxi(0, after_n - free_lim) * 12, 
	}
