extends RefCounted
class_name WeatherCatalog



const PRIMARY_DEFS: = {
	"clear": {
		"name": "晴朗草坪", "sky_sun_mult": 1.0, "darkness": [0.0, 0.0, 0.0], 
		"temp_day": 22.0, "temp_night": 15.0, "tint": Color(1.0, 1.0, 1.0, 0.0), 
		"dur": [28.0, 44.0], "exp_bonus": 0.0, "wind": 0.0, "icon": "res://assets/weather/icon_clear.png", 
		"desc": "视野清晰，阳光正常，稳步发育", 
	}, 
	"heatwave": {
		"name": "晴热酷暑", "sky_sun_mult": 0.8, "darkness": [0.0, 0.0, 0.0], 
		"temp_day": 37.0, "temp_night": 28.0, "tint": Color(1.0, 0.54, 0.12, 0.24), 
		"dur": [22.0, 32.0], "exp_bonus": 0.12, "wind": 0.0, "icon": "res://assets/weather/icon_heatwave.png", 
		"desc": "高温蒸发加速；向日葵+20%产阳，非耐旱/菌菇触发烧根", 
	}, 
	"overcast": {
		"name": "阴云蔽日", "sky_sun_mult": 1.2, "darkness": [0.16, 0.26, 0.32], 
		"temp_day": 16.0, "temp_night": 11.0, "tint": Color(0.14, 0.22, 0.34, 0.28), 
		"dur": [18.0, 26.0], "exp_bonus": 0.05, "wind": 0.15, "icon": "res://assets/weather/icon_overcast.png", 
		"desc": "阴云汇聚，天降阳光减慢20%，降水/雷暴前兆", 
	}, 
	"rain": {
		"name": "狂风暴雨", "sky_sun_mult": 1.3, "darkness": [0.22, 0.36, 0.44], 
		"temp_day": 14.0, "temp_night": 10.0, "tint": Color(0.06, 0.14, 0.28, 0.32), 
		"dur": [26.0, 38.0], "exp_bonus": 0.15, "wind": 0.45, "icon": "res://assets/weather/icon_rain.png", 
		"desc": "持续降雨生水坑(陆生沤根)，阵风推僵偏弹道", 
	}, 
	"thunderstorm": {
		"name": "雷暴强袭", "sky_sun_mult": 0.0, "darkness": [0.42, 0.62, 0.8], 
		"temp_day": 13.0, "temp_night": 9.0, "tint": Color(0.05, 0.09, 0.24, 0.34), 
		"dur": [22.0, 32.0], "exp_bonus": 0.25, "wind": 0.65, "icon": "res://assets/weather/icon_thunder.png", 
		"desc": "停天阳、闪电优先劈金属甲僵尸(水坑1.5×感电)", 
	}, 
	"snow": {
		"name": "纷飞降雪", "sky_sun_mult": 1.25, "darkness": [0.06, 0.18, 0.28], 
		"temp_day": -4.0, "temp_night": -8.0, "tint": Color(0.66, 0.86, 1.0, 0.22), 
		"dur": [24.0, 36.0], "exp_bonus": 0.15, "wind": 0.3, "icon": "res://assets/weather/icon_snow.png", 
		"desc": "寒冷Lv1：冰系伤+15%/控场延长，常规攻速-10%(火炬免除)", 
	}, 
	"blizzard": {
		"name": "极寒暴雪", "sky_sun_mult": 1.45, "darkness": [0.16, 0.32, 0.46], 
		"temp_day": -16.0, "temp_night": -20.0, "tint": Color(0.56, 0.8, 1.0, 0.34), 
		"dur": [18.0, 28.0], "exp_bonus": 0.28, "wind": 0.9, "icon": "res://assets/weather/icon_blizzard.png", 
		"desc": "寒冷Lv2：强增冰系，无热源速-20%且冻伤，概率结冰", 
	}, 
	"hail": {
		"name": "冰雹突袭", "sky_sun_mult": 1.35, "darkness": [0.22, 0.36, 0.46], 
		"temp_day": 2.0, "temp_night": -2.0, "tint": Color(0.16, 0.3, 0.46, 0.3), 
		"dur": [18.0, 26.0], "exp_bonus": 0.2, "wind": 0.6, "icon": "res://assets/weather/icon_hail.png", 
		"desc": "冷锋冰雹砸击无防植物与无甲僵尸，地面微寒", 
	}, 
}

const OVERLAY_DEFS: = {
	"none": {
		"name": "", "d_start": 1.0, "d_end": 1.0, "rho": 0.0, "power": 1.0, "v_min": 1.0, "exp_bonus": 0.0, 
	}, 
	"haze_fog": {
		"name": "轻度雾霾", "d_start": 0.22, "d_end": 1.0, "rho": 0.72, "power": 1.35, "v_min": 0.28, "exp_bonus": 0.1, "icon": "res://assets/weather/icon_haze_fog.png", 
	}, 
	"dense_fog": {
		"name": "浓重雾霾", "d_start": 0.16, "d_end": 0.88, "rho": 1.0, "power": 1.0, "v_min": 0.0, "exp_bonus": 0.18, "icon": "res://assets/weather/icon_dense_fog.png", 
	}, 
}

const VALID_TRANSITIONS: = {
	"clear": ["overcast", "heatwave"], 
	"heatwave": ["clear", "overcast"], 
	"overcast": ["clear", "rain", "thunderstorm", "snow", "hail"], 
	"rain": ["overcast", "thunderstorm", "hail"], 
	"thunderstorm": ["rain", "overcast"], 
	"snow": ["overcast", "blizzard"], 
	"blizzard": ["snow", "overcast"], 
	"hail": ["overcast", "snow", "rain"], 
}


static func get_primary_def(primary: String) -> Dictionary:
	if primary == FloodWeatherService.ID: return FloodWeatherService.get_weather_def()
	return (PRIMARY_DEFS[primary] as Dictionary) if PRIMARY_DEFS.has(primary) else (BiomeEnvCatalog.get_weather_def(primary) if BiomeEnvCatalog.is_biome_weather(primary) else (PRIMARY_DEFS["clear"] as Dictionary))


static func get_overlay_def(overlay: String) -> Dictionary:
	return (OVERLAY_DEFS.get(overlay, OVERLAY_DEFS["none"]) as Dictionary)


static func can_transition(from_p: String, to_p: String, is_cold: bool = false, time_of_day: String = "day") -> bool:
	if from_p == to_p:
		return true
	var allowed: Array = VALID_TRANSITIONS.get(from_p, []) as Array
	if not (to_p in allowed):
		return false
	if to_p == "heatwave":
		return time_of_day == "day" and not is_cold
	if from_p == "overcast" and to_p == "thunderstorm":
		return time_of_day in ["dusk", "night"]
	if to_p == "snow" and not is_cold:
		return false
	if to_p == "rain" and is_cold and from_p == "overcast":
		return false
	return true


static func resolve_overlay_for_primary(primary: String, overlay: String, time_of_day: String) -> String:
	if overlay == "" or overlay == "none":
		return "none"
	if primary == "blizzard":
		return "none"
	if primary in ["clear", "heatwave"]:
		return "haze_fog" if time_of_day != "day" else "none"
	if primary in ["rain", "flood_rain", "thunderstorm", "snow", "hail"]:
		return "haze_fog" if overlay == "dense_fog" else overlay
	return overlay


static func get_target_darkness(primary: String, time_of_day: String, intensity: float = 1.0) -> float:
	var def: = get_primary_def(primary)
	var arr: Array = def.get("darkness", [0.0, 0.0, 0.0]) as Array
	var ti: = 2 if time_of_day == "night" else (1 if time_of_day == "dusk" else 0)
	var base: = float(arr[ti]) if ti < arr.size() else 0.0
	return clampf(base * lerpf(0.85, 1.12, clampf(intensity, 0.5, 1.4)), 0.0, 0.86)


static func get_ambient_temp(primary: String, time_of_day: String, season_index: int = -1) -> float:
	var def: = get_primary_def(primary)
	var offset: = SeasonWeatherHelper.get_temp_offset(season_index)
	if time_of_day == "night":
		return float(def.get("temp_night", 15.0)) + offset
	var day_t: = float(def.get("temp_day", 22.0))
	return (lerpf(day_t, float(def.get("temp_night", 15.0)), 0.45) if time_of_day == "dusk" else day_t) + offset


static func format_weather_title(primary: String, overlay: String) -> String:
	var p_name: = str(get_primary_def(primary).get("name", "晴朗草坪"))
	if overlay == "haze_fog":
		return "轻雾·%s" % p_name if primary != "overcast" else "阴天·轻雾"
	if overlay == "dense_fog":
		return "浓雾·%s" % p_name if primary != "overcast" else "阴天·浓雾"
	return p_name


static func normalize_hazard(hazard: Dictionary, time_of_day: String = "day", is_cold: bool = false) -> Dictionary:
	var d: = hazard.duplicate(true)
	var hid: = str(d.get("id", "clear"))
	if d.has("primary") and d.has("timeline"):
		var tlist: Array = d.get("timeline", []) as Array
		if not tlist.is_empty():
			return d

	var primary: = "clear"
	var overlay: = "none"
	match hid:
		"clear":
			primary = "clear"
		"overcast", "heatwave", "rain", "flood_rain", "thunderstorm", "snow", "blizzard", "hail", "silk_miasma", "bone_gale", "osmanthus_mist":
			primary = hid
		"light_fog":
			primary = "overcast" if time_of_day == "day" else "clear"
			overlay = "haze_fog"
		"fog":
			primary = "overcast"
			overlay = "dense_fog"
		"rainstorm":
			primary = "rain"
		"lightning_blackout":
			primary = "thunderstorm"
		"fog_lightning":
			primary = "thunderstorm"
			overlay = "haze_fog"
		_:
			primary = "clear"

	overlay = resolve_overlay_for_primary(primary, overlay, time_of_day)
	var p_def: = get_primary_def(primary)
	var o_def: = get_overlay_def(overlay)
	var dur_arr: Array = p_def.get("dur", [28.0, 40.0]) as Array
	var phase: = {"primary": primary, "overlay": overlay, "duration": float(dur_arr[1])}
	d["primary"] = primary
	d["overlay"] = overlay
	d["time_of_day"] = str(d.get("time_of_day", time_of_day))
	d["is_cold"] = bool(d.get("is_cold", is_cold or primary in ["snow", "blizzard", "hail"]))
	d["timeline"] = [phase]
	d["forecast_short"] = format_weather_title(primary, overlay)
	if not d.has("name") or str(d.get("name", "")) == "":
		d["name"] = format_weather_title(primary, overlay)
	if not d.has("desc") or str(d.get("desc", "")) == "":
		d["desc"] = str(p_def.get("desc", ""))
	if not d.has("exp_mult"):
		var bonus: = clampf(float(p_def.get("exp_bonus", 0.0)) + float(o_def.get("exp_bonus", 0.0)), 0.0, 0.35)
		d["exp_mult"] = 1.0 + bonus
	return d


static func build_node_weather_plan(act_index: int, lv: int, ntype: int, terrain_preset: String, time_of_day: String, rng: RandomNumberGenerator, difficulty_id: String = "normal", season_index: int = -1) -> Dictionary:
	var is_cold: = (act_index == 2) or (season_index == 3) or (terrain_preset in ["ice_lanes", "frost_basin", "frozen_lake"])
	var is_elite: = ntype == 1
	var is_boss: = ntype == 4
	var raw_phases: Array = SeasonWeatherHelper.pick_raw_timeline(act_index, lv, is_elite, is_boss, is_cold, time_of_day, season_index, rng, difficulty_id) if season_index >= 0 else _pick_raw_timeline(act_index, lv, is_elite, is_boss, is_cold, time_of_day, rng, difficulty_id)
	var clean: Array = _sanitize_timeline(raw_phases, is_cold, time_of_day, rng)
	if PowerCurseItemEffects.is_eclipse_active(): clean = CurseItemEffects.eclipse_timeline(clean, is_cold, rng)
	var first: Dictionary = clean[0] as Dictionary
	var clamped: = EndingBiomeRules.clamp_weather_for_preset(terrain_preset, str(first["primary"]), str(first["overlay"]), rng)
	var primary0: = str(clamped["primary"]); var overlay0: = str(clamped["overlay"])
	if PowerCurseItemEffects.is_eclipse_active():
		var ec: = PowerCurseItemEffects.replace_clear_weather(primary0, overlay0, is_cold, rng);primary0 = str(ec["primary"]);overlay0 = str(ec["overlay"])
	clean[0] = _ph(primary0, overlay0, float(first.get("duration", 9999.0)))
	var max_bonus: = float(get_primary_def(primary0).get("exp_bonus", 0.0)) + float(get_overlay_def(overlay0).get("exp_bonus", 0.0))
	var night_b: = 0.15 if time_of_day == "night" else 0.0
	var exp_mult: = clampf(1.0 + max_bonus + night_b, 1.0, 1.45)
	var title: = format_weather_title(primary0, overlay0)
	return WaterWeatherPolicy.sanitize({
		"id": _compat_hazard_id(primary0, overlay0), 
		"name": title, 
		"primary": primary0, 
		"overlay": overlay0, 
		"timeline": clean, 
		"forecast_short": title, 
		"time_of_day": time_of_day, 
		"is_cold": is_cold, 
		"season_index": season_index, 
		"temp_offset": SeasonWeatherHelper.get_temp_offset(season_index), 
		"intensity": 1.15 if (is_boss or act_index >= 3) else 1.0, 
		"fog_cols": 4 if overlay0 == "dense_fog" else (3 if overlay0 == "haze_fog" else 0), 
		"exp_mult": exp_mult, 
		"desc": str(get_primary_def(primary0).get("desc", "")), 
	}, WaterWeatherPolicy.has_liquid_preset(terrain_preset), time_of_day)


static func _pick_raw_timeline(act_index: int, lv: int, is_elite: bool, is_boss: bool, is_cold: bool, time_of_day: String, rng: RandomNumberGenerator, difficulty_id: String = "normal") -> Array:
	var diff_shift: = -1 if difficulty_id == "casual" else (1 if difficulty_id == "hard" else (2 if difficulty_id == "nightmare" else 0))
	var eff: = clampi(lv + diff_shift + (1 if is_elite else 0) + (2 if is_boss else 0), 1, 9)
	if act_index == 1 and lv <= 2 and not is_elite and not is_boss and difficulty_id != "nightmare":
		return [_ph("clear", "none", 9999.0)]
	var roll: = rng.randf()
	if is_cold:
		if is_boss or eff >= 7:
			return [_ph("blizzard" if roll < 0.65 else "hail", "none", 9999.0)]
		if eff <= 2:
			return [_ph("overcast" if roll < 0.55 else "snow", "none", 9999.0)]
		if eff <= 4:
			return [_ph("snow", "haze_fog" if roll < 0.35 else "none", 9999.0)]
		return [_ph("hail" if roll < 0.45 else ("blizzard" if roll < 0.78 else "snow"), "none", 9999.0)]
	if act_index >= 3:
		if is_boss or eff >= 7:
			return [_ph("thunderstorm" if roll < 0.62 else "overcast", "haze_fog" if roll < 0.62 else "dense_fog", 9999.0)]
		if eff <= 2:
			return [_ph("overcast" if roll < 0.65 else "rain", "haze_fog", 9999.0)]
		if eff <= 4:
			return [_ph("overcast" if roll < 0.5 else "rain", "dense_fog" if roll < 0.5 else "haze_fog", 9999.0)]
		return [_ph("thunderstorm" if roll < 0.42 else ("overcast" if roll < 0.72 else "rain"), "dense_fog" if (roll >= 0.42 and roll < 0.72) else "haze_fog", 9999.0)]
	if is_boss or eff >= 7:
		return [_ph("thunderstorm" if (time_of_day != "day" or is_boss) and roll < 0.6 else "rain", "none", 9999.0)]
	if eff <= 2:
		return [_ph("clear", "none", 9999.0)]
	if eff <= 3:
		return [_ph("clear" if roll < 0.45 else "overcast", "none", 9999.0)]
	if eff <= 4:
		if time_of_day == "day" and roll < 0.34:
			return [_ph("heatwave", "none", 9999.0)]
		return [_ph("overcast" if roll < 0.6 else "rain", "none", 9999.0)]
	if time_of_day == "day" and roll < 0.3:
		return [_ph("heatwave", "none", 9999.0)]
	if roll < 0.72:
		return [_ph("rain", "haze_fog" if (time_of_day != "day" and rng.randf() < 0.4) else "none", 9999.0)]
	return [_ph("overcast", "dense_fog" if time_of_day != "day" else "haze_fog", 9999.0)]


static func _sanitize_timeline(raw: Array, is_cold: bool, time_of_day: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for ph in raw:
		var p: = str(ph.get("primary", "clear"))
		var o: = resolve_overlay_for_primary(p, str(ph.get("overlay", "none")), time_of_day)
		var dur: = float(ph.get("duration", 24.0))
		if not out.is_empty():
			var prev_p: = str(out[out.size() - 1]["primary"])
			if not can_transition(prev_p, p, is_cold, time_of_day):
				p = "overcast" if can_transition(prev_p, "overcast", is_cold, time_of_day) else prev_p
				o = resolve_overlay_for_primary(p, o, time_of_day)
			elif prev_p == "rain" and p == "overcast" and o == "none" and rng.randf() < 0.55:
				o = "haze_fog"
		out.append(_ph(p, o, dur))
	if out.is_empty():
		out.append(_ph("clear", "none", 36.0))
	return out


static func _ph(primary: String, overlay: String, duration: float) -> Dictionary:
	return {"primary": primary, "overlay": overlay, "duration": duration}


static func _compat_hazard_id(primary: String, overlay: String) -> String:
	if primary == "rain": return "rainstorm"
	if primary == "thunderstorm": return "fog_lightning" if overlay != "none" else "lightning_blackout"
	if overlay == "dense_fog": return "fog"
	if overlay == "haze_fog": return "light_fog"
	return primary
