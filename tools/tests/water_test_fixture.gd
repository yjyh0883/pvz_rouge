extends RefCounted
class_name WaterTestFixture

static func ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)

static func start_run(r: Node, seed: int = 709) -> Node:
	var rd := r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", seed)
	return rd

static func make(r: Node) -> Dictionary:
	var h := Node2D.new(); h.name = "WaterTerrainSandbox"; r.add_child(h)
	var g := GridManager.new(); h.add_child(g)
	await r.get_tree().process_frame
	return {"holder":h,"grid":g}

static func clean(r: Node, sb: Dictionary) -> void:
	var h := sb.get("holder") as Node
	if h != null and is_instance_valid(h): h.queue_free()
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame
	await r.get_tree().process_frame

static func spawn_plant(h: Node, pid: String, row: int, col: int, g: GridManager) -> PlantBase:
	var dr := h.get_node("/root/DataRegistry")
	var pd := dr.call("get_plant", pid) as PlantData
	var sc := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p := sc.instantiate() as PlantBase
	p.grid_pos = Vector2i(col, row)
	p.position = g.grid_to_world(row, col)
	p.setup(pd, 1, g.get_terrain_at(row, col), 0)
	h.add_child(p)
	g.place_plant(p, row, col)
	return p


static func is_planned_water_row(node: MapNode, entry: Dictionary) -> bool:
	if node == null or not FloodSpawnHelper.is_planned_aquatic(entry): return false
	var row := int(entry.get("row",-1))
	if node.terrain_preset == "flooded_yard": return row >= 0 and row < 5
	if node.terrain_preset == "roof_waterpark": return row in [1,3]
	return FloodWeatherService.is_flood_hazard(node.env_hazard) and row in FloodWeatherService.get_plan(node.env_hazard).get("deep_rows",[])
