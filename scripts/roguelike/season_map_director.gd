extends RefCounted
class_name SeasonMapDirector




const SEASON_SPRING: int = 0
const SEASON_SUMMER: int = 1
const SEASON_AUTUMN: int = 2
const SEASON_WINTER: int = 3


const SEASON_SCHEDULE: Array[int] = [SEASON_SPRING, SEASON_WINTER, SEASON_AUTUMN, SEASON_SUMMER]
const SEASON_NAMES: Array[String] = ["春", "夏", "秋", "冬"]
const SEASON_COLORS: Array[Color] = [
	Color(0.56, 0.94, 0.5, 1.0), 
	Color(1.0, 0.72, 0.34, 1.0), 
	Color(0.92, 0.62, 0.42, 1.0), 
	Color(0.54, 0.86, 1.0, 1.0), 
]

const REPEAT_DECAY_MULT: float = 0.35
const META_MAP_ID: String = "season_map_id"
const META_TERRAIN_PRESET: String = "season_terrain_preset"
const META_SEASON_INDEX: String = "season_index"

const MAP_BAGS: Dictionary = {
	0: [
		{"map_id": "frontyard_standard", "preset": "standard", "tier": "home", "weight": 15.0, "strong": "", "min_layer": 1}, 
		{"map_id": "frontyard_standard", "preset": "power_tiles", "tier": "home", "weight": 15.0, "strong": "", "min_layer": 1}, 
		{"map_id": "frontyard_standard", "preset": "sun_ruins", "tier": "home", "weight": 8.0, "strong": "", "min_layer": 1}, 
		{"map_id": "chinese_garden", "preset": "chinese_garden", "tier": "home", "weight": 12.0, "strong": "", "min_layer": 1}, 
		{"map_id": "pool_canal_5row", "preset": "pool_canal", "tier": "variant", "weight": 35.0, "strong": "pool", "min_layer": 3}, 
		{"map_id": "roof_standard", "preset": "roof", "tier": "guest", "weight": 15.0, "strong": "roof", "min_layer": 3}, 
	], 
	1: [
		{"map_id": "pool_canal_5row", "preset": "pool_canal", "tier": "home", "weight": 30.0, "strong": "pool", "min_layer": 1}, 
		{"map_id": "frontyard_standard", "preset": "lava_rift", "tier": "home", "weight": 20.0, "strong": "", "min_layer": 1}, 
		{"map_id": "roof_standard", "preset": "roof", "tier": "variant", "weight": 20.0, "strong": "roof", "min_layer": 1}, 
		{"map_id": "chinese_garden", "preset": "chinese_garden", "tier": "variant", "weight": 15.0, "strong": "", "min_layer": 1}, 
		{"map_id": "night_graveyard", "preset": "baiguling_ridge", "tier": "guest", "weight": 15.0, "strong": "", "min_layer": 1}, 
	], 
	2: [
		{"map_id": "night_graveyard", "preset": "graves", "tier": "home", "weight": 20.0, "strong": "", "min_layer": 1}, 
		{"map_id": "night_graveyard", "preset": "cursed_crypt", "tier": "home", "weight": 15.0, "strong": "", "min_layer": 1}, 
		{"map_id": "roof_standard", "preset": "roof", "tier": "home", "weight": 15.0, "strong": "roof", "min_layer": 1}, 
		{"map_id": "night_graveyard", "preset": "baiguling_ridge", "tier": "variant", "weight": 23.0, "strong": "", "min_layer": 1}, 
		{"map_id": "chinese_garden", "preset": "chinese_garden", "tier": "variant", "weight": 12.0, "strong": "", "min_layer": 1}, 
		{"map_id": "pool_canal_5row", "preset": "pool_canal", "tier": "guest", "weight": 15.0, "strong": "pool", "min_layer": 1}, 
	], 
	3: [
		{"map_id": "pool_canal_5row", "preset": "pool_canal", "tier": "home", "weight": 24.0, "strong": "pool", "min_layer": 1}, 
		{"map_id": "frontyard_standard", "preset": "standard", "tier": "home", "weight": 12.0, "strong": "", "min_layer": 1}, 
		{"map_id": "chinese_garden", "preset": "chinese_garden", "tier": "home", "weight": 14.0, "strong": "", "min_layer": 1}, 
		{"map_id": "night_graveyard", "preset": "graves", "tier": "variant", "weight": 18.0, "strong": "", "min_layer": 1}, 
		{"map_id": "roof_standard", "preset": "roof", "tier": "variant", "weight": 17.0, "strong": "roof", "min_layer": 1}, 
		{"map_id": "frontyard_standard", "preset": "lava_rift", "tier": "guest", "weight": 15.0, "strong": "", "min_layer": 1}, 
	], 
}

const SEASON_WEATHER_PROFILES: Dictionary = {
	0: {"temp_offset": 0.0, "weights": {"clear": 45, "overcast": 25, "rain": 25, "haze_fog": 5}}, 
	1: {"temp_offset": 6.0, "weights": {"heatwave": 30, "clear": 25, "rain": 20, "thunderstorm": 25}}, 
	2: {"temp_offset": -3.0, "weights": {"overcast": 30, "haze_fog": 20, "dense_fog": 15, "rain": 20, "thunderstorm": 15}}, 
	3: {"temp_offset": -12.0, "weights": {"snow": 40, "blizzard": 20, "hail": 20, "overcast": 20}}, 
}


static func resolve_season_for_act(act_index: int) -> int:
	return SEASON_SCHEDULE[clampi(act_index - 1, 0, SEASON_SCHEDULE.size() - 1)]


static func get_season_name(season_idx: int) -> String:
	return SEASON_NAMES[posmod(season_idx, SEASON_NAMES.size())]


static func get_season_color(season_idx: int) -> Color:
	return SEASON_COLORS[posmod(season_idx, SEASON_COLORS.size())]


static func get_map_bag_weights(season_idx: int) -> Array[Dictionary]:
	var s: = posmod(season_idx, 4)
	var out: Array[Dictionary] = []
	for item_v in (MAP_BAGS.get(s, MAP_BAGS[0]) as Array):
		out.append((item_v as Dictionary).duplicate(true))
	return out


static func get_season_weather_profile(season_idx: int) -> Dictionary:
	var s: = posmod(season_idx, 4)
	return (SEASON_WEATHER_PROFILES.get(s, SEASON_WEATHER_PROFILES[0]) as Dictionary).duplicate(true)


static func is_strong_mechanic_terrain(preset: String) -> bool:
	return preset in ["pool", "pool_canal", "roof", "scorch_roof"]


static func get_terrain_counter_tag(preset: String) -> String:
	if preset in ["pool", "pool_canal"]:
		return "pool"
	if preset in ["roof", "scorch_roof"]:
		return "roof"
	return ""


static func has_carrier_for_terrain(rd_or_deck: Variant, terrain: String) -> bool:
	var req: = ""
	if terrain in ["pool", "pool_canal"]:
		req = "lily_pad"
	elif terrain in ["roof", "scorch_roof"]:
		req = "flower_pot"
	else:
		return true
	var deck: Array = []
	if rd_or_deck is Array:
		deck = rd_or_deck as Array
	elif rd_or_deck is Object and (rd_or_deck as Object).get("deck") is Array:
		deck = (rd_or_deck as Object).get("deck") as Array
	for slot_v in deck:
		if slot_v is Dictionary and str((slot_v as Dictionary).get("plant_id", "")) == req:
			return true
		elif slot_v is String and str(slot_v) == req:
			return true
	return false


static func get_upcoming_carrier_boost_mult(plant_id: String, upcoming_tags: Array) -> float:
	if ("pool" in upcoming_tags) and plant_id == "lily_pad":
		return 2.4
	if ("pool" in upcoming_tags) and plant_id in ["sea_shroom", "cattail"]:
		return 1.65
	if ("roof" in upcoming_tags) and plant_id == "flower_pot":
		return 2.4
	if ("roof" in upcoming_tags) and plant_id in ["kernel_pult", "melon_pult", "winter_melon"]:
		return 1.55
	return 1.0


static func assign_layer_maps(map: Array, season_idx: int, rng: RandomNumberGenerator, opts: Dictionary = {}) -> void :
	var s: = posmod(season_idx, 4)
	var bag: = get_map_bag_weights(s)
	var deck_src: Variant = opts.get("deck", [])
	var prev_layer_nodes: Array = []
	for layer_i in range(1, map.size()):
		var layer_nodes: Array = map[layer_i] as Array
		var combat_nodes: Array[MapNode] = []
		for nv in layer_nodes:
			var mn: = nv as MapNode
			if mn != null and mn.is_combat_node():
				combat_nodes.append(mn)
		if combat_nodes.is_empty():
			prev_layer_nodes = layer_nodes
			continue
		var used_presets: Array[String] = []
		var used_map_ids: Array[String] = []
		var need_compat_guard: = combat_nodes.size() >= 2
		var has_compat_slot: = false
		for idx in range(combat_nodes.size()):
			var node: = combat_nodes[idx]
			var decay_preset: = _get_uniform_parent_preset(prev_layer_nodes, node)
			var is_last: = (idx == combat_nodes.size() - 1)
			var avoid_unassisted: = (combat_nodes.size() == 1 and not bool(opts.get("allow_unassisted_single", false))) or (need_compat_guard and is_last and not has_compat_slot) or _parent_needs_safe_exit(prev_layer_nodes, node, deck_src)
			var require_diff_preset: = (combat_nodes.size() >= 2 and used_presets.size() == 1 and idx >= 1)
			var pick: = _draw_from_bag(bag, layer_i, deck_src, decay_preset, used_presets, used_map_ids, avoid_unassisted, require_diff_preset, rng)
			var preset: = str(pick.get("preset", "standard"))
			var map_id: = str(pick.get("map_id", "frontyard_standard"))
			node.terrain_preset = preset
			node.set_meta(META_MAP_ID, map_id)
			node.set_meta(META_TERRAIN_PRESET, preset)
			node.set_meta(META_SEASON_INDEX, s)
			if not (preset in used_presets):
				used_presets.append(preset)
			if not (map_id in used_map_ids):
				used_map_ids.append(map_id)
			if not is_strong_mechanic_terrain(preset) or has_carrier_for_terrain(deck_src, preset):
				has_compat_slot = true
		prev_layer_nodes = layer_nodes


static func _parent_needs_safe_exit(prev_layer: Array, target: MapNode, deck_src: Variant) -> bool:
	for pv in prev_layer:
		var p: = pv as MapNode
		if p == null or not (target in p.connected_nodes):
			continue
		var has_safe_child: = false
		var has_unassigned_sibling: = false
		for cv in p.connected_nodes:
			var c: = cv as MapNode
			if c == null or c == target or not c.is_combat_node():
				continue
			if not c.has_meta(META_TERRAIN_PRESET):
				has_unassigned_sibling = true
			elif not is_strong_mechanic_terrain(c.terrain_preset) or has_carrier_for_terrain(deck_src, c.terrain_preset):
				has_safe_child = true
		if not has_safe_child and not has_unassigned_sibling:
			return true
	return false


static func _get_uniform_parent_preset(prev_layer: Array, target: MapNode) -> String:
	var seen: String = ""
	var count: = 0
	for pv in prev_layer:
		var p: = pv as MapNode
		if p != null and p.is_combat_node() and (target in p.connected_nodes):
			count += 1
			if seen == "":
				seen = p.terrain_preset
			elif seen != p.terrain_preset:
				return ""
	return seen if count > 0 else ""


static func _draw_from_bag(bag: Array[Dictionary], layer_i: int, deck_src: Variant, decay_preset: String, used_presets: Array[String], used_map_ids: Array[String], avoid_unassisted: bool, require_diff_preset: bool, rng: RandomNumberGenerator) -> Dictionary:
	var strict_cands: Array[Dictionary] = []
	var loose_cands: Array[Dictionary] = []
	var land_fallback: Array[Dictionary] = []
	for e in bag:
		var preset: = str(e.get("preset", "standard"))
		var map_id: = str(e.get("map_id", "frontyard_standard"))
		var strong: = str(e.get("strong", ""))
		var min_l: = int(e.get("min_layer", 1))
		var base_w: = float(e.get("weight", 10.0))
		if strong == "":
			land_fallback.append({"entry": e, "w": base_w * (REPEAT_DECAY_MULT if preset == decay_preset else 1.0)})
		if layer_i < min_l:
			continue
		if avoid_unassisted and strong != "" and not has_carrier_for_terrain(deck_src, preset):
			continue
		var w: = base_w * (REPEAT_DECAY_MULT if preset == decay_preset else 1.0)
		var rec: = {"entry": e, "w": maxf(0.1, w)}
		if not (preset in used_presets):
			loose_cands.append(rec)
			if not (map_id in used_map_ids):
				strict_cands.append(rec)
	if not strict_cands.is_empty():
		return _pick_weighted(strict_cands, rng)
	if not loose_cands.is_empty():
		return _pick_weighted(loose_cands, rng)
	if require_diff_preset:
		var diff_land: Array[Dictionary] = []
		for lr in land_fallback:
			if str((lr["entry"] as Dictionary).get("preset", "")) != used_presets[0]:
				diff_land.append(lr)
		if not diff_land.is_empty():
			return _pick_weighted(diff_land, rng)
	if not land_fallback.is_empty():
		return _pick_weighted(land_fallback, rng)
	return bag[0] if not bag.is_empty() else {"map_id": "frontyard_standard", "preset": "standard"}


static func _pick_weighted(cands: Array[Dictionary], rng: RandomNumberGenerator) -> Dictionary:
	var total: = 0.0
	for c in cands:
		total += float(c["w"])
	var roll: = rng.randf() * total
	var acc: = 0.0
	for c in cands:
		acc += float(c["w"])
		if roll <= acc:
			return c["entry"] as Dictionary
	return (cands[cands.size() - 1] as Dictionary)["entry"] as Dictionary


static func compute_effective_weight(entry: Dictionary, decay_preset: String) -> float:
	var base_w: = float(entry.get("weight", 10.0))
	return base_w * (REPEAT_DECAY_MULT if str(entry.get("preset", "")) == decay_preset else 1.0)
