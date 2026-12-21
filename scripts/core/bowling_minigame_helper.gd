extends RefCounted
class_name BowlingMinigameHelper



const MAX_LAUNCH_COL: = 3
const SPAWN_INTERVAL: = 3.2
const WEIGHTS: = [
	{"id": "wallnut", "w": 65.0}, 
	{"id": "explode_o_nut", "w": 25.0}, 
	{"id": "giant_wallnut", "w": 10.0}, 
]
const CARD_TEX_PATHS: = {
	"explode_o_nut": "res://assets/cards/bowling/card_explode_o_nut_bowling.png", 
	"giant_wallnut": "res://assets/cards/bowling/card_giant_wallnut_bowling.png", 
}


static func pick_opening_id(slot_idx: int) -> String:
	if slot_idx == 0:
		return "wallnut"
	if slot_idx == 1:
		return "explode_o_nut" if randf() < 0.55 else "wallnut"
	return "giant_wallnut" if randf() < 0.4 else "explode_o_nut"


static func pick_card_id() -> String:
	var total: = 0.0
	for e in WEIGHTS:
		total += float(e["w"])
	var r: = randf() * total
	var acc: = 0.0
	for e in WEIGHTS:
		acc += float(e["w"])
		if r <= acc:
			return str(e["id"])
	return "wallnut"


static func get_card_texture(pid: String) -> Texture2D:
	if CARD_TEX_PATHS.has(pid):
		var path: = str(CARD_TEX_PATHS[pid])
		if ResourceLoader.exists(path):
			return VisualAssets.get_texture(path)
	return VisualAssets.get_plant_portrait(pid)


static func try_launch_bowling_nut(gm: GameManager, pid: String, grid_pos: Vector2i) -> bool:
	if gm == null or gm.grid_manager == null:
		return false
	if grid_pos.x > MAX_LAUNCH_COL:
		if gm.hud and gm.hud.has_method("show_toast"):
			gm.hud.show_toast("请在红线左侧投球", Color(1.0, 0.46, 0.36))
		return false
	var cell: = gm.grid_manager.get_cell(grid_pos.y, grid_pos.x)
	if cell == null or cell.is_occupied:
		return false
	var pd: = DataRegistry.get_plant(pid)
	var ps: = load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	if pd == null or ps == null:
		return false
	var plant: = ps.instantiate() as PlantBase
	plant.set_meta("bowling_mode", true)
	plant.set_meta("from_conveyor", true)
	plant.setup(pd, 1, cell.terrain_type, 0)
	plant.grid_pos = grid_pos
	plant.position = gm.grid_manager.grid_to_world(grid_pos.y, grid_pos.x)
	gm.add_child(plant)
	if plant.has_method("start_rolling"):
		plant.call("start_rolling")
	FeedbackFX.spawn_ring_burst(gm, plant.position, Color(1.0, 0.86, 0.32, 0.85), 40.0, 0.22)
	return true
