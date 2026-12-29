extends RefCounted
class_name FloodWeatherService

## 预先生成可存档的深水行与浅水预警坐标；战中绝不修改已种植格。
const ID := "flood_rain"
const PLAN_KEY := "flood_plan"
const DEEP_ROWS_META := "flood_weather_deep_rows"
const PLAN_META := "flood_weather_plan"
const WARN_SECONDS := 2.0
const FIRST_WARNING := 4.0
const PUDDLE_INTERVAL := 2.5


static func get_weather_def() -> Dictionary:
	return {"name": "暴雨内涝", "sky_sun_mult": 1.3, "darkness": [0.2, 0.34, 0.42],
		"temp_day": 14.0, "temp_night": 10.0, "tint": Color(0.06, 0.14, 0.28, 0.32),
		"dur": [26.0, 38.0], "exp_bonus": 0.15, "wind": 0.45, "icon": "res://assets/weather/icon_rain.png",
		"desc": "战前确定深水泳道，战中预警浅水坑；水生植物更适应持续降雨。"}


static func visual_primary(primary: String) -> String:
	return "rain" if primary == ID else primary


static func is_flood_hazard(hazard: Dictionary) -> bool:
	return str(hazard.get("primary", hazard.get("id", ""))) == ID


static func get_plan(hazard: Dictionary) -> Dictionary:
	var plan: Variant = hazard.get(PLAN_KEY, {})
	return plan if plan is Dictionary else {}


static func can_offer(act: int, global_floor: int, node_type: int, terrain_preset: String, wave_mod: Dictionary = {}) -> bool:
	if act < 1 or act > 3 or global_floor < [7, 13, 25][act - 1] or node_type != MapNode.NodeType.BATTLE:
		return false
	if str(wave_mod.get("id", "")) in ["elite", "boss", "act_boss", "early_boss_t1", "early_boss_t2", "grave_ambush", "conveyor", "wallnut_bowling"]:
		return false
	# 避免在墓地/冰面/已有泳池/屋顶滑道或主题高危地形上叠加内涝。
	return terrain_preset in ["standard", "power_tiles", "sun_ruins", "lava_rift", "chinese_garden"]


static func build_plan(act: int, floor_idx: int, terrain_preset: String, rng: RandomNumberGenerator) -> Dictionary:
	act = clampi(act, 1, 3)
	if rng == null:
		rng = RunRngService.derive_rng(1, ID, act, floor_idx)
	var rows: Array[int] = [0, 4]
	RunRngService.shuffle_array(rows, rng)
	var deep_count: int = rng.randi_range(0, 1) if act == 1 else (1 if act == 2 else rng.randi_range(1, 2))
	rows.resize(deep_count); rows.sort()
	var possible: Array[Dictionary] = []
	for r in range(GridManager.ROWS):
		if r in rows:
			continue
		for c in [0, 1, 3, 4, 7, 8]:
			if r == 2 and c == 1:
				continue
			possible.append({"row": r, "col": c})
	RunRngService.shuffle_array(possible, rng)
	var low: int = [2, 3, 4][act - 1]
	var high: int = [3, 5, 6][act - 1]
	possible.resize(mini(possible.size(), rng.randi_range(low, high)))
	return {"act": act, "floor": floor_idx, "deep_rows": rows, "shallow_cells": possible,
		"spawn_rate": [0.10, 0.15, 0.20][act - 1], "aquatic_speed_mult": 1.15 if act == 3 else 1.10}


static func describe_plan(hazard: Dictionary) -> String:
	var plan := get_plan(hazard)
	var rows: Array[String] = []
	for row in plan.get("deep_rows", []):
		rows.append(str(int(row) + 1))
	return "深水行：%s；浅水坑 %d 格（落水前预警 2 秒）；水路怪 %d%%；水生攻速 +%d%%" % [
		"、".join(rows) if not rows.is_empty() else "无", plan.get("shallow_cells", []).size(),
		roundi(float(plan.get("spawn_rate", 0.0)) * 100.0) if not rows.is_empty() else 0,
		roundi((float(plan.get("aquatic_speed_mult", 1.0)) - 1.0) * 100.0)]


static func make_hazard(act: int, global_floor: int, terrain_preset: String, time_of_day: String, rng: RandomNumberGenerator) -> Dictionary:
	var def := get_weather_def()
	var hazard := {"id": ID, "name": def["name"], "primary": ID, "overlay": "none",
		"timeline": [{"primary": ID, "overlay": "none", "duration": 9999.0}],
		"forecast_short": def["name"], "time_of_day": time_of_day, "is_cold": false,
		"intensity": 1.0, "exp_mult": 1.15, PLAN_KEY: build_plan(act, global_floor, terrain_preset, rng)}
	hazard["desc"] = describe_plan(hazard)
	return hazard


static func _empty_cell(cell: Cell) -> bool:
	return cell != null and not cell.is_occupied and not cell.has_carrier() and not cell.has_shell()


static func apply_battle_plan(gm: Node, hazard: Dictionary) -> Array[int]:
	var actual: Array[int] = []
	if gm == null or not is_flood_hazard(hazard):
		return actual
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return actual
	var plan := get_plan(hazard)
	# 行级原子检查：不可把已有植物的任何格改为水，整行跳过。
	for row_v in plan.get("deep_rows", []):
		var row := int(row_v)
		if row < 0 or row >= GridManager.ROWS or row in actual:
			continue
		var safe := true
		for c in range(GridManager.COLS):
			var cell := grid.get_cell(row, c)
			if not _empty_cell(cell) or cell.terrain_type == TerrainRule.TerrainType.GRAVE:
				safe = false; break
		if not safe:
			continue
		for c in range(GridManager.COLS):
			grid.get_cell(row, c).set_terrain_type(TerrainRule.TerrainType.WATER)
		actual.append(row)
	grid.set_meta(DEEP_ROWS_META, actual)
	grid.set_meta(PLAN_META, plan.duplicate(true))
	grid.set_meta(FloodTerrainService.ACTIVE_META, not actual.is_empty())
	grid.set_meta("flood_aquatic_speed_mult", float(plan.get("aquatic_speed_mult", 1.0)))
	grid.set_meta("flood_puddle_elapsed", 0.0)
	grid.set_meta("flood_puddle_index", 0)
	grid.set_meta("flood_puddle_warned_at", -1.0)
	grid.notify_water_changed()
	return actual


static func can_add_shallow(grid: GridManager, row: int, col: int) -> bool:
	if grid == null:
		return false
	var cell := grid.get_cell(row, col)
	return _empty_cell(cell) and cell.terrain_type == TerrainRule.TerrainType.GRASS


static func tick_shallow_puddles(gm: Node, soil: SoilEcologyService, delta: float, primary: String) -> void:
	if primary != ID or gm == null or soil == null:
		return
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return
	var plan: Dictionary = grid.get_meta(PLAN_META, {})
	var cells: Array = plan.get("shallow_cells", [])
	var idx := int(grid.get_meta("flood_puddle_index", 0))
	if idx >= cells.size():
		return
	var elapsed := float(grid.get_meta("flood_puddle_elapsed", 0.0)) + delta
	grid.set_meta("flood_puddle_elapsed", elapsed)
	var raw: Dictionary = cells[idx]
	var row := int(raw.get("row", -1)); var col := int(raw.get("col", -1))
	var due := FIRST_WARNING + PUDDLE_INTERVAL * idx
	var warned_at := float(grid.get_meta("flood_puddle_warned_at", -1.0))
	if warned_at < 0.0:
		if elapsed < due:
			return
		if not can_add_shallow(grid, row, col):
			grid.set_meta("flood_puddle_index", idx + 1)
			return
		grid.set_meta("flood_puddle_warned_at", elapsed)
		if DisplayServer.get_name() != "headless":
			var pos := grid.grid_to_world(row, col)
			FeedbackFX.spawn_ring_burst(gm, pos, Color(0.30, 0.75, 1.0, 0.9), 44.0, WARN_SECONDS)
		return
	# 不论帧率/掉帧，至少保留实际 2s 预警。玩家抢种后跳过本格。
	if elapsed < warned_at + WARN_SECONDS:
		return
	if can_add_shallow(grid, row, col):
		soil.splash_puddle(row, col, 1.18, grid)
	grid.set_meta("flood_puddle_index", idx + 1)
	grid.set_meta("flood_puddle_warned_at", -1.0)
