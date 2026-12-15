extends RefCounted
class_name WeatherCatalog

## 真实气象前置、状态机迁移、渐变参数与三幕动态天气规划（无 Autoload 直接引用，严守 <=250 行）

const PRIMARY_DEFS := {
	"clear": {
		"name": "晴朗草坪", "sky_sun_mult": 1.0, "darkness": [0.0, 0.0, 0.0],
		"temp_day": 22.0, "temp_night": 15.0, "tint": Color(1.0, 1.0, 1.0, 0.0),
		"dur": [28.0, 44.0], "exp_bonus": 0.0, "wind": 0.0, "icon": "",
		"desc": "视野清晰，阳光充足，草本与产阳植物稳步发育。",
	},
	"heatwave": {
		"name": "晴热酷暑", "sky_sun_mult": 0.80, "darkness": [0.0, 0.0, 0.0],
		"temp_day": 37.0, "temp_night": 28.0, "tint": Color(1.0, 0.58, 0.16, 0.16),
		"dur": [22.0, 32.0], "exp_bonus": 0.12, "wind": 0.0, "icon": "res://assets/effects/sun/frame_00.png",
		"desc": "烈日高温蒸发加速！向日葵增产 +20%，非耐旱/菌菇植物触发烧根掉血。",
	},
	"overcast": {
		"name": "阴云蔽日", "sky_sun_mult": 1.20, "darkness": [0.12, 0.22, 0.28],
		"temp_day": 16.0, "temp_night": 11.0, "tint": Color(0.14, 0.20, 0.28, 0.16),
		"dur": [18.0, 26.0], "exp_bonus": 0.05, "wind": 0.15, "icon": "res://assets/weather/cloud_1.png",
		"desc": "阴云汇聚，天降阳光减慢 +20%，系降水与雷暴的过渡预警期。",
	},
	"rain": {
		"name": "狂风暴雨", "sky_sun_mult": 1.30, "darkness": [0.20, 0.34, 0.42],
		"temp_day": 14.0, "temp_night": 10.0, "tint": Color(0.05, 0.11, 0.22, 0.24),
		"dur": [26.0, 38.0], "exp_bonus": 0.15, "wind": 0.45, "icon": "res://assets/weather/icon_rain.png",
		"desc": "持续降雨渐生浅水洼并加深为深水坑（陆生植物沤根），阵风助推僵尸并微偏弹道。",
	},
	"thunderstorm": {
		"name": "雷暴强袭", "sky_sun_mult": 0.0, "darkness": [0.42, 0.62, 0.80],
		"temp_day": 13.0, "temp_night": 9.0, "tint": Color(0.04, 0.08, 0.18, 0.26),
		"dur": [22.0, 32.0], "exp_bonus": 0.25, "wind": 0.65, "icon": "res://assets/weather/icon_thunder.png",
		"desc": "阴云雷暴天降阳光暂停，闪电照亮全场且优先劈击金属护甲僵尸（水坑 1.5x 感电）。",
	},
	"snow": {
		"name": "纷飞降雪", "sky_sun_mult": 1.25, "darkness": [0.06, 0.18, 0.28],
		"temp_day": -4.0, "temp_night": -8.0, "tint": Color(0.70, 0.86, 1.0, 0.12),
		"dur": [24.0, 36.0], "exp_bonus": 0.15, "wind": 0.30, "icon": "res://assets/weather/icon_snow.png",
		"desc": "寒冷 Lv.1：寒冰系伤害 +15%/控场延长，常规植物攻速 -10%（火炬/岩浆圈免除）。",
	},
	"blizzard": {
		"name": "极寒暴雪", "sky_sun_mult": 1.45, "darkness": [0.16, 0.32, 0.46],
		"temp_day": -16.0, "temp_night": -20.0, "tint": Color(0.58, 0.80, 1.0, 0.24),
		"dur": [18.0, 28.0], "exp_bonus": 0.28, "wind": 0.90, "icon": "res://assets/weather/icon_snow.png",
		"desc": "寒冷 Lv.2：暴风雪极大增强寒冰系，无热源植物攻速 -20% 且久冻掉血、草地概率临时结冰。",
	},
	"hail": {
		"name": "冰雹突袭", "sky_sun_mult": 1.35, "darkness": [0.22, 0.36, 0.46],
		"temp_day": 2.0, "temp_night": -2.0, "tint": Color(0.18, 0.28, 0.40, 0.22),
		"dur": [18.0, 26.0], "exp_bonus": 0.20, "wind": 0.60, "icon": "res://assets/weather/icon_wind.png",
		"desc": "冰雹冷锋砸击暴露在外的植物与无甲僵尸，地面伴随微寒减益。",
	},
}

const OVERLAY_DEFS := {
	"none": {
		"name": "", "d_start": 1.0, "d_end": 1.0, "rho": 0.0, "power": 1.0, "v_min": 1.0, "exp_bonus": 0.0,
	},
	"haze_fog": {
		"name": "轻度雾霾", "d_start": 0.22, "d_end": 1.0, "rho": 0.72, "power": 1.35, "v_min": 0.28, "exp_bonus": 0.10,
	},
	"dense_fog": {
		"name": "浓重雾霾", "d_start": 0.16, "d_end": 0.88, "rho": 1.0, "power": 1.0, "v_min": 0.0, "exp_bonus": 0.18,
	},
}

const VALID_TRANSITIONS := {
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
	return (PRIMARY_DEFS.get(primary, PRIMARY_DEFS["clear"]) as Dictionary)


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
	if primary in ["rain", "thunderstorm", "snow", "hail"]:
		return "haze_fog" if overlay == "dense_fog" else overlay
	return overlay


static func get_target_darkness(primary: String, time_of_day: String, intensity: float = 1.0) -> float:
	var def := get_primary_def(primary)
	var arr: Array = def.get("darkness", [0.0, 0.0, 0.0]) as Array
	var ti := 2 if time_of_day == "night" else (1 if time_of_day == "dusk" else 0)
	var base := float(arr[ti]) if ti < arr.size() else 0.0
	return clampf(base * lerpf(0.85, 1.12, clampf(intensity, 0.5, 1.4)), 0.0, 0.86)


static func get_ambient_temp(primary: String, time_of_day: String) -> float:
	var def := get_primary_def(primary)
	if time_of_day == "night":
		return float(def.get("temp_night", 15.0))
	var day_t := float(def.get("temp_day", 22.0))
	if time_of_day == "dusk":
		return lerpf(day_t, float(def.get("temp_night", 15.0)), 0.45)
	return day_t


static func format_weather_title(primary: String, overlay: String) -> String:
	var p_name := str(get_primary_def(primary).get("name", "晴朗草坪"))
	if overlay == "haze_fog":
		return "轻雾·%s" % p_name if primary != "overcast" else "阴天·轻雾"
	if overlay == "dense_fog":
		return "浓雾·%s" % p_name if primary != "overcast" else "阴天·浓雾"
	return p_name


static func normalize_hazard(hazard: Dictionary, time_of_day: String = "day", is_cold: bool = false) -> Dictionary:
	var d := hazard.duplicate(true)
	var hid := str(d.get("id", "clear"))
	if d.has("primary") and d.has("timeline"):
		var tlist: Array = d.get("timeline", []) as Array
		if not tlist.is_empty():
			return d

	var primary := "clear"
	var overlay := "none"
	match hid:
		"clear":
			primary = "clear"
		"overcast", "heatwave", "rain", "thunderstorm", "snow", "blizzard", "hail":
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
	var p_def := get_primary_def(primary)
	var o_def := get_overlay_def(overlay)
	var dur_arr: Array = p_def.get("dur", [28.0, 40.0]) as Array
	var phase := {"primary": primary, "overlay": overlay, "duration": float(dur_arr[1])}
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
		var bonus := clampf(float(p_def.get("exp_bonus", 0.0)) + float(o_def.get("exp_bonus", 0.0)), 0.0, 0.35)
		d["exp_mult"] = 1.0 + bonus
	return d


static func build_node_weather_plan(act_index: int, lv: int, ntype: int, terrain_preset: String, time_of_day: String, rng: RandomNumberGenerator) -> Dictionary:
	var is_cold := (act_index == 2) or (terrain_preset in ["ice_lanes", "frost_basin"])
	var is_elite := ntype == 1 # MapNode.NodeType.ELITE
	var is_boss := ntype == 4  # MapNode.NodeType.BOSS
	var raw_phases: Array = _pick_raw_timeline(act_index, lv, is_elite, is_boss, is_cold, time_of_day, rng)
	var clean: Array = _sanitize_timeline(raw_phases, is_cold, time_of_day, rng)
	var first: Dictionary = clean[0] as Dictionary
	var names: Array[String] = []
	var max_bonus := 0.0
	for ph in clean:
		var pn := format_weather_title(str(ph["primary"]), str(ph["overlay"]))
		if names.is_empty() or names[names.size() - 1] != pn:
			names.append(pn)
		var b := float(get_primary_def(str(ph["primary"])).get("exp_bonus", 0.0)) + float(get_overlay_def(str(ph["overlay"])).get("exp_bonus", 0.0))
		max_bonus = maxf(max_bonus, b)
	var night_b := 0.15 if time_of_day == "night" else 0.0
	var exp_mult := clampf(1.0 + max_bonus + night_b, 1.0, 1.45)
	var primary0 := str(first["primary"])
	var overlay0 := str(first["overlay"])
	return {
		"id": _compat_hazard_id(primary0, overlay0),
		"name": format_weather_title(primary0, overlay0),
		"primary": primary0,
		"overlay": overlay0,
		"timeline": clean,
		"forecast_short": " → ".join(names),
		"time_of_day": time_of_day,
		"is_cold": is_cold,
		"intensity": 1.15 if (is_boss or act_index >= 3) else 1.0,
		"fog_cols": 4 if overlay0 == "dense_fog" else (3 if overlay0 == "haze_fog" else 0),
		"exp_mult": exp_mult,
		"desc": str(get_primary_def(primary0).get("desc", "")),
	}


static func _pick_raw_timeline(act_index: int, lv: int, is_elite: bool, is_boss: bool, is_cold: bool, time_of_day: String, rng: RandomNumberGenerator) -> Array:
	if act_index == 1 and lv <= 2 and not is_elite and not is_boss: return [_ph("clear", "none", 40.0)]
	var roll := rng.randf()
	if is_cold:
		if is_boss: return [_ph("overcast", "none", 20.0), _ph("snow", "none", 26.0), _ph("blizzard", "none", 24.0), _ph("snow", "none", 24.0)]
		if is_elite: return [_ph("overcast", "none", 19.0), _ph("snow", "haze_fog", 26.0), _ph("blizzard", "none", 22.0)] if roll < 0.6 else [_ph("overcast", "none", 20.0), _ph("hail", "none", 22.0), _ph("snow", "none", 26.0)]
		if lv <= 1: return [_ph("overcast", "none", 24.0), _ph("snow", "none", 30.0)]
		if roll < 0.35: return [_ph("overcast", "none", 22.0), _ph("snow", "none", 30.0)]
		if roll < 0.68: return [_ph("overcast", "none", 20.0), _ph("hail", "none", 22.0), _ph("snow", "none", 26.0)]
		return [_ph("overcast", "haze_fog", 22.0), _ph("snow", "haze_fog", 28.0)]
	if act_index >= 3:
		if is_boss: return [_ph("overcast", "haze_fog", 20.0), _ph("rain", "haze_fog", 26.0), _ph("thunderstorm", "haze_fog", 26.0), _ph("rain", "haze_fog", 24.0)]
		if is_elite: return [_ph("overcast", "haze_fog", 20.0), _ph("overcast", "dense_fog", 28.0)] if roll < 0.45 else [_ph("overcast", "none", 20.0), _ph("rain", "none", 25.0), _ph("thunderstorm", "haze_fog", 24.0)]
		if roll < 0.38: return [_ph("overcast", "haze_fog", 22.0), _ph("overcast", "dense_fog", 28.0)]
		if roll < 0.72: return [_ph("overcast", "none", 20.0), _ph("rain", "none", 26.0), _ph("overcast", "haze_fog", 24.0)]
		return [_ph("overcast", "none", 19.0), _ph("thunderstorm", "none", 26.0), _ph("rain", "haze_fog", 24.0)]
	if is_boss: return [_ph("overcast", "none", 20.0), _ph("rain", "none", 26.0), _ph("thunderstorm", "none", 25.0), _ph("overcast", "haze_fog", 22.0)]
	if is_elite: return [_ph("clear", "none", 18.0), _ph("heatwave", "none", 24.0), _ph("overcast", "none", 20.0)] if (time_of_day == "day" and roll < 0.4) else [_ph("overcast", "none", 20.0), _ph("rain", "none", 26.0), _ph("overcast", "haze_fog", 22.0)]
	if lv <= 4:
		if roll < 0.36: return [_ph("clear", "none", 40.0)]
		if roll < 0.70: return [_ph("clear", "none", 20.0), _ph("overcast", "none", 24.0)]
		return [_ph("overcast", "none", 20.0), _ph("rain", "none", 28.0)]
	if time_of_day == "day" and roll < 0.34: return [_ph("clear", "none", 18.0), _ph("heatwave", "none", 26.0), _ph("overcast", "none", 22.0)]
	if roll < 0.72: return [_ph("overcast", "none", 20.0), _ph("rain", "none", 26.0), _ph("overcast", "haze_fog" if rng.randf() < 0.55 else "none", 24.0)]
	return [_ph("overcast", "haze_fog", 22.0), _ph("overcast", "dense_fog" if time_of_day != "day" else "haze_fog", 26.0)]


static func _sanitize_timeline(raw: Array, is_cold: bool, time_of_day: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for ph in raw:
		var p := str(ph.get("primary", "clear"))
		var o := resolve_overlay_for_primary(p, str(ph.get("overlay", "none")), time_of_day)
		var dur := float(ph.get("duration", 24.0))
		if not out.is_empty():
			var prev_p := str(out[out.size() - 1]["primary"])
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
