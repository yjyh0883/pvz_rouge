extends RefCounted
class_name IZombieRowAssembler



const MODULES_PATH: String = "res://data/izombie_row_modules.json"
const HIGH_COST_ANTI_AIR_THRESHOLD: int = 175
const MIN_TOTAL_SUN_PRODUCERS: int = 4

static var _cached_modules: Array[Dictionary] = []


static func get_all_modules() -> Array[Dictionary]:
	if not _cached_modules.is_empty():
		return _cached_modules
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(MODULES_PATH):
		return out
	var f: = FileAccess.open(MODULES_PATH, FileAccess.READ)
	if f == null:
		return out
	var raw_text: = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		var arr: Variant = (parsed as Dictionary).get("modules", [])
		if arr is Array:
			for item in (arr as Array):
				if item is Dictionary:
					out.append((item as Dictionary).duplicate(true))
	_cached_modules = out
	return _cached_modules


static func clear_cache() -> void :
	_cached_modules.clear()


static func get_max_adjacent_threat(stage: int) -> int:
	if stage <= 2:
		return 2
	if stage <= 4:
		return 3
	return 4


static func _count_sun_producers_in_module(mod: Dictionary) -> int:
	var n: = 0
	var plants: Variant = mod.get("plants", [])
	if plants is Array:
		for pv in (plants as Array):
			if pv is Dictionary and str((pv as Dictionary).get("id", "")) in IZombieCombatHooks.SUN_PRODUCER_IDS:
				n += 1
	return n


static func _is_module_solvable(mod: Dictionary, unlocked_cards: Array[String]) -> bool:
	var reqs: Variant = mod.get("hard_counters_required", [])
	if not (reqs is Array) or (reqs as Array).is_empty():
		return true
	for r in (reqs as Array):
		if str(r) in unlocked_cards:
			return true
	return false


static func _is_module_eligible(mod: Dictionary, stage: int, unlocked_cards: Array[String]) -> bool:
	var min_s: = int(mod.get("min_stage", 1))
	var max_s: = int(mod.get("max_stage", IZombieMode.MAX_STAGES))
	if stage < min_s or stage > max_s:
		return false
	if int(mod.get("clear_cost", 0)) >= HIGH_COST_ANTI_AIR_THRESHOLD and not bool(mod.get("has_anti_air", false)):
		return false
	return _is_module_solvable(mod, unlocked_cards)


static func _is_module_lane(mod: Dictionary, lane: String) -> bool:
	return str(mod.get("lane", "land")) == lane


static func assemble_board(stage: int, unlocked_cards: Array[String], rng: RandomNumberGenerator = null) -> Dictionary:
	var endless: bool = IZombieMode.endless_mode
	var s: = maxi(1, stage) if endless else clampi(stage, 1, IZombieMode.MAX_STAGES)
	var use_rng: = rng
	if use_rng == null:
		use_rng = RandomNumberGenerator.new()
		use_rng.seed = IZombieMode.run_seed ^ (s * 7919)
	var water_row: int = IZombieStageThemeHelper.get_water_row(s, endless)
	var module_tier: int = clampi(s, 1, IZombieMode.LAST_ROW_MODULE_TIER)
	if s > IZombieMode.MAX_STAGES:
		module_tier = 6 if water_row >= 0 else 9
	var land_pool: Array[Dictionary] = []
	var water_pool: Array[Dictionary] = []
	for m in get_all_modules():
		if _is_module_eligible(m, module_tier, unlocked_cards):
			if _is_module_lane(m, "water"):
				water_pool.append(m)
			else:
				land_pool.append(m)
	if land_pool.is_empty():
		for m in get_all_modules():
			if _is_module_lane(m, "land") and _is_module_solvable(m, unlocked_cards) and (int(m.get("clear_cost", 0)) < HIGH_COST_ANTI_AIR_THRESHOLD or bool(m.get("has_anti_air", false))):
				land_pool.append(m)
	if water_row >= 0 and water_pool.is_empty():
		for m in get_all_modules():
			if _is_module_lane(m, "water") and _is_module_solvable(m, unlocked_cards) and (int(m.get("clear_cost", 0)) < HIGH_COST_ANTI_AIR_THRESHOLD or bool(m.get("has_anti_air", false))):
				water_pool.append(m)

	var best_board: Dictionary = {}
	for _attempt in range(80):
		var chosen: Array[Dictionary] = []
		var used_counts: Dictionary = {}
		for row_i in range(GridManager.ROWS):
			var pool: Array[Dictionary] = water_pool if (row_i == water_row and not water_pool.is_empty()) else land_pool
			var cands: Array[Dictionary] = []
			for m in pool:
				var mid: = str(m.get("id", ""))
				if int(used_counts.get(mid, 0)) < 2:
					cands.append(m)
			if cands.is_empty():
				cands = pool
			var picked: = _pick_weighted(cands, module_tier, use_rng)
			chosen.append(picked.duplicate(true))
			var pid: = str(picked.get("id", ""))
			used_counts[pid] = int(used_counts.get(pid, 0)) + 1
		var cand_board: = _build_board_dict(s, chosen, water_row)
		if bool(validate_board(cand_board, unlocked_cards).get("ok", false)):
			return cand_board
		if best_board.is_empty():
			best_board = cand_board


	var safe_land: = land_pool.duplicate()
	safe_land.sort_custom( func(a: Dictionary, b: Dictionary) -> bool:
		var ta: = int(a.get("cross_row_threat", 0)) * 100 + int(a.get("clear_cost", 0))
		var tb: = int(b.get("cross_row_threat", 0)) * 100 + int(b.get("clear_cost", 0))
		return ta < tb
	)
	var fallback_rows: Array[Dictionary] = []
	for r in range(GridManager.ROWS):
		if r == water_row and not water_pool.is_empty():
			fallback_rows.append(water_pool[0].duplicate(true))
		elif not safe_land.is_empty():
			fallback_rows.append(safe_land[r % safe_land.size()].duplicate(true))
	return _build_board_dict(s, fallback_rows, water_row)


static func _pick_weighted(cands: Array[Dictionary], stage: int, rng: RandomNumberGenerator) -> Dictionary:
	var target_cost: = 65.0 + float(stage - 1) * 32.0
	var weights: Array[float] = []
	var total_w: = 0.0
	for m in cands:
		var dist: = absf(float(m.get("clear_cost", 100)) - target_cost)
		var w: = maxf(0.25, 2.2 - dist / 85.0)
		weights.append(w)
		total_w += w
	var roll: = rng.randf() * total_w
	var acc: = 0.0
	for i in range(cands.size()):
		acc += weights[i]
		if roll <= acc:
			return cands[i]
	return cands[cands.size() - 1]


static func _build_board_dict(stage: int, rows: Array[Dictionary], water_row: int = -99) -> Dictionary:
	var wr: int = IZombieStageThemeHelper.get_water_row(stage, IZombieMode.endless_mode) if water_row == -99 else water_row
	var sun_n: = 0
	var total_yield: = 0
	var total_cost: = 0
	for m in rows:
		sun_n += _count_sun_producers_in_module(m)
		total_yield += int(m.get("sun_yield", 0))
		total_cost += int(m.get("clear_cost", 0))
	return {
		"stage": stage, 
		"water_row": wr, 
		"is_boss": IZombieStageThemeHelper.is_boss_stage(stage, IZombieMode.endless_mode), 
		"white_line_col": IZombieMode.WHITE_LINE_COL, 
		"rows": rows, 
		"sunflower_count": sun_n, 
		"total_sun_yield": total_yield, 
		"total_clear_cost": total_cost, 
	}


static func validate_board(board: Dictionary, unlocked_cards: Array[String]) -> Dictionary:
	var reasons: Array[String] = []
	var stage: = int(board.get("stage", 1))
	var rows_v: Variant = board.get("rows", [])
	if not (rows_v is Array) or (rows_v as Array).size() != GridManager.ROWS:
		return {"ok": false, "reasons": ["rows count must equal 5"]}
	var rows: = rows_v as Array
	var sun_n: = 0
	var total_yield: = 0
	var total_cost: = 0
	var max_adj: = get_max_adjacent_threat(stage)
	var water_row: int = int(board.get("water_row", -1))
	for r in range(rows.size()):
		var mod: = rows[r] as Dictionary
		if mod == null:
			reasons.append("row %d is null" % r)
			continue
		if board.has("water_row"):
			var expect_lane: String = "water" if r == water_row else "land"
			if str(mod.get("lane", "land")) != expect_lane:
				reasons.append("row %d lane '%s' != '%s'" % [r, str(mod.get("lane", "land")), expect_lane])
		sun_n += _count_sun_producers_in_module(mod)
		total_yield += int(mod.get("sun_yield", 0))
		total_cost += int(mod.get("clear_cost", 0))
		if int(mod.get("clear_cost", 0)) >= HIGH_COST_ANTI_AIR_THRESHOLD and not bool(mod.get("has_anti_air", false)):
			reasons.append("row %d high-cost module '%s' lacks has_anti_air" % [r, str(mod.get("id", ""))])
		if not _is_module_solvable(mod, unlocked_cards):
			reasons.append("row %d module '%s' requires locked counter" % [r, str(mod.get("id", ""))])
		if r + 1 < rows.size():
			var next_mod: = rows[r + 1] as Dictionary
			var adj_sum: = int(mod.get("cross_row_threat", 0)) + int(next_mod.get("cross_row_threat", 0))
			if adj_sum > max_adj:
				reasons.append("rows %d-%d cross_row_threat %d > %d" % [r, r + 1, adj_sum, max_adj])
	if sun_n < MIN_TOTAL_SUN_PRODUCERS:
		reasons.append("sun producer count %d < %d" % [sun_n, MIN_TOTAL_SUN_PRODUCERS])
	if total_yield + IZombieMode.get_stage_base_sun(stage) < total_cost:
		reasons.append("economy deficit: yield %d + base %d < cost %d" % [total_yield, IZombieMode.get_stage_base_sun(stage), total_cost])
	return {"ok": reasons.is_empty(), "reasons": reasons}
