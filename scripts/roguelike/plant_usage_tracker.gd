extends RefCounted
class_name PlantUsageTracker

## 轻量植物实战使用率追踪（按种植数/在场时长/存活数/耗阳加权战利品与芯片，零 Autoload 静态引用）

static var _battle: Dictionary = {}
static var _sample_acc: float = 0.0


static func begin_battle() -> void:
	_battle.clear()
	_sample_acc = 0.0


static func get_battle_snapshot() -> Dictionary:
	return _battle.duplicate(true)


static func record_placed(plant_id: String, sun_cost: int) -> void:
	if plant_id == "":
		return
	var row: Dictionary = _battle.get(plant_id, {"placed": 0, "sun": 0, "sec": 0.0, "survived": 0}) as Dictionary
	row["placed"] = int(row.get("placed", 0)) + 1
	row["sun"] = int(row.get("sun", 0)) + maxi(0, sun_cost)
	_battle[plant_id] = row


static func tick(delta: float, grid: Node) -> void:
	if grid == null or not grid.has_method("get_all_plants"):
		return
	_sample_acc += maxf(0.0, delta)
	if _sample_acc < 1.0:
		return
	var step := _sample_acc
	_sample_acc = 0.0
	for pv in (grid.call("get_all_plants") as Array):
		var p := pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd := p.get("plant_data") as PlantData
		if pd == null:
			continue
		var row: Dictionary = _battle.get(pd.plant_id, {"placed": 0, "sun": 0, "sec": 0.0, "survived": 0}) as Dictionary
		row["sec"] = float(row.get("sec", 0.0)) + step
		_battle[pd.plant_id] = row


static func finish_battle(grid: Node, rd: Node) -> Dictionary:
	if grid != null and grid.has_method("get_all_plants"):
		for pv in (grid.call("get_all_plants") as Array):
			var p := pv as Node
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
				continue
			var pd := p.get("plant_data") as PlantData
			if pd == null:
				continue
			var row: Dictionary = _battle.get(pd.plant_id, {"placed": 0, "sun": 0, "sec": 0.0, "survived": 0}) as Dictionary
			row["survived"] = int(row.get("survived", 0)) + 1
			_battle[pd.plant_id] = row
	if rd == null:
		return {}
	var stored: Dictionary = (RunModifierHelper.get_mods(rd).get("plant_usage", {}) as Dictionary).duplicate(true)
	for pid in stored.keys():
		stored[pid] = float(stored[pid]) * 0.75
	for pid in _battle:
		var d := _battle[pid] as Dictionary
		var sc := float(d.get("placed", 0)) * 2.0 + float(d.get("survived", 0)) * 3.0 + float(d.get("sun", 0)) / 75.0 + float(d.get("sec", 0.0)) / 20.0
		stored[pid] = float(stored.get(pid, 0.0)) + sc
	RunModifierHelper.set_mod(rd, "plant_usage", stored)
	return stored


static func get_plant_weight_mult(rd: Node, plant_id: String) -> float:
	if rd == null or plant_id == "":
		return 1.0
	var usage: Variant = RunModifierHelper.get_mods(rd).get("plant_usage", {})
	if not (usage is Dictionary) or (usage as Dictionary).is_empty():
		return 1.0
	var u := usage as Dictionary
	var sc := float(u.get(plant_id, 0.0))
	if sc <= 0.0:
		return 1.0
	var max_sc := 12.0
	for k in u:
		max_sc = maxf(max_sc, float(u[k]))
	return clampf(1.0 + minf(0.85, (sc / max_sc) * 0.85), 1.0, 1.85)


static func get_chip_stat_weight(rd: Node, stat: String, dr: Node = null) -> float:
	if rd == null or stat == "":
		return 1.0
	var usage: Variant = RunModifierHelper.get_mods(rd).get("plant_usage", {})
	if not (usage is Dictionary) or (usage as Dictionary).is_empty():
		return 1.0
	var reg := dr
	if reg == null:
		var ml := Engine.get_main_loop() as SceneTree
		reg = ml.root.get_node_or_null("DataRegistry") if ml else null
	if reg == null or not reg.has_method("get_plant"):
		return 1.0
	var tag_scores := {"producer": 0.0, "defender": 0.0, "offense": 0.0}
	var total := 0.0
	for pid in (usage as Dictionary):
		var sc := float((usage as Dictionary)[pid])
		var pd := reg.call("get_plant", str(pid)) as PlantData
		if pd == null or sc <= 0.0:
			continue
		total += sc
		if "producer" in pd.tags:
			tag_scores["producer"] += sc
		if "defender" in pd.tags:
			tag_scores["defender"] += sc
		if ("shooter" in pd.tags) or ("bomber" in pd.tags):
			tag_scores["offense"] += sc
	if total <= 0.0:
		return 1.0
	if stat in ["sun_efficiency", "harvesting"]:
		return clampf(1.0 + (tag_scores["producer"] / total) * 0.45, 1.0, 1.45)
	if stat == "plant_hp_pct":
		return clampf(1.0 + (tag_scores["defender"] / total) * 0.45, 1.0, 1.45)
	if stat in ["damage_pct", "attack_speed_pct", "crit_chance", "all"]:
		return clampf(1.0 + (tag_scores["offense"] / total) * 0.45, 1.0, 1.45)
	return 1.0


static func sort_chips_by_usage(rd: Node, pool: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	if rd == null or pool.size() <= 1:
		return
	var pairs: Array[Dictionary] = []
	for i in range(pool.size()):
		var ch: Dictionary = pool[i]
		var w := get_chip_stat_weight(rd, str(ch.get("stat", ""))) * rng.randf_range(0.85, 1.15)
		pairs.append({"idx": i, "w": w})
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["w"]) > float(b["w"])
	)
	var sorted: Array[Dictionary] = []
	for pr in pairs:
		sorted.append(pool[int(pr["idx"])])
	pool.assign(sorted)
