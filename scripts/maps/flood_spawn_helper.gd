extends RefCounted
class_name FloodSpawnHelper

## 专用水域允许原版鸭子三形态及海豚；不放开全局自然刷怪池。
const AQUATIC_ZOMBIES_LIGHT: Array[String] = ["duck_tube"]
const AQUATIC_ZOMBIES_MID: Array[String] = ["duck_cone", "dolphin_rider"]
const AQUATIC_ZOMBIES_HEAVY: Array[String] = ["duck_bucket"]
const BOSS_FLOAT_KEY := "flood_boss_float"
const PLANNED_KEY := "flood_spawn_planned"
const AQUATIC_KEY := "flood_aquatic"


static func is_planned_aquatic(entry: Dictionary) -> bool:
	var zid := str(entry.get("id", ""))
	var row := int(entry.get("row", -1))
	return bool(entry.get(PLANNED_KEY, false)) and bool(entry.get(AQUATIC_KEY, false)) and not bool(entry.get("boss", false)) and row >= 0 and row < GridManager.ROWS and _is_classic_aquatic(zid)


static func _is_classic_aquatic(zid: String) -> bool:
	return zid in AQUATIC_ZOMBIES_LIGHT or zid in AQUATIC_ZOMBIES_MID or zid in AQUATIC_ZOMBIES_HEAVY


static func _data(zid: String) -> ZombieData:
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml != null else null
	return dr.call("get_zombie", zid) as ZombieData if dr != null else null


static func _exempt(entry: Dictionary) -> bool:
	return bool(entry.get("boss", false)) or str(entry.get("id", "basic")) in ["yeti_treasure", "flag", "balloon"]


static func _cost(id: String) -> int:
	var data := _data(id)
	return maxi(8, data.threat_cost) if data != null else 10


static func _rank(entry: Dictionary) -> int:
	return int(entry.get("spawn_rank", ZombieSpawnRanks.classify(_data(str(entry.get("id", "basic"))))))


static func _choose_id(entry: Dictionary, max_cost: int, kinds: Dictionary, max_species: int, rng: RandomNumberGenerator) -> String:
	var candidates: Array[String] = ["duck_tube", "duck_cone", "dolphin_rider", "duck_bucket"]
	var best: Array[String] = []
	var best_cost := -1
	for id in candidates:
		var cost := _cost(id)
		var rank := int(ZombieSpawnRanks.classify(_data(id)))
		if cost > max_cost or rank > _rank(entry):
			continue
		if not kinds.has(id) and kinds.size() >= max_species:
			continue
		# 最后一个种类名额固定留给最低成本水兵，后续任何低阶单位都能复用。
		if not kinds.has(id) and kinds.size() == max_species - 1 and id != "duck_tube":
			continue
		if cost > best_cost:
			best.clear(); best_cost = cost
		if cost == best_cost:
			best.append(id)
	return best[rng.randi_range(0, best.size() - 1)] if not best.is_empty() else "duck_tube"


static func _convert(entry: Dictionary, rows: Array, rng: RandomNumberGenerator, target: String = "") -> Dictionary:
	var out := entry.duplicate(true)
	out["id"] = target if target != "" else _choose_id(entry, maxi(_cost(str(entry.get("id", "basic"))), _cost("duck_tube")), {}, 99, rng)
	out["row"] = int(rows[rng.randi_range(0, rows.size() - 1)])
	out[AQUATIC_KEY] = true
	out[PLANNED_KEY] = true
	out.erase("spawn_pos")
	out.erase("from_grave")
	if out.has("spawn_rank"):
		out["spawn_rank"] = int(ZombieSpawnRanks.classify(_data(str(out["id"]))))
	return out


static func _count_add(counts: Dictionary, id: String, delta: int) -> void:
	if id == "yeti_treasure":
		return
	var value := int(counts.get(id, 0)) + delta
	if value <= 0: counts.erase(id)
	else: counts[id] = value


## 确定性选择转换个体：优先能承担水兵成本的重复种群，保留原陆地种类。
## 在种类上限处先整组转换一类，腾出一个名额而不是增加种类。
static func _select_sources(out: Array[Dictionary], eligible: Array[int], amount: int, counts: Dictionary, max_species: int, rng: RandomNumberGenerator) -> Array[int]:
	RunRngService.shuffle_array(eligible, rng)
	var selected: Array[int] = []
	var groups: Dictionary = {}
	var min_cost := _cost("duck_tube")
	for idx in eligible:
		var id := str(out[idx].get("id", "basic"))
		if not groups.has(id): groups[id] = []
		groups[id].append(idx)
	if counts.size() >= max_species:
		var complete: Array = []
		for id in groups:
			var group: Array = groups[id]
			if group.size() <= amount and group.size() == int(counts.get(id, 0)) and _cost(str(id)) >= min_cost and (complete.is_empty() or group.size() < complete.size()):
				complete = group
		for idx in complete:
			selected.append(int(idx))
			_count_add(counts, str(out[idx].get("id", "basic")), -1)
	for _i in range(selected.size(), amount):
		var best_idx := -1
		var best_score := -1
		for idx in eligible:
			if idx in selected: continue
			var id := str(out[idx].get("id", "basic"))
			var score := (10000 if _cost(id) >= min_cost else 0) + (1000 if int(counts.get(id, 0)) > 1 else 0) + maxi(0, 500 - _cost(id))
			if score > best_score:
				best_idx = idx; best_score = score
		if best_idx < 0: break
		selected.append(best_idx)
		_count_add(counts, str(out[best_idx].get("id", "basic")), -1)
	return selected


## 极端种类上限下合并一组未选陆地样本到现有同级/更低成本种类。
static func _reserve_water_kind(out: Array[Dictionary], selected: Array[int], counts: Dictionary, max_species: int) -> void:
	if counts.size() < max_species or counts.has("duck_tube"): return
	var source := ""
	var target := ""
	var group_size := 999999
	for id_v in counts:
		var id := str(id_v)
		if id in ["flag", "balloon"] or _is_classic_aquatic(id): continue
		var source_rank := int(ZombieSpawnRanks.classify(_data(id)))
		for target_v in counts:
			var other := str(target_v)
			if other == id or other in ["flag", "balloon"] or _is_classic_aquatic(other): continue
			if _cost(other) > _cost(id) or int(ZombieSpawnRanks.classify(_data(other))) > source_rank: continue
			if int(counts[id]) < group_size:
				group_size = int(counts[id]); source = id; target = other
	if source == "": return
	for i in range(out.size()):
		var entry := out[i]
		if i in selected or _exempt(entry) or str(entry.get("id")) != source: continue
		entry["id"] = target
		if entry.has("spawn_rank"): entry["spawn_rank"] = int(ZombieSpawnRanks.classify(_data(target)))
		_count_add(counts, source, -1); _count_add(counts, target, 1)


## 蓝图一次性确定水路数量/行；成本及档位不提高，既定 Boss/旗手/雪人/气球不置换。
## 全水最低成本12>基础陆怪10，允许同一蓝图的降档余量抵扣；极端全廉价阵容只压缩最少杂兵。
static func sanitize_blueprint_entries(entries: Array, deep_rows: Array, spawn_rate: float, rng: RandomNumberGenerator, full: bool = false, max_species: int = 99) -> Array[Dictionary]:
	var rows: Array[int] = []
	for raw in deep_rows:
		var row := int(raw)
		if row >= 0 and row < GridManager.ROWS and row not in rows: rows.append(row)
	if rng == null: rng = RunRngService.derive_rng(1, "flood_blueprint")
	var out: Array[Dictionary] = []
	var eligible: Array[int] = []
	var kinds: Dictionary = {}
	for raw in entries:
		if not raw is Dictionary: continue
		var item: Dictionary = raw.duplicate(true)
		item[PLANNED_KEY] = true; item.erase(AQUATIC_KEY)
		if bool(item.get("boss", false)) and not rows.is_empty(): item[BOSS_FLOAT_KEY] = true
		if not _exempt(item): eligible.append(out.size())
		_count_add(kinds, str(item.get("id", "basic")), 1)
		out.append(item)
	var amount := eligible.size() if full else roundi(eligible.size() * clampf(spawn_rate, 0.0, 1.0))
	if rows.is_empty(): amount = 0
	var selected := _select_sources(out, eligible, amount, kinds, max_species, rng)
	var budget := 0
	for idx in selected: budget += _cost(str(out[idx].get("id", "basic")))
	var minimum := _cost("duck_tube")
	var removed: Array[int] = []
	if full:
		# 总费用不增加。保留高阶/带词缀样本，必要时从最低成本普通单位扣除。
		while selected.size() > 1 and selected.size() * minimum > budget:
			var cheap := selected[-1]
			for idx in selected:
				if _cost(str(out[idx].get("id", "basic"))) < _cost(str(out[cheap].get("id", "basic"))): cheap = idx
			selected.erase(cheap); removed.append(cheap)
	else:
		# 非全水优先逐个不升费，极端无法承担最低水兵时停止额外转换。
		while not selected.is_empty() and selected.size() * minimum > budget:
			var last: int = selected.pop_back()
			budget -= _cost(str(out[last].get("id", "basic")))
			_count_add(kinds, str(out[last].get("id", "basic")), 1)
	if not selected.is_empty(): _reserve_water_kind(out, selected, kinds, max_species)
	# 廉价来源先保底；后续高阶样本只使用剩余预算, 不提升其原档位。
	selected.sort_custom(func(a: int, b: int) -> bool: return _cost(str(out[a].get("id", "basic"))) < _cost(str(out[b].get("id", "basic"))))
	for i in range(selected.size()):
		var idx := selected[i];var entry := out[idx]
		var max_cost := mini(maxi(minimum, _cost(str(entry.get("id", "basic")))), budget - (selected.size() - i - 1) * minimum)
		var new_id := _choose_id(entry, max_cost, kinds, max_species, rng)
		out[idx] = _convert(entry, rows, rng, new_id)
		_count_add(kinds, new_id, 1); budget -= _cost(new_id)
	for idx in eligible:
		if idx in selected or idx in removed: continue
		var item := out[idx];var zd := _data(str(item.get("id", "")))
		if zd != null and RowSpawnSelector.resolve_zombie_affinity(zd) == "water":
			item["id"] = "basic"
			if item.has("spawn_rank"): item["spawn_rank"] = int(ZombieSpawnRanks.classify(_data("basic")))
		if int(item.get("row", -1)) in rows:
			item.erase("row");item.erase("spawn_pos")
	removed.sort();removed.reverse()
	for idx in removed: out.remove_at(idx)
	return out


static func _actual_water_rows(grid: Node) -> Array[int]:
	var rows: Array[int] = []
	if grid == null:
		return rows
	for r in range(GridManager.ROWS):
		if ZombieDuckTube.pool_span(grid, r).y > 0.0:
			rows.append(r)
	return rows


static func sanitize_spawn_entry(grid: Node, entry: Dictionary, rng: RandomNumberGenerator = null, context: Dictionary = {}) -> Dictionary:
	if grid == null or bool(entry.get("debug_spawn", false)):
		return entry
	var rows := _actual_water_rows(grid)
	if rows.is_empty():
		return entry
	if bool(entry.get("boss", false)):
		var bcopy := entry.duplicate(true)
		bcopy[BOSS_FLOAT_KEY] = true
		return bcopy
	if _exempt(entry):
		return entry
	if bool(entry.get(PLANNED_KEY, false)):
		if is_planned_aquatic(entry) and int(entry.get("row", -1)) not in rows:
			var moved := entry.duplicate(true)
			var move_rng := _resolve_rng(grid, rng, context)
			moved["row"] = rows[move_rng.randi_range(0, rows.size() - 1)]
			moved.erase("spawn_pos")
			return moved
		return entry
	# 兼容临时插入的非蓝图出怪。已规划的名单不会二次滚动。
	var chooser := _resolve_rng(grid, rng, context)
	var full := FloodTerrainService.is_full_pool(grid)
	var plan: Dictionary = grid.get_meta(FloodWeatherService.PLAN_META, {})
	var rate := 1.0 if full else (float(plan.get("spawn_rate", 0.0)) if not plan.is_empty() else (0.4 if WaterUnitVisualHelper.is_waterpark_roof(grid) else 0.0))
	if full or (_cost(str(entry.get("id", "basic"))) >= _cost("duck_tube") and chooser.randf() < rate):
		return _convert(entry, rows, chooser)
	var zid := str(entry.get("id", ""))
	var zd := _data(zid)
	if zd != null and RowSpawnSelector.resolve_zombie_affinity(zd) == "water":
		var land := entry.duplicate(true)
		land["id"] = "basic";land.erase("row");land.erase("spawn_pos")
		return land
	return entry


## 优先使用调用方已有 RNG；否则按已知局种子/节点上下文派生。
## 未初始化存档（例如独立测试）也采用固定种子与每格计数，避免全局随机。
static func _resolve_rng(grid: Node, rng: RandomNumberGenerator, context: Dictionary) -> RandomNumberGenerator:
	if rng != null:
		return rng
	var rd := context.get("run_data") as Node
	if rd == null and grid.is_inside_tree():
		rd = grid.get_tree().root.get_node_or_null("RunData")
	if context.is_empty() and rd != null and int(rd.get("run_seed")) > 0:
		return RunRngService.next_for_run(rd, "flood_spawn")
	var seed_value := int(context.get("run_seed", rd.get("run_seed") if rd != null else 1))
	var act := int(context.get("act", rd.get("current_act") if rd != null else 1))
	var floor_idx := int(context.get("floor", rd.call("get_global_floor") if rd != null and rd.has_method("get_global_floor") else 1))
	var counter := int(context.get("counter", grid.get_meta("flood_spawn_counter", 0)))
	if not context.has("counter"):
		grid.set_meta("flood_spawn_counter", counter + 1)
	return RunRngService.derive_rng(seed_value, "flood_spawn", act, floor_idx, counter)
