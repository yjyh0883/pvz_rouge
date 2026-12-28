extends RefCounted
class_name FloodTerrainService

## 地图洪水地形、开局睡莲支援与清洁船表现。调用方决定何时启用。
const FULL_POOL_META := "flood_full_pool"
const ACTIVE_META := "flood_active"
const TEX_POOL_CLEANER := "res://assets/tiles/pool_cleaner.png"

static var _pool_cleaner_frames: SpriteFrames = null


static func is_full_pool(grid: Node) -> bool:
	return grid != null and bool(grid.get_meta(FULL_POOL_META, false))


static func is_full_pool_preset(preset: String) -> bool:
	return preset in ["pool", "pool_canal", "flooded_yard"]


static func apply_water_terrain(grid: GridManager, preset: String, _wave_mod: Dictionary) -> void:
	if grid == null:
		return
	var full := is_full_pool_preset(preset)
	grid.set_meta(FULL_POOL_META, full)
	grid.set_meta(ACTIVE_META, true)
	grid.set_meta("flood_spawn_counter", 0)
	var rows_to_flood: Array[int] = [1, 3]
	if full:
		rows_to_flood = [0, 1, 2, 3, 4]
	for r in rows_to_flood:
		for c in range(GridManager.COLS):
			var cell := grid.get_cell(r, c)
			if cell != null:
				cell.set_terrain_type(TerrainRule.TerrainType.WATER)
	# 非泳池图确保陆地行不会意外残留墓碑压水
	if not full:
		for r in [0, 2, 4]:
			for c in range(GridManager.COLS):
				var cell := grid.get_cell(r, c)
				if cell != null and cell.terrain_type == TerrainRule.TerrainType.GRAVE and c < 5:
					cell.set_terrain_type(TerrainRule.TerrainType.GRASS)


static func sync_water_background(gm: Node) -> void:
	WaterparkMapService.sync_water_background(gm)


static func spawn_opening_lilies(gm: Node, bloom: bool = false) -> int:
	if gm == null:
		return 0
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return 0
	var full := is_full_pool(grid)
	var rows: Array[int] = [1, 3]
	if full:
		rows = [0, 1, 2, 3, 4]
	elif grid.has_meta(FloodWeatherService.DEEP_ROWS_META):
		rows.assign(grid.get_meta(FloodWeatherService.DEEP_ROWS_META, []))
	var cols: Array[int] = [0]
	if bloom:
		cols = [0, 1]
	var placed := 0
	for r in rows:
		for c in cols:
			if grid.get_terrain_at(r, c) == TerrainRule.TerrainType.WATER:
				if place_free_lily(gm, r, c) != null:
					placed += 1
	return placed


static func place_free_lily(gm: Node, row: int, col: int) -> Node:
	if gm == null:
		return null
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return null
	var cell := grid.get_cell(row, col)
	if cell == null or cell.has_carrier():
		return null
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml != null else null
	var pd: PlantData = dr.call("get_plant", "lily_pad") as PlantData if dr != null else null
	var sc := load("res://scenes/plants/lily_pad.tscn") as PackedScene
	if pd == null or sc == null:
		return null
	var lily := sc.instantiate() as PlantBase
	lily.set_meta("flood_free_lily", true)
	lily.set_meta("free_event_plant", true)
	lily.grid_pos = Vector2i(col, row)
	lily.position = grid.grid_to_world(row, col)
	lily.setup(pd, 1, TerrainRule.TerrainType.WATER, 0)
	gm.add_child(lily)
	grid.place_plant(lily, row, col)
	return lily


static func tint_pool_cleaners(gm: Node) -> void:
	if gm == null:
		return
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return
	var is_wp := WaterUnitVisualHelper.is_waterpark_roof(grid)
	for ch in gm.get_children():
		if ch is LawnMower:
			var r := int(ch.get("row"))
			if is_wp:
				(ch as Node2D).position = WaterUnitVisualHelper.get_mower_pos(r)
			if grid.get_terrain_at(r, 0) == TerrainRule.TerrainType.WATER:
				apply_pool_cleaner_visual(ch)
				if is_wp:
					var shd := ch.get_node_or_null("Shadow") as CanvasItem
					if shd != null: shd.visible = false
					var sp := ch.get_node_or_null("AnimSprite") as Node2D
					if sp != null:
						sp.scale = Vector2(0.72, 0.72)
						sp.rotation = -0.19
					WaterUnitVisualHelper.attach_cleaner_water_ring(ch)
			elif is_wp:
				var lsp := ch.get_node_or_null("AnimSprite") as Node2D
				if lsp != null: lsp.scale = Vector2(0.92, 0.92)
				if ch.has_method("sync_roof_posture"): ch.call("sync_roof_posture", grid)


static func _get_pool_cleaner_frames() -> SpriteFrames:
	if _pool_cleaner_frames != null:
		return _pool_cleaner_frames
	var tex := VisualAssets.get_texture(TEX_POOL_CLEANER)
	if tex == null:
		return null
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for anim_name in ["idle", "run"]:
		sf.add_animation(anim_name)
		sf.set_animation_loop(anim_name, anim_name == "run")
		sf.set_animation_speed(anim_name, 8.0)
		sf.add_frame(anim_name, tex)
	_pool_cleaner_frames = sf
	return _pool_cleaner_frames


static func apply_pool_cleaner_visual(mower: Node) -> void:
	if mower == null or not is_instance_valid(mower):
		return
	var sf := _get_pool_cleaner_frames()
	var anim := mower.get_node_or_null("AnimSprite") as AnimatedSprite2D
	if anim != null and sf != null:
		anim.sprite_frames = sf
		anim.scale = Vector2(0.95, 0.95)
		anim.play("idle")
		if DisplayServer.get_name() != "headless" and anim.is_inside_tree() and not bool(mower.get_meta("pool_cleaner_visual", false)):
			var tw := anim.create_tween().set_loops()
			tw.tween_property(anim, "position:y", -2.5, 0.75).set_trans(Tween.TRANS_SINE)
			tw.tween_property(anim, "position:y", 1.5, 0.75).set_trans(Tween.TRANS_SINE)
	if mower is CanvasItem:
		(mower as CanvasItem).modulate = Color.WHITE
	mower.set_meta("pool_cleaner_visual", true)


static func is_flood_preset(preset: String) -> bool:
	return preset in ["flooded_yard", "roof_waterpark"]


static func is_active(grid: Node) -> bool:
	return grid != null and (bool(grid.get_meta(ACTIVE_META, false)) or is_full_pool(grid) or WaterUnitVisualHelper.is_waterpark_roof(grid))


static func reset_grid(grid: Node) -> void:
	if grid == null:
		return
	grid.set_meta(ACTIVE_META, false)
	grid.set_meta(FULL_POOL_META, false)
	grid.set_meta(WaterUnitVisualHelper.WATERPARK_META, false)
	grid.set_meta("flood_spawn_counter", 0)
	if grid.has_meta("flood_aquatic_speed_mult"): grid.remove_meta("flood_aquatic_speed_mult")
	for key in [FloodWeatherService.DEEP_ROWS_META, FloodWeatherService.PLAN_META, "flood_puddle_elapsed", "flood_puddle_index", "flood_puddle_warned_at"]:
		if grid.has_meta(key): grid.remove_meta(key)


static func get_plant_stat_mult(plant: Node, stat: String) -> float:
	if plant == null or not plant.is_inside_tree() or stat != "attack_cooldown":
		return 1.0
	var grid := plant.get_tree().get_first_node_in_group("grid_manager")
	if grid == null or (not is_active(grid) and not grid.has_meta("flood_aquatic_speed_mult")) or not WaterUnitVisualHelper.is_aquatic_plant(plant):
		return 1.0
	var speed_mult := float(grid.get_meta("flood_aquatic_speed_mult", 1.15 if is_full_pool(grid) else 1.0))
	return 1.0 / maxf(0.25, speed_mult)
