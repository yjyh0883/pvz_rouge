extends RefCounted
class_name MapFallbackHelper

const RAFT_HP := 300.0
const RAFT_LIMIT := 2
const FULL_POOL_OPENING_RAFTS := 5
const POT_HP := 300.0
const POT_LIMIT := 6
const POT_SLOTS: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4), Vector2i(1, 2)
]
const SHELTER_LIMIT := 2

class FallbackMarker extends Node2D:
	var hot := false
	func _draw() -> void:
		var col := Color(0.25, 0.85, 1.0, 0.42) if hot else Color(1.0, 0.77, 0.24, 0.42)
		draw_rect(Rect2(-44, -48, 88, 96), col, false, 3)
		draw_arc(Vector2(0, 27), 23, 0, TAU, 24, col, 3)
		for i in [-1, 0, 1]: draw_line(Vector2(i * 10, 18), Vector2(i * 10 + 3, 4), col, 2)

static func _rd(gm: Node) -> Node:
	return gm.get_tree().root.get_node_or_null("RunData") if gm != null and gm.is_inside_tree() else null

static func _has_counter(gm: Node, kind: String) -> bool:
	var rd := _rd(gm)
	if rd == null: return true
	for slot in rd.call("get_battle_deck"):
		var pid := str(slot.get("plant_id", ""))
		if pid == "imitater": pid = str(slot.get("mimic_id", ""))
		if kind == "water" and pid == "lily_pad": return true
		if kind == "roof" and pid == "flower_pot": return true
		var groups := WeatherAdaptability.get_groups(pid)
		if kind == "cold" and "flame" in groups: return true
		if kind == "hot" and "frost" in groups: return true
	return false

static func _deploy(gm: Node, cell: Node) -> bool:
	var dr := gm.get_tree().root.get_node_or_null("DataRegistry")
	var pd := dr.call("get_plant", "lily_pad") as PlantData if dr != null else null
	if pd == null: return false
	var packed := load("res://scenes/plants/lily_pad.tscn") as PackedScene
	if packed == null: return false
	var p := packed.instantiate() as Node2D
	p.set_meta("free_event_plant", true)
	p.set_meta("map_fallback_raft", true)
	p.call("setup", pd, 1, TerrainRule.TerrainType.WATER, 0)
	if not bool(cell.call("can_place_plant", pd)): p.free(); return false
	cell.call("place_carrier", p)
	gm.add_child(p)
	p.set("max_effective_health", RAFT_HP); p.set("current_health", RAFT_HP)
	p.call("_update_health_bar")
	return true

static func _deploy_pot(gm: Node, cell: Node) -> bool:
	var dr := gm.get_tree().root.get_node_or_null("DataRegistry")
	var pd := dr.call("get_plant", "flower_pot") as PlantData if dr != null else null
	if pd == null: return false
	var packed := load("res://scenes/plants/flower_pot.tscn") as PackedScene
	if packed == null: return false
	var p := packed.instantiate() as Node2D
	p.set_meta("free_event_plant", true)
	p.set_meta("map_fallback_pot", true)
	p.call("setup", pd, 1, int(cell.get("terrain_type")), 0)
	if not bool(cell.call("can_place_plant", pd)): p.free(); return false
	cell.call("place_carrier", p)
	gm.add_child(p)
	p.set("max_effective_health", POT_HP); p.set("current_health", POT_HP)
	p.call("_update_health_bar")
	return true

static func begin(gm: Node, wave_mod: Dictionary) -> void:
	if gm == null: return
	var disabled := str(wave_mod.get("id", "")) in ["conveyor", "wallnut_bowling"] or IZombieMode.is_active()
	gm.set_meta("map_fallback_enabled", not disabled)
	gm.set_meta("map_fallback_wave", -1)
	if disabled: return
	var grid := gm.get("grid_manager") as Node
	_spawn_rafts(gm, FULL_POOL_OPENING_RAFTS if FloodTerrainService.is_full_pool(grid) else RAFT_LIMIT)
	_spawn_pots(gm, POT_LIMIT)
	refresh_shelters(gm)
	var env := gm.get("environment_controller") as Node
	if env != null: env.get("soil").refresh_temperature(gm.get("grid_manager"), str(env.get("current_primary")), str(env.get("time_of_day")))

static func _spawn_pots(gm: Node, count: int) -> int:
	var grid := gm.get("grid_manager") as Node
	if grid == null or not RoofLayoutHelper.is_roof_active(grid): return 0
	var live := 0
	for p in grid.call("get_all_plants"):
		if bool(p.get_meta("map_fallback_pot", false)) and bool(p.get("is_active")) and not p.is_queued_for_deletion(): live += 1
	var remaining := mini(count, POT_LIMIT - live)
	var placed := 0
	for gp: Vector2i in POT_SLOTS:
		if remaining <= 0: return placed
		var cell := grid.call("get_cell", gp.y, gp.x) as Node
		if cell != null and int(cell.get("terrain_type")) != TerrainRule.TerrainType.WATER and not bool(cell.get("is_occupied")) and not bool(cell.call("has_carrier")) and not bool(cell.call("has_shell")):
			if _deploy_pot(gm, cell): remaining -= 1; placed += 1
	for col in [0, 1, 2, 3, 4, 5, 6, 7, 8]:
		for row in range(5):
			if remaining <= 0: return placed
			var cell := grid.call("get_cell", row, col) as Node
			if cell != null and int(cell.get("terrain_type")) != TerrainRule.TerrainType.WATER and not bool(cell.get("is_occupied")) and not bool(cell.call("has_carrier")) and not bool(cell.call("has_shell")):
				if _deploy_pot(gm, cell): remaining -= 1; placed += 1
	return placed

static func _raft_limit(grid: Node) -> int:
	return FULL_POOL_OPENING_RAFTS if FloodTerrainService.is_full_pool(grid) else RAFT_LIMIT

static func _spawn_rafts(gm: Node, count: int) -> int:
	var grid := gm.get("grid_manager") as Node
	if grid == null: return 0
	var live := 0
	for p in grid.call("get_all_plants"):
		if bool(p.get_meta("map_fallback_raft", false)) and bool(p.get("is_active")) and not p.is_queued_for_deletion(): live += 1
	var remaining := mini(count, _raft_limit(grid) - live)
	var placed := 0
	# Spawn opening lily pads from the left edge of each water lane.
	for col in [0, 1, 2, 3, 4, 5, 6, 7, 8]:
		for row in range(5):
			if remaining <= 0: return placed
			var cell := grid.call("get_cell", row, col) as Node
			if cell != null and int(cell.get("terrain_type")) == TerrainRule.TerrainType.WATER and not bool(cell.get("is_occupied")) and not bool(cell.call("has_carrier")) and not bool(cell.call("has_shell")):
				if _deploy(gm, cell): remaining -= 1; placed += 1
	return placed

static func on_flag(gm: Node) -> void:
	if not bool(gm.get_meta("map_fallback_enabled", false)): return
	var director: Node = gm.get("wave_director")
	var wave := int(director.get("sub_index")) if director != null else 0
	if int(gm.get_meta("map_fallback_wave", -1)) == wave: return
	gm.set_meta("map_fallback_wave", wave)
	refresh_shelters(gm)

static func get_opening_preview_plan(node: MapNode) -> Dictionary:
	if node == null or not node.is_combat_node(): return {"kind": "", "slots": []}
	if str(node.wave_mod.get("id", "")) in ["conveyor", "wallnut_bowling"]: return {"kind": "", "slots": []}
	if node.terrain_preset in ["roof", "scorch_roof"]: return {"kind": "flower_pot", "slots": POT_SLOTS.duplicate()}
	if FloodTerrainService.is_full_pool_preset(node.terrain_preset): return {"kind": "lily_pad", "slots": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)]}
	if node.terrain_preset == "roof_waterpark": return {"kind": "lily_pad", "slots": [Vector2i(0, 1), Vector2i(0, 3)]}
	if FloodWeatherService.is_flood_hazard(node.env_hazard):
		var slots: Array[Vector2i] = []
		for r_v in (FloodWeatherService.get_plan(node.env_hazard).get("deep_rows", []) as Array): slots.append(Vector2i(0, int(r_v)))
		if not slots.is_empty(): return {"kind": "lily_pad", "slots": slots.slice(0, RAFT_LIMIT)}
	return {"kind": "", "slots": []}

static func sync_seed_preview(backdrop_root: Control, node: MapNode, bg_rect: Rect2) -> void:
	if backdrop_root == null or not is_instance_valid(backdrop_root): return
	var old := backdrop_root.get_node_or_null("StreetOpeningCarriers")
	if old != null: backdrop_root.remove_child(old); old.queue_free()
	var plan := get_opening_preview_plan(node)
	var kind := str(plan.get("kind", ""))
	var slots: Array = plan.get("slots", []) as Array
	if kind == "" or slots.is_empty(): return
	var sf: SpriteFrames = VisualAssets.get_plant_frames(kind)
	var tex: Texture2D = sf.get_frame_texture("idle", 0) if (sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") > 0) else null
	if tex == null: return
	var layer := Control.new(); layer.name = "StreetOpeningCarriers"; layer.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop_root.add_child(layer)
	for gp_v in slots:
		var gp: Vector2i = gp_v as Vector2i
		var sp := TextureRect.new(); sp.texture = tex; sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp.size = Vector2(68.0, 68.0)
		sp.position = Vector2(bg_rect.position.x + bg_rect.size.x * (0.18 + float(gp.x) * 0.065), bg_rect.position.y + bg_rect.size.y * (0.18 + float(gp.y) * 0.145))
		layer.add_child(sp)

static func refresh_shelters(gm: Node) -> void:
	if not bool(gm.get_meta("map_fallback_enabled", false)): return
	var grid := gm.get("grid_manager") as Node
	var env := gm.get("environment_controller") as Node
	if grid == null or env == null: return
	var ws: Dictionary = env.call("get_weather_state")
	var temp := float(ws.get("ambient_temp", 22.0))
	var primary := str(ws.get("primary", "clear"))
	var kind := "cold" if primary in ["snow", "blizzard"] or temp <= 4.0 else ("hot" if primary == "heatwave" or temp >= 33.0 else "")
	var has_counter := kind != "" and _has_counter(gm, kind)
	var count := 0
	for row in range(5):
		for col in range(9):
			var cell := grid.call("get_cell", row, col) as Node
			if cell == null: continue
			if cell.has_meta("map_fallback_shelter"):
				if kind == "" or has_counter or str(cell.get_meta("map_fallback_shelter")) != kind:
					cell.remove_meta("map_fallback_shelter")
					var marker := cell.get_node_or_null("MapFallbackShelter")
					if marker != null: cell.remove_child(marker); marker.queue_free()
				else: count += 1
	if kind == "" or has_counter: return
	for row in [1, 3, 0, 4, 2]:
		for col in [2, 3, 1, 4, 0, 5, 6, 7, 8]:
			if count >= SHELTER_LIMIT: return
			var cell := grid.call("get_cell", row, col) as Node
			if cell == null or int(cell.get("terrain_type")) != TerrainRule.TerrainType.GRASS or cell.has_meta("map_fallback_shelter"): continue
			cell.set_meta("map_fallback_shelter", kind)
			var mark := FallbackMarker.new(); mark.name = "MapFallbackShelter"; mark.hot = kind == "hot"; cell.add_child(mark)
			count += 1; break

static func moderate_temperature(cell: Node, temperature: float, primary: String, base_temp: float) -> float:
	if cell == null: return temperature
	var kind := str(cell.get_meta("map_fallback_shelter", ""))
	if kind == "cold" and (primary in ["snow", "blizzard"] or base_temp <= 4.0) and temperature < 8.0: return lerpf(temperature, 20.0, 0.65)
	if kind == "hot" and (primary == "heatwave" or base_temp >= 33.0) and temperature >= 33.0: return lerpf(temperature, 26.0, 0.65)
	return temperature
