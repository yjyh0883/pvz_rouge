extends RefCounted
class_name IZombieRoutePlanner


static var target_stage: int = 0
static var offers: Array = []
static var picked: int = 0


static func reset() -> void :
	target_stage = 0
	offers = []
	picked = 0


static func is_fork(stage: int) -> bool:
	return stage == 5 or stage == 8


static func snapshot() -> Dictionary:
	return {"stage": target_stage, "offers": offers.duplicate(true), "picked": picked}


static func restore(data: Variant) -> void :
	reset()
	if not data is Dictionary:
		return
	var stage: = int(data.get("stage", 0))
	if not is_fork(stage) or stage not in [IZombieMode.stage_index, IZombieMode.stage_index + 1]:
		return
	var saved: Variant = data.get("offers")
	if not saved is Array or saved.is_empty() or saved.size() > 2:
		return
	for ids: Variant in saved:
		if _rehydrate(stage, ids).is_empty():
			return
	target_stage = stage
	offers = saved.duplicate(true)
	picked = clampi(int(data.get("picked", 0)), 0, offers.size() - 1)


static func _rehydrate(stage: int, ids: Variant) -> Dictionary:
	if not ids is Array or ids.size() != 5:
		return {}
	var rows: Array[Dictionary] = []
	var by_id: Dictionary = {}
	for mod: Dictionary in IZombieRowAssembler.get_all_modules():
		by_id[str(mod.get("id", ""))] = mod
	for id: Variant in ids:
		if not id is String or not by_id.has(id):
			return {}
		rows.append(by_id[id].duplicate(true))
	return IZombieRowAssembler._build_board_dict(stage, rows)


static func default_board(stage: int, hand: Array[String]) -> Dictionary:
	return IZombieRowAssembler.assemble_board(stage, hand)


static func _affordable_opening(board: Dictionary, hand: Array[String], budget: int) -> bool:
	for row: Dictionary in board.get("rows", []):
		var estimate: int = int(row.get("clear_cost", 0))
		var need: Array = row.get("hard_counters_required", [])
		var candidates: Array = row.get("weaknesses", []) if need.is_empty() else need
		for role: Variant in candidates:
			var id: String = str(role)
			var cost: int = maxi(estimate, IZombieRogueCatalog.get_base_cost(id))
			if id in hand and cost <= budget and int(row.get("sun_yield", 0)) >= cost:
				return true
	return false


static func _viable(board: Dictionary, hand: Array[String], stage: int) -> bool:
	return not board.is_empty() and bool(IZombieRowAssembler.validate_board(board, hand).get("ok", false)) and _affordable_opening(board, hand, IZombieMode.get_stage_base_sun(stage))


static func fork_boards(stage: int, hand: Array[String]) -> Array[Dictionary]:
	if target_stage == stage and not offers.is_empty():
		var saved: Array[Dictionary] = []
		for ids: Variant in offers:
			saved.append(_rehydrate(stage, ids))
		return saved
	var pool: Array[Dictionary] = []
	var signatures: Array = []
	for i: int in range(24):
		var rng: = RandomNumberGenerator.new()
		rng.seed = IZombieMode.run_seed ^ (stage * 7919) ^ (i * 104729)
		var board: = IZombieRowAssembler.assemble_board(stage, hand, rng)
		if not _viable(board, hand, stage):
			continue
		var ids: Array = _row_ids(board)
		if ids not in signatures:
			pool.append(board)
			signatures.append(ids)
	if pool.size() < 2:
		return pool
	pool.sort_custom( func(a: Dictionary, b: Dictionary) -> bool: return a["total_clear_cost"] < b["total_clear_cost"])
	var safer: Dictionary = pool.pop_front()
	pool.sort_custom( func(a: Dictionary, b: Dictionary) -> bool: return a["total_sun_yield"] > b["total_sun_yield"])
	var second: Dictionary = pool[0]
	for board: Dictionary in pool:
		if board["total_sun_yield"] > safer["total_sun_yield"] and board["total_clear_cost"] > safer["total_clear_cost"]:
			second = board
			break
	return [safer, second]


static func _row_ids(board: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for row: Dictionary in board.get("rows", []):
		ids.append(str(row.get("id", "")))
	return ids


static func choose(stage: int, index: int, hand: Array[String]) -> bool:
	if not is_fork(stage) or stage != IZombieMode.stage_index + 1 or IZombieMode.supply_offers.is_empty():
		return false
	var candidates: = fork_boards(stage, hand)
	if index < 0 or index >= candidates.size() or not _viable(candidates[index], hand, stage):
		return false
	var old: = snapshot()
	target_stage = stage
	offers = []
	for board: Dictionary in candidates:
		offers.append(_row_ids(board))
	picked = index
	if IZombieSaveService.save_checkpoint():
		return true
	restore(old)
	return false


static func battle_board(stage: int, hand: Array[String]) -> Dictionary:
	if target_stage == stage and not offers.is_empty():
		var board: = _rehydrate(stage, offers[picked])
		if _viable(board, hand, stage):
			return board
	if is_fork(stage):
		var choices: = fork_boards(stage, hand)
		for board: Dictionary in choices:
			if _viable(board, hand, stage):
				return board
	return default_board(stage, hand)


static func preserves_offers(hand: Array[String], start: int) -> bool:
	for stage: int in range(start, IZombieMode.MAX_STAGES + 1):
		if is_fork(stage):
			var choices: = fork_boards(stage, hand)
			if choices.size() < 2:
				return false
			for board: Dictionary in choices:
				if not _viable(board, hand, stage):
					return false
		elif not _viable(default_board(stage, hand), hand, stage):
			return false
	return true
