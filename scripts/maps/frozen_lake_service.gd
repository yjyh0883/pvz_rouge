extends RefCounted
class_name FrozenLakeService

## 独立「冰封湖面」地形机制：重型僵尸撞击 / 火系植物融冰 -> 逐级开裂 -> 2s 视觉预警 -> 破冰变水格（不秒杀植物）
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const PRESET_ID: String = "frozen_lake"
const ACTIVE_META: String = "frozen_lake_active"
const STATE_META: String = "frozen_lake_state"
const LAYER_NAME: String = "FrozenLakeLayer"
const SAMPLE_ACC_META: String = "frozen_lake_sample_acc"
const SFX_CD_META: String = "frozen_lake_sfx_cd"

const LAKE_ROWS: Array[int] = [1, 2, 3]
const LAKE_COL_MIN: int = 1
const LAKE_COL_MAX: int = 8
const MAX_INTEGRITY: float = 100.0
const WARN_DURATION: float = 2.0
const SAMPLE_INTERVAL: float = 0.20

enum Stage { INTACT, LIGHT_CRACK, HEAVY_CRACK, WARNING, BROKEN }

const HEAVY_IDS: Array[String] = ["gargantuar", "giga_gargantuar", "red_eye_tyrant", "zomboni", "catapult", "frost_ice_roller", "frontyard_bucket_breaker", "frontyard_tackle_captain", "baiguling_lord", "dr_zomboss", "disco_dancing"]
const SUPER_HEAVY_IDS: Array[String] = ["gargantuar", "giga_gargantuar", "red_eye_tyrant", "zomboni", "catapult", "frost_ice_roller", "baiguling_lord", "dr_zomboss"]

static func is_preset(preset: String) -> bool: return preset == PRESET_ID
static func is_active(grid: Node) -> bool: return grid != null and bool(grid.get_meta(ACTIVE_META, false))
static func is_lake_coord(row: int, col: int) -> bool: return (row in LAKE_ROWS) and col >= LAKE_COL_MIN and col <= LAKE_COL_MAX
static func cell_key(row: int, col: int) -> String: return "%d_%d" % [row, col]


static func is_heavy_zombie(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")):
		return false
	if ZombieControlHelper.is_heavy_or_vehicle(zb) or bool(zb.get("is_boss")):
		return true
	var zd: Resource = zb.get("zombie_data") as Resource
	return zd != null and str(zd.get("zombie_id")) in HEAVY_IDS


static func reset_grid(grid: Node) -> void:
	if grid == null:
		return
	for key: String in [ACTIVE_META, STATE_META, SAMPLE_ACC_META, SFX_CD_META]:
		if grid.has_meta(key):
			grid.remove_meta(key)
	var layer: Node = grid.get_node_or_null(LAYER_NAME)
	if layer != null and layer.has_method("deactivate"):
		layer.call("deactivate")


static func apply_terrain(grid: GridManager, _wave_mod: Dictionary = {}) -> void:
	if grid == null:
		return
	grid.set_meta(ACTIVE_META, true)
	grid.set_meta(SAMPLE_ACC_META, 0.0)
	grid.set_meta(SFX_CD_META, 0.0)
	var state: Dictionary = {}
	for r: int in LAKE_ROWS:
		for c: int in range(LAKE_COL_MIN, LAKE_COL_MAX + 1):
			var cell: Cell = grid.get_cell(r, c)
			if cell != null:
				cell.set_terrain_type(TerrainRule.TerrainType.ICE)
			state[cell_key(r, c)] = {"row": r, "col": c, "integrity": MAX_INTEGRITY, "stage": Stage.INTACT, "warn_timer": -1.0, "broken": false, "flash": 0.0}
	for pos: Vector2i in [Vector2i(2, 0), Vector2i(2, 4)]:
		var p_cell: Cell = grid.get_cell(pos.y, pos.x)
		if p_cell != null:
			p_cell.set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
	var sun_cell: Cell = grid.get_cell(2, 0)
	if sun_cell != null:
		sun_cell.set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
	grid.set_meta(STATE_META, state)
	var layer := grid.get_node_or_null(LAYER_NAME) as FrozenLakeLayer
	if layer == null:
		layer = FrozenLakeLayer.new()
		layer.name = LAYER_NAME
		grid.add_child(layer)
	layer.activate(grid)
	grid.notify_ice_changed()
	grid.notify_water_changed()


static func get_state_map(grid: Node) -> Dictionary:
	if not is_active(grid):
		return {}
	var raw: Variant = grid.get_meta(STATE_META, {})
	return raw as Dictionary if raw is Dictionary else {}


static func get_cell_state(grid: Node, row: int, col: int) -> Dictionary:
	var smap: Dictionary = get_state_map(grid)
	var key: String = cell_key(row, col)
	if not smap.has(key):
		return {}
	return smap[key] as Dictionary


static func damage_ice(grid: Node, row: int, col: int, amount: float, _reason: String = "impact") -> int:
	if not is_active(grid) or amount <= 0.0:
		return -1
	var st: Dictionary = get_cell_state(grid, row, col)
	if st.is_empty():
		return -1
	if bool(st.get("broken", false)):
		return Stage.BROKEN
	var old_stage: int = int(st.get("stage", Stage.INTACT))
	if old_stage == Stage.WARNING:
		st["flash"] = 1.0
		_redraw_layer(grid)
		return Stage.WARNING
	var integrity: float = maxf(0.0, float(st.get("integrity", MAX_INTEGRITY)) - amount)
	st["integrity"] = integrity
	st["flash"] = 0.8
	var new_stage: int = Stage.INTACT
	if integrity <= 0.0:
		new_stage = Stage.WARNING
		st["warn_timer"] = WARN_DURATION
	elif integrity <= 33.0:
		new_stage = Stage.HEAVY_CRACK
	elif integrity <= 66.0:
		new_stage = Stage.LIGHT_CRACK
	if new_stage > old_stage:
		st["stage"] = new_stage
		if float(grid.get_meta(SFX_CD_META, 0.0)) <= 0.0:
			Sfx.play("boss_ground_crack" if new_stage == Stage.WARNING else "hit_ice", 0.05, -4.0 if new_stage == Stage.WARNING else -5.0)
			grid.set_meta(SFX_CD_META, 0.18)
	_redraw_layer(grid)
	return int(st["stage"])


static func on_heavy_impact(grid: Node, row: int, col: int, power: float = 60.0) -> void:
	if not is_active(grid):
		return
	damage_ice(grid, row, col, power, "heavy")
	damage_ice(grid, row, col - 1, power * 0.45, "heavy")
	damage_ice(grid, row, col + 1, power * 0.45, "heavy")


static func on_row_flame(grid: Node, row: int, power: float = 100.0) -> void:
	if not is_active(grid):
		return
	for c: int in range(LAKE_COL_MIN, LAKE_COL_MAX + 1):
		damage_ice(grid, row, c, power, "flame")


static func on_area_flame(grid: Node, center_row: int, center_col: int, radius: int = 1, power: float = 75.0) -> void:
	if not is_active(grid):
		return
	for dr: int in range(-radius, radius + 1):
		for dc: int in range(-radius, radius + 1):
			var mult: float = 1.0 if (dr == 0 and dc == 0) else 0.7
			damage_ice(grid, center_row + dr, center_col + dc, power * mult, "flame")


static func tick(grid: GridManager, gm: Node, delta: float) -> bool:
	if not is_active(grid) or delta <= 0.0:
		return false
	var sfx_cd: float = float(grid.get_meta(SFX_CD_META, 0.0))
	if sfx_cd > 0.0:
		grid.set_meta(SFX_CD_META, maxf(0.0, sfx_cd - delta))
	var smap: Dictionary = get_state_map(grid)
	for raw_v: Variant in smap.values():
		var st: Dictionary = raw_v as Dictionary
		if st.is_empty():
			continue
		var fl: float = float(st.get("flash", 0.0))
		if fl > 0.0:
			st["flash"] = maxf(0.0, fl - delta * 2.4)
		if int(st.get("stage", Stage.INTACT)) == Stage.WARNING:
			var rem: float = float(st.get("warn_timer", WARN_DURATION)) - delta
			st["warn_timer"] = rem
			if rem <= 0.0:
				_break_cell(grid, gm, st)
	var acc: float = float(grid.get_meta(SAMPLE_ACC_META, 0.0)) + delta
	while acc >= SAMPLE_INTERVAL:
		acc -= SAMPLE_INTERVAL
		_sample_continuous_sources(grid, gm, SAMPLE_INTERVAL)
	grid.set_meta(SAMPLE_ACC_META, acc)
	return true


static func _sample_continuous_sources(grid: GridManager, gm: Node, step: float) -> void:
	for pv: Variant in grid.get_all_plants():
		var p: Node = pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: PlantData = p.get("plant_data") as PlantData
		if pd == null or pd.plant_type == "bomber":
			continue
		if "flame" in WeatherAdaptability.get_groups(pd.plant_id, pd):
			var gp: Vector2i = p.get("grid_pos") as Vector2i
			damage_ice(grid, gp.y, gp.x, 24.0 * step, "flame")
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				damage_ice(grid, gp.y + off.y, gp.x + off.x, 10.0 * step, "flame")
	if not grid.is_inside_tree():
		return
	FrozenLakeWaterHazardHelper.process_zombies(grid, gm, step)
	for zv: Variant in grid.get_tree().get_nodes_in_group("zombies"):
		var z: Node2D = zv as Node2D
		if z == null or bool(z.get_meta("_fl_sinking", false)) or not is_heavy_zombie(z):
			continue
		var z_st: Variant = z.get("trait_state")
		if z_st is Dictionary:
			var tsd: Dictionary = z_st as Dictionary
			if bool(tsd.get("flying", false)) or str(tsd.get("digger_phase", "")) == "tunnel":
				continue
		var zrow: int = int(z.get("row"))
		var zcol: int = RoofLayoutHelper.world_col(grid, z.position.x)
		if not is_lake_coord(zrow, zcol):
			continue
		var zd: Resource = z.get("zombie_data") as Resource
		var zid: String = str(zd.get("zombie_id")) if zd != null else ""
		var dps: float = 36.0 if (bool(z.get("is_boss")) or (zid in SUPER_HEAVY_IDS)) else 28.0
		damage_ice(grid, zrow, zcol, dps * step, "heavy")


static func _break_cell(grid: GridManager, gm: Node, st: Dictionary) -> void:
	st["stage"] = Stage.BROKEN
	st["broken"] = true
	st["warn_timer"] = 0.0
	st["integrity"] = 0.0
	var cell: Cell = grid.get_cell(int(st.get("row", -1)), int(st.get("col", -1)))
	if cell == null:
		return
	# 先安全卸除花盆载体，避免 Cell.remove_carrier() 在水面直接处死上方植物。
	if cell.has_carrier() and cell.get_carrier_id() == "flower_pot":
		var pot: Node = cell.carrier_plant
		cell.carrier_plant = null
		if pot != null and is_instance_valid(pot):
			pot.set("_suppress_combat_death", true)
			pot.set("is_active", false)
			pot.queue_free()
		cell.call("_sync_slot_layout")
	cell.set_terrain_type(TerrainRule.TerrainType.WATER)
	for p: Node in [cell.current_plant, cell.shell_plant, cell.carrier_plant]:
		if p != null and is_instance_valid(p) and bool(p.get("is_active")):
			p.set("cell_terrain", TerrainRule.TerrainType.WATER)
	if cell.get_carrier_id() != "lily_pad":
		for p: Node in [cell.current_plant, cell.shell_plant]:
			if p != null and is_instance_valid(p) and bool(p.get("is_active")):
				var pd: PlantData = p.get("plant_data") as PlantData
				if pd != null and not ("aquatic" in pd.tags) and pd.plant_type != "bomber":
					if p.has_method("set_eco_status"):
						p.call("set_eco_status", "waterlogged")
	cell.call("_sync_slot_layout")
	Sfx.play("water_enter", 0.05, -2.0)
	if gm != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(gm, cell.position, Color(0.55, 0.90, 1.0, 0.9), 52.0, 0.35)
	var layer := grid.get_node_or_null(LAYER_NAME) as FrozenLakeLayer
	if layer != null:
		layer.spawn_shatter_burst(cell.position)
		layer.refresh_visuals()


static func evaluate_water_soak(plant: Node, gs: Array, cid: String) -> Dictionary:
	if plant == null:
		return {}
	if int(plant.get("cell_terrain")) == TerrainRule.TerrainType.WATER and cid != "lily_pad" and not ("aquatic" in gs) and not ("carrier" in gs):
		var dps: float = (0.10 if ("flame" in gs) else 0.06) * WeatherTrinketHelper.get_waterlog_dps_mult()
		return {"status": "waterlogged", "dps_ratio": dps, "dmg_kind": "water", "heal_ratio": 0.0, "submerged": false}
	return {}


static func _redraw_layer(grid: Node) -> void:
	var layer: Node = grid.get_node_or_null(LAYER_NAME)
	if layer != null and layer.has_method("refresh_visuals"):
		layer.call("refresh_visuals")
	elif layer is CanvasItem:
		(layer as CanvasItem).queue_redraw()
