extends RefCounted
class_name SeasonWeatherHelper


static func _profile(season_index: int) -> Dictionary:

	var director: = load("res://scripts/roguelike/season_map_director.gd") as Script
	return director.call("get_season_weather_profile", season_index) as Dictionary




static func get_temp_offset(season_index: int) -> float:
	if season_index < 0:
		return 0.0
	return float(_profile(season_index).get("temp_offset", 0.0))


static func pick_raw_timeline(act_index: int, lv: int, is_elite: bool, is_boss: bool, is_cold: bool, time_of_day: String, season_index: int, rng: RandomNumberGenerator, difficulty_id: String = "normal") -> Array:
	if act_index == 1 and lv <= 2 and not is_elite and not is_boss and difficulty_id != "nightmare":
		return [{"primary": "clear", "overlay": "none", "duration": 9999.0}]
	var diff_shift: = -1 if difficulty_id == "casual" else (1 if difficulty_id == "hard" else (2 if difficulty_id == "nightmare" else 0))
	var eff: = clampi(lv + diff_shift + (1 if is_elite else 0) + (2 if is_boss else 0), 1, 9)
	var raw_w: Dictionary = _profile(season_index).get("weights", {}) as Dictionary
	var pool: Array[Dictionary] = []
	var total: = 0.0
	for k_v in raw_w:
		var k: = str(k_v)
		var w: = float(raw_w[k_v])
		if w <= 0.0:
			continue
		var primary: = k
		var overlay: = "none"
		if k in ["haze_fog", "dense_fog"]:
			primary = "overcast"
			overlay = k
		elif k == "heatwave" and (time_of_day != "day" or is_cold):
			primary = "overcast"
		elif k == "snow" and not is_cold and season_index != 3:
			primary = "rain"
		elif k == "blizzard" and not is_cold and season_index != 3:
			primary = "thunderstorm"
		if (is_boss or eff >= 7) and (primary in ["thunderstorm", "blizzard", "hail", "rain"] or overlay == "dense_fog"):
			w *= 1.8
		elif eff <= 2 and (primary in ["thunderstorm", "blizzard", "hail"]):
			w *= 0.45
		pool.append({"primary": primary, "overlay": overlay, "w": w})
		total += w
	if pool.is_empty():
		return [{"primary": "clear", "overlay": "none", "duration": 9999.0}]
	var roll: = rng.randf() * total
	var acc: = 0.0
	var chosen: Dictionary = pool[pool.size() - 1]
	for entry in pool:
		acc += float(entry["w"])
		if roll <= acc:
			chosen = entry
			break
	var cp: = str(chosen["primary"])
	var co: = str(chosen["overlay"])
	if co == "none" and time_of_day != "day" and cp == "rain" and rng.randf() < 0.35:
		co = "haze_fog"
	return [{"primary": cp, "overlay": co, "duration": 9999.0}]
