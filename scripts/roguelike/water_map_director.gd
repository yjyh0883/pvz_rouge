extends RefCounted
class_name WaterMapDirector

const FLOODED: String = "flooded_yard"
const WATERPARK: String = "roof_waterpark"
const MULTI_WATER_ROWS: Array[int] = [1, 3]


## Select at most one of each special battle, only where every incoming
## parent has another carrier-compatible route. Water stages never replace a boss.
static func assign_special_presets(map: Array, act: int, rng: RandomNumberGenerator, deck: Variant = []) -> int:
	if act not in [2, 3] or map.size() < 4 or rng == null:
		return 0
	var chosen: Array[MapNode] = []
	for preset: String in [WATERPARK, FLOODED]:
		var minimum: int = 7 if preset == WATERPARK and act == 2 else 2
		var candidates: Array[MapNode] = []
		for layer: int in range(minimum, map.size() - 1):
			for raw: Variant in map[layer]:
				var node: MapNode = raw as MapNode
				if node == null or node.node_type != MapNode.NodeType.BATTLE or node.col in [4, 6, 8] or node.is_early_boss():
					continue
				if chosen.any(func(other: MapNode) -> bool: return other.col == node.col):
					continue
				if _layer_has_land_combat(map[layer], node) and _all_parents_can_bypass(map, node, chosen, deck):
					candidates.append(node)
		if candidates.is_empty():
			continue
		var selected: MapNode = candidates[rng.randi_range(0, candidates.size() - 1)]
		selected.terrain_preset = preset
		selected.set_meta(SeasonMapDirector.META_TERRAIN_PRESET, preset)
		selected.set_meta(SeasonMapDirector.META_MAP_ID, preset)
		chosen.append(selected)
	return chosen.size()


## Preserve the season director's unconditional same-layer land combat option;
## a shop/event sibling alone is not enough for its carrier compatibility rule.
static func _layer_has_land_combat(layer_nodes: Array, target: MapNode) -> bool:
	for raw: Variant in layer_nodes:
		var other: MapNode = raw as MapNode
		if other != null and other != target and other.is_combat_node() and not SeasonMapDirector.is_strong_mechanic_terrain(other.terrain_preset):
			return true
	return false


static func _all_parents_can_bypass(map: Array, target: MapNode, occupied: Array[MapNode], deck: Variant) -> bool:
	if target.col <= 0 or target.col >= map.size():
		return false
	var incoming: int = 0
	for raw: Variant in map[target.col - 1]:
		var parent: MapNode = raw as MapNode
		if parent == null or target not in parent.connected_nodes:
			continue
		incoming += 1
		var can_bypass: bool = false
		var compatible_combat: bool = false
		for next_raw: Variant in parent.connected_nodes:
			var other: MapNode = next_raw as MapNode
			if other == null or other == target or other in occupied or FloodTerrainService.is_flood_preset(other.terrain_preset):
				continue
			if not other.is_combat_node():
				can_bypass = true
			elif not SeasonMapDirector.is_strong_mechanic_terrain(other.terrain_preset) or SeasonMapDirector.has_carrier_for_terrain(deck, other.terrain_preset):
				can_bypass = true
				compatible_combat = true
		var target_was_compatible: bool = not SeasonMapDirector.is_strong_mechanic_terrain(target.terrain_preset) or SeasonMapDirector.has_carrier_for_terrain(deck, target.terrain_preset)
		if not can_bypass or (target_was_compatible and not compatible_combat):
			return false
	return incoming > 0


static func apply_blueprint_weather(node: MapNode, opts: Dictionary, rng: RandomNumberGenerator) -> void:
	if node.terrain_preset == WATERPARK:
		node.wave_mod["waterpark_special"] = true
	if FloodTerrainService.is_flood_preset(node.terrain_preset):
		return
	if not FloodWeatherService.can_offer(node.act_index, node.wave_num, node.node_type, node.terrain_preset, node.wave_mod):
		return
	var weather_rng: RandomNumberGenerator = RunRngService.derive_rng(int(opts.get("water_seed", rng.seed)), "flood_weather", node.act_index, node.col, node.row)
	# A rare optional weather roll, isolated from other map generation RNG domains.
	if weather_rng.randf() < 0.18:
		node.env_hazard = FloodWeatherService.make_hazard(node.act_index, node.wave_num, node.terrain_preset, node.time_of_day, weather_rng)


static func has_water_spawn_plan(node: MapNode) -> bool:
	return FloodTerrainService.is_flood_preset(node.terrain_preset) or node.env_hazard.has("flood_plan")


static func finalize_spawn_plan(node: MapNode, rng: RandomNumberGenerator) -> void:
	if not has_water_spawn_plan(node):
		return
	var plan: Dictionary = node.env_hazard.get("flood_plan", {})
	var rows: Array = plan.get("deep_rows", [])
	var rate: float = float(plan.get("spawn_rate", 0.0))
	var full: bool = node.terrain_preset == FLOODED
	if full:
		rows = [0, 1, 2, 3, 4]
		rate = 1.0
	elif node.terrain_preset == WATERPARK:
		rows = MULTI_WATER_ROWS
		rate = 0.40
	var water_rng: RandomNumberGenerator = RunRngService.derive_rng(rng.seed, "flood_blueprint_spawns", node.act_index, node.col, node.row)
	var max_species: int = 99
	if node.act_index == 1 and not ZombieNaturalPool.expanded():
		if node.col == 1: max_species = 4
		elif node.col == 2: max_species = 5
		elif node.node_type == MapNode.NodeType.BATTLE:
			if node.col == 3: max_species = 6
			elif node.col in [4, 5]: max_species = 7
			elif node.col >= 7 and node.col <= 10: max_species = 8
	node.spawn_entries = FloodSpawnHelper.sanitize_blueprint_entries(node.spawn_entries, rows, rate, water_rng, full, max_species)
