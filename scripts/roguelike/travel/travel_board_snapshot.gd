extends RefCounted
class_name TravelBoardSnapshot

## 跨关草坪阵容快照捕获、战后休整回血与零副作用序列化（零 Autoload 静态引用）

const EXCLUDED_TYPES := ["bomber", "mimic"]
const SLOT_ORDER := ["carrier", "main", "shell"]


static func capture(grid: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if grid == null or not grid.has_method("get_cell"):
		return out
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			var cell := grid.call("get_cell", r, c) as Node
			if cell == null:
				continue
			for slot_name in SLOT_ORDER:
				var prop := "carrier_plant" if slot_name == "carrier" else ("shell_plant" if slot_name == "shell" else "current_plant")
				var p := cell.get(prop) as Node
				var entry := _capture_plant(p, r, c, slot_name)
				if not entry.is_empty():
					out.append(entry)
	return out


static func _capture_plant(p: Node, row: int, col: int, slot_name: String) -> Dictionary:
	if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
		return {}
	if bool(p.get_meta("from_conveyor", false)) or EnvAdaptItemEffects.is_temp_carrier(p):
		return {}
	var pd := p.get("plant_data") as PlantData
	if pd == null or (pd.plant_type in EXCLUDED_TYPES):
		return {}
	var mhp := maxf(1.0, float(p.get("max_effective_health")))
	var chp := clampf(float(p.get("current_health")), 1.0, mhp)
	var state: Dictionary = {}
	match pd.plant_id:
		"sun_shroom":
			state["is_grown"] = bool(p.get("is_grown"))
			state["grow_timer"] = float(p.get("grow_timer"))
		"lily_pad":
			state["carrier_shield_hp"] = maxf(0.0, float(p.get("carrier_shield_hp")))
		"sea_shroom":
			state["dehydrate_timer"] = float(p.get("dehydrate_timer"))
		"chomper":
			state["is_chewing"] = bool(p.get("is_chewing"))
			state["chew_timer"] = float(p.get("chew_timer"))
		"magnet_shroom":
			state["held_count"] = int(p.get("held_count"))
			state["digest_timer"] = float(p.get("digest_timer"))
	return {
		"row": row,
		"col": col,
		"slot": slot_name,
		"plant_id": pd.plant_id,
		"star": clampi(int(p.get("star_level")), 1, PlantGrowthService.MAX_TIER),
		"exp": maxi(0, int(p.get("exp_level"))),
		"hp_ratio": clampf(chp / mhp, 0.05, 1.0),
		"is_imitater": bool(p.get("is_imitater_copy")),
		"imitater_bonus": float(p.get("imitater_bonus_mult")),
		"inscription": str(p.get("inscription")),
		"state": state,
	}


static func heal_snapshot(snapshot: Array, ratio: float = 0.15) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in snapshot:
		if item is Dictionary:
			var d := (item as Dictionary).duplicate(true)
			d["hp_ratio"] = clampf(float(d.get("hp_ratio", 1.0)) + ratio, 0.05, 1.0)
			out.append(d)
	return out
