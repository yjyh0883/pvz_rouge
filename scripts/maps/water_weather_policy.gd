extends RefCounted
class_name WaterWeatherPolicy

## 液态水域不叠加冰雪。未来独立冰封地图必须不使用这些液态地形入口。
const WATER_PRESETS: Array[String] = ["pool", "pool_canal", "flooded_yard", "roof_waterpark"]
const FROZEN_PRECIPITATION: Array[String] = ["snow", "blizzard", "hail"]


static func has_liquid_preset(preset: String) -> bool:
	return preset in WATER_PRESETS


static func has_liquid_grid(grid: Node) -> bool:
	if grid == null or FrozenLakeService.is_active(grid): return false
	for cell: Node in grid.get("cells"):
		if cell != null and int(cell.get("terrain_type")) == TerrainRule.TerrainType.WATER: return true
	return false


static func has_water_plan(hazard: Dictionary) -> bool:
	return FloodWeatherService.is_flood_hazard(hazard) or hazard.has("flood_plan")


static func compatible_primary(primary: String, liquid: bool) -> String:
	return "overcast" if liquid and primary in FROZEN_PRECIPITATION else primary


static func sanitize(hazard: Dictionary, liquid: bool, tod: String = "day") -> Dictionary:
	if not liquid or hazard.is_empty(): return hazard
	var out := WeatherCatalog.normalize_hazard(hazard, tod, bool(hazard.get("is_cold", false)))
	var timeline: Array = out.get("timeline", [])
	var changed := false
	for phase: Dictionary in timeline:
		var original := str(phase.get("primary", "clear"))
		var compatible := compatible_primary(original, true)
		if compatible != original:
			phase["primary"] = compatible
			phase["overlay"] = WeatherCatalog.resolve_overlay_for_primary(compatible, str(phase.get("overlay", "none")), tod)
			changed = true
	if not changed:
		if not bool(hazard.get("is_cold", false)):
			return hazard
		var cold_cleared := out.duplicate(true)
		cold_cleared["is_cold"] = false
		return cold_cleared
	out["is_cold"] = false
	var first: Dictionary = timeline[0]
	var primary := str(first.get("primary", "clear"))
	var overlay := str(first.get("overlay", "none"))
	var old_primary := str(out.get("primary", "clear"))
	var old_overlay := str(out.get("overlay", "none"))
	if old_primary != primary or old_overlay != overlay:
		# 保留夜晚等奖励修正，仅替换实际天气的奖励贡献。
		var old_bonus := float(WeatherCatalog.get_primary_def(old_primary).get("exp_bonus", 0.0)) + float(WeatherCatalog.get_overlay_def(old_overlay).get("exp_bonus", 0.0))
		var new_bonus := float(WeatherCatalog.get_primary_def(primary).get("exp_bonus", 0.0)) + float(WeatherCatalog.get_overlay_def(overlay).get("exp_bonus", 0.0))
		out["exp_mult"] = clampf(float(out.get("exp_mult", 1.0 + old_bonus)) - old_bonus + new_bonus, 1.0, 1.45)
	out["primary"] = primary
	out["overlay"] = overlay
	out["id"] = WeatherCatalog._compat_hazard_id(primary, overlay)
	out["name"] = WeatherCatalog.format_weather_title(primary, overlay)
	out["forecast_short"] = out["name"]
	out["desc"] = str(WeatherCatalog.get_primary_def(primary).get("desc", ""))
	out["fog_cols"] = 4 if overlay == "dense_fog" else (3 if overlay == "haze_fog" else 0)
	return out
