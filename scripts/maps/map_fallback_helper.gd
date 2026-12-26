extends RefCounted
class_name MapFallbackHelper

const RAFT_HP := 300.0
const RAFT_LIMIT := 2
const POT_HP := 300.0
const POT_LIMIT := 6
const POT_SLOTS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4), Vector2i(0, 2)
]
const SHELTER_LIMIT := 2

class FallbackMarker extends Node2D:
	var raft := false
	var pot := false
	var hot := false
	func _draw() -> void:
		if raft:
			draw_rect(Rect2(-41, 14, 82, 27), Color(0.27, 0.16, 0.08))
			for i in range(5):
				draw_rect(Rect2(-39 + i * 16, 16, 14, 23), Color(0.65, 0.40, 0.19))
				draw_line(Vector2(-37 + i * 16, 20), Vector2(-28 + i * 16, 32), Color(0.40, 0.22, 0.1), 1.4)
			for y in [19, 34]: draw_line(Vector2(-40, y), Vector2(40, y), Color(0.86, 0.70, 0.38), 3.0)
		elif pot:
			var body := PackedVector2Array([Vector2(-24, 12), Vector2(24, 12), Vector2(18, 36), Vector2(-18, 36)])
			draw_colored_polygon(body, Color(0.72, 0.39, 0.21))
			draw_polyline(PackedVector2Array([Vector2(-24, 12), Vector2(24, 12), Vector2(18, 36), Vector2(-18, 36), Vector2(-24, 12)]), Color(0.38, 0.18, 0.08), 2.0)
			draw_rect(Rect2(-28, 6, 56, 9), Color(0.82, 0.47, 0.26))
			draw_rect(Rect2(-28, 6, 56, 9), Color(0.38, 0.18, 0.08), false, 2.0)
			draw_rect(Rect2(-22, 8, 44, 5), Color(0.32, 0.22, 0.13))
		else:
			var col := Color(0.25, 0.85, 1.0, 0.42) if hot else Color(1.0, 0.77, 0.24, 0.42)
			draw_rect(Rect2(-44, -48, 88, 96), col, false, 3)
			draw_arc(Vector2(0, 27), 23, 0, TAU, 24, col, 3)
			for i in [-1, 0, 1]: draw_line(Vector2(i * 10, 18), Vector2(i * 10 + 3, 4), col, 2)

static func _rd(gm: Node) -> Node:
	return gm.get_tree().root.get_node_or_null("RunData") if gm != null and gm.is_inside_tree() else null

static func _has_counter(gm: Node, kind: String) -> bool:
	if kind == "water" and SecretSeedService.has_rule("waterworld"): return true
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
	p.set_meta("temp_carrier", true)
	p.set_meta("map_fallback_raft", true)
	p.call("setup", pd, 1, TerrainRule.TerrainType.WATER, 0)
	if not bool(cell.call("can_place_plant", pd)): p.free(); return false
	cell.call("place_carrier", p)
	gm.add_child(p)
	p.set("max_effective_health", RAFT_HP); p.set("current_health", RAFT_HP)
	var sp := p.get("anim_sprite") as CanvasItem
	if sp != null: sp.hide()
	var marker := FallbackMarker.new(); marker.raft = true; p.add_child(marker)
	p.call("_update_health_bar")
	return true

static func _deploy_pot(gm: Node, cell: Node) -> bool:
	var dr := gm.get_tree().root.get_node_or_null("DataRegistry")
	var pd := dr.call("get_plant", "flower_pot") as PlantData if dr != null else null
	if pd == null: return false
	var packed := load("res://scenes/plants/flower_pot.tscn") as PackedScene
	if packed == null: return false
	var p := packed.instantiate() as Node2D
	p.set_meta("temp_carrier", true)
	p.set_meta("map_fallback_pot", true)
	p.call("setup", pd, 1, int(cell.get("terrain_type")), 0)
	if not bool(cell.call("can_place_plant", pd)): p.free(); return false
	cell.call("place_carrier", p)
	gm.add_child(p)
	p.set("max_effective_health", POT_HP); p.set("current_health", POT_HP)
	var sp := p.get("anim_sprite") as CanvasItem
	if sp != null: sp.hide()
	var marker := FallbackMarker.new(); marker.pot = true; p.add_child(marker)
	p.call("_update_health_bar")
	return true

static func begin(gm: Node, wave_mod: Dictionary) -> void:
	if gm == null: return
	var disabled := str(wave_mod.get("id", "")) in ["conveyor", "wallnut_bowling"] or IZombieMode.is_active()
	gm.set_meta("map_fallback_enabled", not disabled)
	gm.set_meta("map_fallback_wave", -1)
	if disabled: return
	_spawn_rafts(gm, RAFT_LIMIT)
	_spawn_pots(gm, POT_LIMIT)
	refresh_shelters(gm)
	var env := gm.get("environment_controller") as Node
	if env != null: env.get("soil").refresh_temperature(gm.get("grid_manager"), str(env.get("current_primary")), str(env.get("time_of_day")))

static func _spawn_pots(gm: Node, count: int) -> int:
	var grid := gm.get("grid_manager") as Node
	if grid == null or not RoofLayoutHelper.is_roof_active(grid) or _has_counter(gm, "roof"): return 0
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
	for col in [1, 2, 0, 3, 4, 5, 6, 7, 8]:
		for row in range(5):
			if remaining <= 0: return placed
			var cell := grid.call("get_cell", row, col) as Node
			if cell != null and int(cell.get("terrain_type")) != TerrainRule.TerrainType.WATER and not bool(cell.get("is_occupied")) and not bool(cell.call("has_carrier")) and not bool(cell.call("has_shell")):
				if _deploy_pot(gm, cell): remaining -= 1; placed += 1
	return placed

static func _spawn_rafts(gm: Node, count: int) -> int:
	if _has_counter(gm, "water"): return 0
	var grid := gm.get("grid_manager") as Node
	if grid == null: return 0
	var live := 0
	for p in grid.call("get_all_plants"):
		if bool(p.get_meta("map_fallback_raft", false)) and bool(p.get("is_active")) and not p.is_queued_for_deletion(): live += 1
	var remaining := mini(count, RAFT_LIMIT - live)
	var placed := 0
	# Spread across water lanes first, then use the next rearward column.
	for col in [2, 3, 1, 4, 0, 5, 6, 7, 8]:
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
	# At most one replacement per flag wave, and never more than two live.
	if wave > 0:
		_spawn_rafts(gm, 1)
		_spawn_pots(gm, 2)
	refresh_shelters(gm)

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
