extends RefCounted
class_name SoilEcologyService



enum TempZone{EXTREME_COLD, CHILLY, COMFORT, HOT, SCORCHING}

const ROWS: = 5
const COLS: = 9
const CELL_COUNT: = 45

var _cells: Array[Dictionary] = []; var season_index: int = -1; var is_ice_map: bool = false
var row_warmth_timers: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var row_warmth_stars: Array[int] = [1, 1, 1, 1, 1]

var _puddle_spawn_timer: float = 6.5
var _blizzard_ice_timer: float = 9.0
var _temp_timer: float = 0.0
var _eco_tick_timer: float = 0.0
var _puddle_textures: Array[Texture2D] = []
var _tex_loaded: bool = false


func _init() -> void : reset(null)

func reset(grid: Node = null) -> void :
	_cells.clear()
	for r in range(ROWS):
		for c in range(COLS):
			_cells.append({"wetness": 0.0, "puddle_level": 0, "puddle_tex_idx": (r * 3 + c * 5) % 4, "temp_c": 22.0, "temp_zone": TempZone.COMFORT, "temp_ice_timer": 0.0, "warmed": false, "cooled": false})
	for r in range(5): row_warmth_timers[r] = 0.0;row_warmth_stars[r] = 1
	_puddle_spawn_timer = 6.5;_blizzard_ice_timer = 9.0;_temp_timer = 0.0;_eco_tick_timer = 0.0
	if grid != null: refresh_temperature(grid, "clear", "day")

func _ensure_puddle_textures() -> void :
	if _tex_loaded: return
	_tex_loaded = true
	for fn: String in ["puddle_1.png", "puddle_2.png", "puddle_3.png", "puddle_var.png"]:
		var p: = "res://assets/weather/" + fn
		if ResourceLoader.exists(p):
			var tx: = load(p) as Texture2D
			if tx != null: _puddle_textures.append(tx)

func _idx(row: int, col: int) -> int:
	return clampi(row, 0, ROWS - 1) * COLS + clampi(col, 0, COLS - 1)

func get_cell_state(row: int, col: int) -> Dictionary:
	if row < 0 or row >= ROWS or col < 0 or col >= COLS:
		return {"wetness": 0.0, "puddle_level": 0, "temp_c": 22.0, "temp_zone": TempZone.COMFORT, "warmed": false}
	return _cells[_idx(row, col)]

func is_cell_warmed(row: int, col: int) -> bool: return bool(get_cell_state(row, col).get("warmed", false))

func count_active_puddles() -> int:
	var n: = 0
	for st in _cells:
		if int(st.get("puddle_level", 0)) >= 1: n += 1
	return n

func can_place_plant(row: int, col: int, pd: PlantData, grid: Node = null) -> Dictionary:
	if pd == null: return {"ok": false, "reason": "无效植物卡"}
	var plv: = int(get_cell_state(row, col).get("puddle_level", 0))
	var cell: = grid.call("get_cell", row, col) as Node if (grid != null and grid.has_method("get_cell")) else null
	var is_water: = cell != null and int(cell.get("terrain_type")) == TerrainRule.TerrainType.WATER
	var car_id: = str(cell.call("get_carrier_id")) if (cell != null and cell.has_method("get_carrier_id")) else ""
	if pd.plant_id == "lily_pad":
		return {"ok": true, "reason": ""}
	if pd.plant_id == "sea_shroom":
		if not is_water and plv < 1:
			return {"ok": false, "reason": "%s 需种植在水面或积水(水坑)格上！" % pd.plant_name}
		return {"ok": true, "reason": ""}
	if pd.plant_id == "flower_pot":
		if is_water or plv >= 2:
			return {"ok": false, "reason": "深水环境无法放置花盆，请使用睡莲！"}
		return {"ok": true, "reason": ""}
	if pd.plant_id == "blover":
		return {"ok": true, "reason": ""}
	if CellSlotHelper.is_upgrade_card(pd) and cell != null and CellSlotHelper.get_upgrade_target(cell, pd.upgrade_from) != null:
		return {"ok": true, "reason": ""}
	if plv >= 2 and not ("aquatic" in pd.tags) and car_id != "lily_pad":
		return {"ok": false, "reason": "积水过深（深水坑），请先种睡莲或套底托举！"}
	return {"ok": true, "reason": ""}


func on_row_flame(row: int, grid: Node, star_level: int = 1, col: int = -1, primary: String = "clear", time_of_day: String = "day") -> Dictionary:
	return RowWarmthHelper.apply_row_flame_effects(self, row, grid, star_level, col, primary, time_of_day)

func set_cell_puddle_for_test(row: int, col: int, level: int) -> void :
	if row < 0 or row >= ROWS or col < 0 or col >= COLS: return
	var st: = _cells[_idx(row, col)]; var lv: = clampi(level, 0, 2)
	st["puddle_level"] = lv;st["wetness"] = 1.75 if lv >= 2 else (0.95 if lv == 1 else 0.0)

func splash_puddle(row: int, col: int, wetness_val: float = 1.18, grid: Node = null) -> bool:
	if row < 0 or row >= ROWS or col < 0 or col >= COLS: return false
	var cell: Node = grid.call("get_cell", row, col) as Node if (grid != null and grid.has_method("get_cell")) else null
	if cell != null and int(cell.get("terrain_type")) in [TerrainRule.TerrainType.WATER, TerrainRule.TerrainType.LAVA_TILE, TerrainRule.TerrainType.GRAVE]: return false
	var st: Dictionary = _cells[_idx(row, col)]
	if bool(st.get("warmed", false)): return false
	st["wetness"] = maxf(float(st.get("wetness", 0.0)), wetness_val); st["puddle_level"] = maxi(int(st.get("puddle_level", 0)), 1)
	return true

func tick(delta: float, primary: String, overlay: String, time_of_day: String, grid: Node, gm: Node, tailwind_active: bool = false) -> void :
	if grid == null: return
	for r in range(5):
		if row_warmth_timers[r] > 0.0:
			row_warmth_timers[r] = maxf(0.0, row_warmth_timers[r] - delta)
			if row_warmth_timers[r] <= 0.0: row_warmth_stars[r] = 1
	_tick_temp_ice(delta, primary, grid, gm);_tick_puddles(delta, primary, grid, tailwind_active)
	_temp_timer -= delta
	if _temp_timer <= 0.0: _temp_timer = 0.25;refresh_temperature(grid, primary, time_of_day, season_index)
	_eco_tick_timer -= delta
	if _eco_tick_timer <= 0.0: _eco_tick_timer = 0.5;_tick_plant_ecology(0.5, primary, overlay, time_of_day, grid)

func _tick_temp_ice(delta: float, primary: String, grid: Node, _gm: Node) -> void :
	var active_ice: = 0
	for r in range(ROWS):
		for c in range(COLS):
			var st: = _cells[_idx(r, c)]; var rem: = float(st["temp_ice_timer"])
			if rem > 0.0:
				rem = maxf(0.0, rem - delta);st["temp_ice_timer"] = rem
				if rem <= 0.0:
					var cell: = grid.call("get_cell", r, c) as Node
					if cell != null and int(cell.get("terrain_type")) == TerrainRule.TerrainType.ICE: cell.call("set_terrain_type", TerrainRule.TerrainType.GRASS)
				else: active_ice += 1
	if primary != "blizzard": _blizzard_ice_timer = 9.0;return
	if FrozenLakeService.is_active(grid): return
	_blizzard_ice_timer -= delta
	if _blizzard_ice_timer > 0.0 or active_ice >= 2: return
	_blizzard_ice_timer = 14.0
	var cands: Array[Vector2i] = []
	for r in range(ROWS):
		for c in range(4, 8):
			var cell: = grid.call("get_cell", r, c) as Node; var st: = _cells[_idx(r, c)]
			if cell != null and int(cell.get("terrain_type")) == TerrainRule.TerrainType.GRASS and not bool(cell.get("is_occupied")) and not bool(st["warmed"]) and float(st["temp_c"]) <= -8.0:
				cands.append(Vector2i(c, r))
	if not cands.is_empty():
		var pick: = cands[randi() % cands.size()]; var pcell: = grid.call("get_cell", pick.y, pick.x) as Node
		if pcell != null:
			pcell.call("set_terrain_type", TerrainRule.TerrainType.ICE);_cells[_idx(pick.y, pick.x)]["temp_ice_timer"] = 15.0


func _tick_puddles(delta: float, primary: String, grid: Node, tailwind_active: bool = false) -> void :
	var is_raining: = primary in ["rain", "thunderstorm"]
	var evap_rate: = 0.2 if primary == "heatwave" else (0.08 if primary == "clear" else (0.045 if primary == "overcast" else 0.03))
	if tailwind_active: evap_rate = maxf(evap_rate, 0.08) * 3.0
	var rain_rate: = 0.1 if primary == "thunderstorm" else 0.075

	for r in range(ROWS):
		for c in range(COLS):
			var st: = _cells[_idx(r, c)]
			var cell: = grid.call("get_cell", r, c) as Node
			if cell == null or int(cell.get("terrain_type")) in [TerrainRule.TerrainType.WATER, TerrainRule.TerrainType.LAVA_TILE, TerrainRule.TerrainType.GRAVE]:
				st["wetness"] = 0.0
				st["puddle_level"] = 0
				continue
			var w: = float(st["wetness"])
			if bool(st["warmed"]):
				w = maxf(0.0, w - 0.22 * delta)
			elif tailwind_active and is_raining:
				w = maxf(0.0, w - evap_rate * 0.65 * delta)
			elif is_raining:
				var umb: = EcoAuraHelper.find_covering_umbrella(grid, r, c)
				var umb_m: = 0.2 if umb != null else 1.0
				if int(st["puddle_level"]) >= 1 or w > 0.05:
					w = minf(2.0, w + rain_rate * umb_m * delta)
			else:
				w = maxf(0.0, w - evap_rate * delta)
			st["wetness"] = w
			st["puddle_level"] = 2 if w >= 1.5 else (1 if w >= 0.7 else 0)

	if not is_raining:
		_puddle_spawn_timer = 6.5
		return
	_puddle_spawn_timer -= delta
	if _puddle_spawn_timer > 0.0:
		return
	_puddle_spawn_timer = 6.5 if primary == "thunderstorm" else 8.5

	var active: = 0
	var cands: Array[Vector2i] = []
	for r in range(ROWS):
		for c in range(1, COLS - 1):
			var st: = _cells[_idx(r, c)]
			if int(st["puddle_level"]) >= 1:
				active += 1
				continue
			var cell: = grid.call("get_cell", r, c) as Node
			if cell != null and int(cell.get("terrain_type")) == TerrainRule.TerrainType.GRASS and not bool(st["warmed"]) and EcoAuraHelper.find_covering_umbrella(grid, r, c) == null:
				cands.append(Vector2i(c, r))
	var cap: = 6 if primary == "thunderstorm" else 5
	if active >= cap or cands.is_empty():
		return
	cands.shuffle()
	var n_new: = mini(1 if active >= cap - 1 else 2, cands.size())
	for i in range(n_new):
		var st: = _cells[_idx(cands[i].y, cands[i].x)]
		st["wetness"] = maxf(float(st["wetness"]), 0.78)
		st["puddle_level"] = 1


func refresh_temperature(grid: Node, primary: String, time_of_day: String, p_season_index: int = -99) -> void :
	if grid == null:
		return
	var eff_season: = season_index if p_season_index == -99 else p_season_index
	if p_season_index != -99: season_index = p_season_index
	var base_t: = WeatherCatalog.get_ambient_temp(primary, time_of_day, eff_season) - (6.0 if is_ice_map else 0.0)
	for r in range(ROWS):
		for c in range(COLS):
			var st: = _cells[_idx(r, c)]
			st["temp_c"] = base_t
			st["warmed"] = false
			st["cooled"] = false

	for r in range(ROWS):
		for c in range(COLS):
			var cell: = grid.call("get_cell", r, c) as Node
			if cell == null:
				continue
			var st: = _cells[_idx(r, c)]
			match int(cell.get("terrain_type")):
				TerrainRule.TerrainType.ICE:
					st["temp_c"] = float(st["temp_c"]) - 10.0
					st["cooled"] = true
				TerrainRule.TerrainType.SUN_TILE:
					st["temp_c"] = float(st["temp_c"]) + 3.0
				TerrainRule.TerrainType.WATER:
					st["temp_c"] = float(st["temp_c"]) - 4.0
				TerrainRule.TerrainType.LAVA_TILE:
					st["temp_c"] = float(st["temp_c"]) + 16.0
					st["warmed"] = true
					for dr: int in [-1, 0, 1]:
						for dc: int in [-1, 0, 1]:
							if absi(dr) + absi(dc) == 1 and r + dr >= 0 and r + dr < ROWS and c + dc >= 0 and c + dc < COLS:
								var nst: = _cells[_idx(r + dr, c + dc)]
								nst["temp_c"] = float(nst["temp_c"]) + 10.0
								nst["warmed"] = true
			var plv: = int(st["puddle_level"])
			if plv == 1:
				st["temp_c"] = float(st["temp_c"]) - 3.0
			elif plv >= 2:
				st["temp_c"] = float(st["temp_c"]) - 5.0

	EcoAuraHelper.apply_plant_thermal_auras(_cells, grid, base_t)

	for r in range(ROWS):
		var row_warm: = row_warmth_timers[r] > 0.0
		for c in range(COLS):
			var st: = _cells[_idx(r, c)]
			if row_warm:
				st["temp_c"] = minf(maxf(float(st["temp_c"]), 18.0), 31.0) if base_t < 30.0 else float(st["temp_c"])
				st["warmed"] = true
			var t: = MapFallbackHelper.moderate_temperature(grid.call("get_cell", r, c), float(st["temp_c"]), primary, base_t); st["temp_c"] = t
			st["temp_zone"] = TempZone.EXTREME_COLD if t <= -10.0 else (TempZone.CHILLY if t <= 4.0 else (TempZone.COMFORT if t < 33.0 else (TempZone.HOT if t < 41.0 else TempZone.SCORCHING)))


func _tick_plant_ecology(dt: float, primary: String, overlay: String, time_of_day: String, grid: Node) -> void :
	var plants: Array = grid.call("get_all_plants") as Array if grid.has_method("get_all_plants") else []
	for p_v in plants:
		var p: = p_v as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var gp: Vector2i = p.get("grid_pos") as Vector2i
		var cell_eco: = get_cell_state(gp.y, gp.x)
		ElementStatusHelper.sync_lava_health(p); var res: = WeatherAdaptability.evaluate_plant_eco(p, primary, overlay, time_of_day, cell_eco, dt)
		if p.has_method("set_eco_status"):
			p.call("set_eco_status", str(res["status"]))
		var dps_ratio: = float(res.get("dps_ratio", 0.0))
		if dps_ratio > 0.0 and p.has_method("take_eco_damage"):
			var max_hp: = float(p.get("max_effective_health"))
			p.call("take_eco_damage", maxf(1.0, max_hp * dps_ratio * dt), str(res.get("dmg_kind", "eco")))
		var heal_ratio: = float(res.get("heal_ratio", 0.0))
		if heal_ratio > 0.0 and p.has_method("heal_eco"):
			var max_hp: = float(p.get("max_effective_health"))
			p.call("heal_eco", max_hp * heal_ratio * dt)


func get_render_snapshot(grid: Node, primary: String, time_of_day: String) -> Dictionary:
	_ensure_puddle_textures()
	var puddles: Array[Dictionary] = []
	var warm_cells: Array[Vector2] = []
	var scorch_cells: Array[Vector2] = []
	if grid == null:
		return {"puddles": puddles, "warm_cells": warm_cells, "scorch_cells": scorch_cells}
	var show_warm: = primary in ["snow", "blizzard", "hail"] or time_of_day == "night"
	for r in range(ROWS):
		for c in range(COLS):
			var st: = _cells[_idx(r, c)]
			var wpos: = grid.call("grid_to_world", r, c) as Vector2
			var plv: = int(st["puddle_level"])
			if plv >= 1 and not _puddle_textures.is_empty():
				var ptex: = _puddle_textures[int(st["puddle_tex_idx"]) % _puddle_textures.size()]
				var sc: = 0.44 if plv == 1 else 0.62
				var col: = Color(0.84, 0.94, 1.0, 0.3) if plv == 1 else Color(0.56, 0.78, 0.96, 0.5)
				puddles.append({"tex": ptex, "pos": wpos + Vector2(0.0, 14.0), "size": ptex.get_size() * sc, "col": col, "level": plv})
			if (show_warm and bool(st["warmed"])) or row_warmth_timers[r] > 0.0:
				warm_cells.append(wpos)
			if int(st["temp_zone"]) >= TempZone.HOT:
				scorch_cells.append(wpos)
	return {"puddles": puddles, "warm_cells": warm_cells, "scorch_cells": scorch_cells}
