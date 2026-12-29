extends RefCounted
class_name BossPatrolPlanner

## Boss 深度徘徊选路、安全落点、动态锚点与评分器（零 Autoload 静态引用）

const NON_BLOCK_IDS: Array[String] = [
	"spikeweed", "spikerock", "lily_pad", "flower_pot",
	"cherry_bomb", "jalapeno", "doom_shroom", "ice_shroom", "blover",
]
const WALL_IDS: Array[String] = ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "explode_o_nut"]
const HARD_RIGHT_LIMIT_X: float = 1135.0
const LAWN_RIGHT_X: float = 1060.0
const COL4_CENTER_X: float = 510.0
const COL5_CENTER_X: float = 610.0
const COL6_CENTER_X: float = 710.0
const COL8_CENTER_X: float = 910.0


static func _zid(zb: ZombieBase) -> String:
	return zb.zombie_data.zombie_id if (zb != null and zb.zombie_data != null) else ""


static func get_safe_clearance(zb: ZombieBase) -> float:
	match _zid(zb):
		"baiguling_lord": return 110.0
		"red_eye_tyrant": return 120.0
		_: return 100.0


static func get_patrol_bounds(zb: ZombieBase, phase: int = 1) -> Vector2:
	match _zid(zb):
		"pansidong_queen": return Vector2(COL6_CENTER_X if phase <= 1 else COL5_CENTER_X, COL8_CENTER_X)
		"baiguling_banner": return Vector2(COL5_CENTER_X if phase <= 1 else COL4_CENTER_X, COL8_CENTER_X)
		_: return Vector2(COL4_CENTER_X, COL8_CENTER_X)


static func get_max_active_swaps(zb: ZombieBase) -> int:
	match _zid(zb):
		"pansidong_queen": return 4
		"baiguling_banner": return 3
		"baiguling_lord": return 2
		"red_eye_tyrant": return 1
		_: return 0


static func get_swap_cooldown(zb: ZombieBase) -> float:
	match _zid(zb):
		"pansidong_queen": return 16.0
		"baiguling_banner": return 18.0
		"baiguling_lord": return 22.0
		"red_eye_tyrant": return 15.0
		_: return 18.0


static func get_prep_sec(zb: ZombieBase, is_phase_retreat: bool = false) -> float:
	if is_phase_retreat: return 0.50
	match _zid(zb):
		"baiguling_lord": return 1.30
		"red_eye_tyrant": return 1.40
		_: return 1.20


static func get_transit_sec(zb: ZombieBase, is_phase_retreat: bool = false) -> float:
	if is_phase_retreat: return 0.40
	match _zid(zb):
		"pansidong_queen": return 0.35
		"baiguling_banner": return 0.40
		"baiguling_lord": return 0.45
		"red_eye_tyrant": return 0.55
		_: return 0.35


static func get_land_sec(zb: ZombieBase, is_phase_retreat: bool = false) -> float:
	return 0.20 if is_phase_retreat else 0.25


static func _is_blocking_plant(p: Node) -> bool:
	if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): return false
	var pd: PlantData = p.get("plant_data") as PlantData
	if pd == null or pd.plant_type == "trap" or (pd.plant_id in NON_BLOCK_IDS): return false
	return true


static func _plant_right_edge_x(grid: GridManager, row: int, p: Node) -> float:
	var pd: PlantData = p.get("plant_data") as PlantData
	if pd != null and MultiCellHelper.is_multi_cell_plant(p):
		var anchor: Vector2i = p.get("grid_pos") as Vector2i
		var max_c: int = anchor.x
		for gp: Vector2i in MultiCellHelper.get_occupied_coords(anchor, pd):
			if gp.x > max_c: max_c = gp.x
		return grid.grid_to_world(row, clampi(max_c, 0, GridManager.COLS - 1)).x
	return (p as Node2D).position.x


static func _get_front_blocker_x(grid: GridManager, row: int) -> float:
	if grid == null or row < 0 or row >= GridManager.ROWS: return -INF
	var max_x: float = -INF
	for c: int in range(GridManager.COLS):
		var cell: Cell = grid.get_cell(row, c)
		if cell == null: continue
		for p: Node in [cell.current_plant, cell.shell_plant]:
			if _is_blocking_plant(p): max_x = maxf(max_x, _plant_right_edge_x(grid, row, p))
	return max_x


static func _is_terrain_legal(grid: GridManager, row: int, land_x: float) -> bool:
	if grid == null or row < 0 or row >= GridManager.ROWS: return false
	if land_x > LAWN_RIGHT_X: return land_x <= HARD_RIGHT_LIMIT_X
	var col: int = clampi(RoofLayoutHelper.world_col(grid, land_x), 0, GridManager.COLS - 1)
	var cell: Cell = grid.get_cell(row, col)
	if cell == null: return false
	if cell.terrain_type == TerrainRule.TerrainType.WATER or cell.terrain_type == TerrainRule.TerrainType.GRAVE: return false
	if CraterService.has_crater(cell): return false
	return true


static func compute_safe_landing(zb: ZombieBase, grid: GridManager, row: int, desired_x: float, min_x: float, max_x: float) -> Dictionary:
	if zb == null or grid == null or row < 0 or row >= GridManager.ROWS: return {}
	var front_x: float = _get_front_blocker_x(grid, row)
	var clr: float = get_safe_clearance(zb)
	var req_x: float = (front_x + clr) if is_finite(front_x) else min_x
	var land_x: float = maxf(clampf(desired_x, min_x, max_x), req_x)
	if land_x > HARD_RIGHT_LIMIT_X: return {}
	if not _is_terrain_legal(grid, row, land_x): return {}
	var col: int = clampi(RoofLayoutHelper.world_col(grid, land_x), 0, GridManager.COLS - 1)
	return {"row": row, "col": col, "x": land_x, "y": RoofLayoutHelper.get_entity_ground_y(grid, row, land_x)}


static func revalidate_landing(zb: ZombieBase, grid: GridManager, pick: Dictionary) -> bool:
	if zb == null or grid == null or pick.is_empty(): return false
	var row: int = int(pick.get("row", -1))
	var lx: float = float(pick.get("x", -1.0))
	if not _is_terrain_legal(grid, row, lx): return false
	var front_x: float = _get_front_blocker_x(grid, row)
	if is_finite(front_x) and lx < front_x + get_safe_clearance(zb) - 0.5: return false
	return true


static func _get_front_any_plant_x(grid: GridManager, row: int) -> float:
	if grid == null or row < 0 or row >= GridManager.ROWS: return -INF
	var best: float = -INF
	for c: int in range(GridManager.COLS):
		var cell: Cell = grid.get_cell(row, c)
		if cell == null: continue
		if _is_blocking_plant(cell.current_plant): best = maxf(best, _plant_right_edge_x(grid, row, cell.current_plant))
	return best


static func compute_queen_anchor(zb: ZombieBase, grid: GridManager, phase: int) -> Dictionary:
	var b: Vector2 = get_patrol_bounds(zb, phase)
	var front_x: float = _get_front_any_plant_x(grid, zb.row)
	if is_finite(front_x):
		var anchor: float = clampf(front_x + 210.0, b.x, b.y)
		var in_range: bool = absf(zb.position.x - front_x) <= 260.0 and zb.position.x > front_x + 80.0
		return {"x": anchor, "amp": 50.0 if in_range else 120.0}
	return {"x": (b.x + b.y) * 0.5, "amp": 120.0}


static func compute_marshal_anchor(zb: ZombieBase, grid: GridManager, phase: int) -> Dictionary:
	var b: Vector2 = get_patrol_bounds(zb, phase)
	var st: Dictionary = zb.trait_state
	var bone: BoneMarshalBattle = BoneMarshalBattle.get_for(zb)
	if bone != null:
		for w_v: Variant in bone.walls:
			var w: BoneMarshalBarricade = w_v as BoneMarshalBarricade
			if w != null and is_instance_valid(w) and w.is_active and w.row == zb.row:
				return {"x": clampf(w.position.x + 125.0, b.x, b.y), "amp": 26.0}
	if st.has("_marshal_retreat_step_x"):
		var rx: float = clampf(float(st["_marshal_retreat_step_x"]), b.x, b.y)
		if zb.position.x >= rx - 8.0: st.erase("_marshal_retreat_step_x")
		return {"x": rx, "amp": 30.0}
	var front_x: float = _get_front_blocker_x(grid, zb.row)
	var min_safe: float = maxf(b.x, (front_x + 100.0) if is_finite(front_x) else b.x)
	return {"x": clampf(min_safe, b.x, b.y), "amp": 45.0}


static func _row_stats(grid: GridManager, row: int, zb: ZombieBase) -> Dictionary:
	var attackers: int = 0; var unwebbed_atk: int = 0; var webbed_tiles: int = 0
	var backline: bool = false; var has_wall: bool = false; var any_plant: bool = false; var fp: float = 0.0
	for c: int in range(GridManager.COLS):
		var cell: Cell = grid.get_cell(row, c)
		if cell == null: continue
		var is_web: bool = cell.has_meta("web_tile") or cell.get_node_or_null("WebOverlay") != null
		if is_web: webbed_tiles += 1
		var p: Node = cell.current_plant
		if _is_blocking_plant(p):
			any_plant = true
			var pd: PlantData = p.get("plant_data") as PlantData
			if pd != null:
				if pd.plant_id in WALL_IDS: has_wall = true
				if pd.attack_damage > 0.0 and pd.plant_type != "producer":
					attackers += 1; fp += pd.attack_damage / maxf(0.25, pd.attack_cooldown)
					if not is_web: unwebbed_atk += 1
					if c <= 3: backline = true
		if _is_blocking_plant(cell.shell_plant): any_plant = true; has_wall = true
	var ally: bool = false
	var tree: SceneTree = zb.get_tree() if (zb != null and zb.is_inside_tree()) else null
	if tree != null:
		for zv: Variant in ZombieSpatialCache.get_near_rows(tree, row, 0):
			var oz: ZombieBase = zv as ZombieBase
			if oz != null and is_instance_valid(oz) and oz.is_active and not oz.is_boss and oz.row == row: ally = true; break
	return {"atk": attackers, "unweb": unwebbed_atk, "web": webbed_tiles, "back": backline, "wall": has_wall, "any": any_plant, "fp": fp, "ally": ally}


static func measure_row_firepower(grid: GridManager, row: int) -> float:
	if grid == null or row < 0 or row >= GridManager.ROWS: return 0.0
	var fp: float = 0.0
	for c: int in range(GridManager.COLS):
		var cell: Cell = grid.get_cell(row, c)
		if cell == null or not _is_blocking_plant(cell.current_plant): continue
		var pd: PlantData = cell.current_plant.get("plant_data") as PlantData
		if pd != null and pd.attack_damage > 0.0 and pd.plant_type != "producer":
			fp += pd.attack_damage / maxf(0.25, pd.attack_cooldown)
	return fp


static func pick_safe_swap_target(zb: ZombieBase, grid: GridManager, target_x: float, is_phase_retreat: bool = false) -> Dictionary:
	if zb == null or grid == null: return {}
	var zid: String = _zid(zb)
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	var ph: int = ctrl.get_phase() if ctrl != null else 1
	var b: Vector2 = get_patrol_bounds(zb, ph)
	var min_x: float = b.x; var max_x: float = b.y; var desired_x: float = target_x
	if is_phase_retreat:
		if zid == "baiguling_lord": min_x = COL5_CENTER_X; max_x = maxf(max_x, zb.position.x); desired_x = maxf(zb.position.x, clampf(zb.position.x + 290.0, COL5_CENTER_X, COL8_CENTER_X))
		elif zid == "red_eye_tyrant": min_x = COL5_CENTER_X; max_x = maxf(max_x, zb.position.x); desired_x = maxf(zb.position.x, clampf(zb.position.x + 180.0, COL5_CENTER_X, COL8_CENTER_X))
		else: min_x = 810.0; max_x = maxf(max_x, zb.position.x); desired_x = maxf(zb.position.x, 860.0)
	var prev_r: int = int(zb.trait_state.get("_prev_swap_row", -1))
	var cur_fp: float = measure_row_firepower(grid, zb.row)
	var cur_front: float = _get_front_blocker_x(grid, zb.row)
	var cands: Array[Dictionary] = []
	for r: int in range(GridManager.ROWS):
		if r == zb.row: continue
		if zid == "baiguling_lord" and not is_phase_retreat and absi(r - zb.row) != 1: continue
		var pick: Dictionary = compute_safe_landing(zb, grid, r, desired_x, min_x, max_x)
		if pick.is_empty(): continue
		var st: Dictionary = _row_stats(grid, r, zb)
		var sc: float = 0.0
		var lx: float = float(pick["x"])
		var front_x: float = _get_front_blocker_x(grid, r)
		match zid:
			"pansidong_queen":
				if int(st["unweb"]) > 0: sc += 35.0
				if int(st["atk"]) >= 2: sc += 25.0
				if is_finite(front_x) and lx - front_x <= 260.0 and lx > front_x: sc += 25.0
				if bool(st["back"]): sc += 15.0
				if r == prev_r: sc -= 40.0
				if int(st["web"]) >= 2: sc -= 30.0
				if not bool(st["any"]): sc -= 50.0
			"baiguling_banner":
				if bool(st["ally"]): sc += 35.0
				if is_finite(front_x) and front_x >= lx - 490.0 and front_x <= lx - 130.0: sc += 30.0
				if _is_terrain_legal(grid, r, lx - 130.0): sc += 20.0
				if absi(r - zb.row) == 1: sc += 10.0
				if r == prev_r: sc -= 35.0
				if not bool(st["any"]): sc -= 40.0
			"baiguling_lord":
				if not bool(st["wall"]): sc += 40.0
				if int(st["atk"]) > 0 and not bool(st["wall"]): sc += 25.0
				if r == prev_r: sc -= 30.0
				if not bool(st["any"]): sc -= 25.0
				if absi(r - zb.row) == 1: sc += 6.0
			"red_eye_tyrant":
				sc += float(st["fp"])
				if r == prev_r: sc -= 25.0
			_:
				sc = (10.0 if r != prev_r else 2.0) + (2.0 if absi(r - zb.row) == 1 else 0.0)
		pick["score"] = sc; pick["fp"] = float(st["fp"]); cands.append(pick)
	if cands.is_empty(): return {}
	cands.sort_custom(func(a: Dictionary, bb: Dictionary) -> bool: return float(a["score"]) > float(bb["score"]))
	if zid == "red_eye_tyrant" and not is_phase_retreat:
		var top_fp: float = float(cands[0]["fp"])
		if top_fp <= 0.0 or (is_finite(cur_front) and top_fp < cur_fp * 1.5 + 30.0): return {}
	if zid == "pansidong_queen" and cands.size() >= 2 and float(cands[1]["score"]) > -20.0:
		var s0: float = maxf(1.0, float(cands[0]["score"]) + 60.0)
		var s1: float = maxf(1.0, float(cands[1]["score"]) + 60.0)
		var chosen: Dictionary = cands[0] if randf() * (s0 + s1) < s0 else cands[1]
		chosen.erase("score"); chosen.erase("fp"); return chosen
	var out: Dictionary = cands[0]; out.erase("score"); out.erase("fp"); return out
