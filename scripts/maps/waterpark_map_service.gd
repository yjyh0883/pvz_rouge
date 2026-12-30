extends RefCounted
class_name WaterparkMapService

## 水域地图底图与屋顶滑道生命周期；不判断玩法来源。
const BG_FLOODED_DAY := "res://assets/backgrounds/lawn_flooded_yard_day.jpg"
const BG_FLOODED_NIGHT := "res://assets/backgrounds/lawn_flooded_yard_night.jpg"
const BG_ROOF_WATERPARK_DAY := "res://assets/backgrounds/lawn_roof_waterpark_day.jpg"
const BG_ROOF_WATERPARK_NIGHT := "res://assets/backgrounds/lawn_roof_waterpark_night.jpg"


static func sync_water_background(gm: Node) -> void:
	if gm == null:
		return
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return
	var bg := gm.get("background") as TextureRect
	if bg == null:
		return
	var cur_path := bg.texture.resource_path if bg.texture != null else ""
	var is_night := ("night" in cur_path)
	var target_path := ""
	if RoofLayoutHelper.is_roof_active(grid):
		_set_waterpark_active(grid, true)
		target_path = BG_ROOF_WATERPARK_NIGHT if is_night else BG_ROOF_WATERPARK_DAY
	elif FloodTerrainService.is_full_pool(grid):
		_set_waterpark_active(grid, false)
		target_path = BG_FLOODED_NIGHT if is_night else BG_FLOODED_DAY
	else:
		_set_waterpark_active(grid, false)
	if target_path != "" and ResourceLoader.exists(target_path):
		bg.texture = VisualAssets.get_texture(target_path)
		MobileBattleFraming.refresh_background_texture(bg)
	if WaterUnitVisualHelper.is_waterpark_roof(grid):
		RoofLayoutHelper.sync_grid_cells(grid)
	grid.notify_water_changed()


static func _set_waterpark_active(grid: Node, active: bool) -> void:
	grid.set_meta(WaterUnitVisualHelper.WATERPARK_META, active)


static func reset_slide_conveyor(gm: Node) -> void:
	if gm == null:
		return
	var grid := gm.get("grid_manager") as GridManager
	if grid != null and grid.water_lane_layer != null:
		grid.water_lane_layer.reset_slide_conveyor()


static func sync_pool_cleaners(gm: Node) -> void:
	FloodTerrainService.tint_pool_cleaners(gm)

