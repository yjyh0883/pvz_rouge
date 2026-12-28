extends RefCounted
class_name SceneBackgroundCatalog




static func resolve_background(base_bg_path: String, time_of_day: String, terrain_preset: String = "", base_tint: Color = Color.WHITE) -> Dictionary:
	var day_path: = base_bg_path if base_bg_path != "" else "res://assets/backgrounds/lawn_day.jpg"
	var night_path: = "res://assets/backgrounds/lawn_night.jpg"
	if day_path == night_path: day_path = "res://assets/backgrounds/lawn_day.jpg"
	var night_tint: = Color(0.84, 0.88, 1.0, 1.0)

	if terrain_preset in ["pool", "pool_canal"] or ("pool" in day_path):
		day_path = _first_existing(["res://assets/backgrounds/lawn_pool_5row_day.jpg", "res://assets/backgrounds/lawn_pool_day.jpg", day_path])
		night_path = _first_existing(["res://assets/backgrounds/lawn_pool_5row_night.jpg", "res://assets/backgrounds/lawn_pool_night.jpg", "res://assets/backgrounds/lawn_night.jpg"])
		night_tint = Color(0.86, 0.9, 1.0, 1.0)
	elif terrain_preset in ["roof", "scorch_roof"] or ("roof" in day_path):
		day_path = _first_existing(["res://assets/backgrounds/lawn_roof_day.jpg", day_path])
		night_path = _first_existing(["res://assets/backgrounds/lawn_roof_night.jpg", "res://assets/backgrounds/lawn_night.jpg"])
		night_tint = Color(0.92, 0.92, 1.0, 1.0)
	elif terrain_preset == "pansidong_cavern" or ("pansidong" in day_path):
		day_path = _first_existing(["res://assets/backgrounds/lawn_pansidong.jpg", day_path])
		night_path = day_path
		night_tint = Color(0.84, 0.78, 0.98, 1.0)
	elif terrain_preset == "baiguling_ridge" or ("baiguling" in day_path):
		day_path = _first_existing(["res://assets/backgrounds/lawn_baiguling.jpg", day_path])
		night_path = day_path
		night_tint = Color(0.76, 0.88, 1.02, 1.0)
	elif terrain_preset == "chinese_garden" or ("chinese_garden" in day_path):
		day_path = _first_existing(["res://assets/backgrounds/lawn_chinese_garden.jpg", day_path])
		night_path = day_path
		night_tint = Color(0.76, 0.80, 0.96, 1.0)
	elif terrain_preset == "sod_3row":
		day_path = _first_existing(["res://assets/backgrounds/lawn_sod_3row.jpg", day_path])
	elif terrain_preset == "sod_1row":
		day_path = _first_existing(["res://assets/backgrounds/lawn_sod_1row.jpg", day_path])
	elif terrain_preset == "unsodded":
		day_path = _first_existing(["res://assets/backgrounds/lawn_unsodded.jpg", day_path])
	elif terrain_preset == "frozen_lake":
		day_path = _first_existing(["res://assets/backgrounds/lawn_frozen_lake.jpg", "res://assets/backgrounds/lawn_frostbite.jpg", day_path])
		night_path = day_path
		night_tint = Color(0.64, 0.74, 0.94, 1.0)
	elif "frostbite" in day_path or terrain_preset in ["ice_lanes", "frost_basin"]:
		day_path = _first_existing(["res://assets/backgrounds/lawn_frostbite.jpg", day_path])
		night_path = day_path
		night_tint = Color(0.62, 0.72, 0.92, 1.0)

	if time_of_day == "night":
		var p_n: = night_path if ResourceLoader.exists(night_path) else "res://assets/backgrounds/lawn_night.jpg"
		return {"path": p_n, "tint": night_tint}
	if time_of_day == "dusk":
		var p_d: = day_path if ResourceLoader.exists(day_path) else "res://assets/backgrounds/lawn_day.jpg"
		return {"path": p_d, "tint": base_tint * Color(1.0, 0.8, 0.64, 1.0)}
	var p_day: = day_path if ResourceLoader.exists(day_path) else "res://assets/backgrounds/lawn_day.jpg"
	return {"path": p_day, "tint": base_tint * Color(1.0, 0.9, 0.74) if time_of_day == "dawn" else base_tint}


static func parse_tint(raw_tint: Variant, fallback: Color) -> Color:
	if raw_tint is Color:
		return raw_tint as Color
	if raw_tint is Array and (raw_tint as Array).size() >= 3:
		var a: = raw_tint as Array
		return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() >= 4 else 1.0)
	if raw_tint is Dictionary:
		var d: = raw_tint as Dictionary
		return Color(float(d.get("r", 1.0)), float(d.get("g", 1.0)), float(d.get("b", 1.0)), float(d.get("a", 1.0)))
	return fallback


static func _first_existing(cands: Array[String]) -> String:
	for p in cands:
		if p != "" and ResourceLoader.exists(p):
			return p
	return "res://assets/backgrounds/lawn_day.jpg"
