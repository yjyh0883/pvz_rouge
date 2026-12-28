extends RefCounted
class_name RunTimeEncounter

const REINFORCEMENT: String = "clock_night_reinforcement"
const NIGHT_ZOMBIE: String = "night_sprinter"


static func begin_battle(gm: Node, rd: Node, blueprint: MapNode) -> MapNode:
	var mainline: bool = RunTimeService.uses_mainline_clock(rd)
	gm.set_meta(LastStandService.BATTLE_FLAG, mainline and LastStandService.is_active(rd))
	var node := at_arrival(rd, blueprint) if mainline else blueprint
	ZombieNaturalPool.sanitize_node(node)
	return node


static func at_arrival(rd: Node, blueprint: MapNode) -> MapNode:
	if blueprint == null or not blueprint.is_combat_node() or not RunTimeService.uses_mainline_clock(rd):
		return blueprint
	var node: = MapNode.new()
	node.node_type = blueprint.node_type
	node.node_id = blueprint.node_id
	node.node_name = blueprint.node_name
	node.description = blueprint.description
	node.row = blueprint.row
	node.col = blueprint.col
	node.act_index = blueprint.act_index
	node.wave_num = blueprint.wave_num
	node.sub_waves = blueprint.sub_waves
	node.terrain_preset = blueprint.terrain_preset
	node.wave_mod = blueprint.wave_mod.duplicate(true)
	node.reward_preview = blueprint.reward_preview
	node.wave_summary = blueprint.wave_summary
	node.risk_level = blueprint.risk_level
	node.time_of_day = time_of_arrival(rd)
	node.set_meta("clock_arrival", true)
	if node.terrain_preset == "pansidong_cavern" or RunModifierHelper.is_forced_night(rd):
		node.set_meta("clock_night_visual", true)
	var first_floor: bool = node.act_index == 1 and node.col == 1 and int(RunTimeService.get_state(rd).get("total_hours", 0)) == RunTimeService.START_HOUR
	node.env_hazard = WaterWeatherPolicy.sanitize(_retime_weather({} if first_floor else blueprint.env_hazard, node.time_of_day, node.act_index == 2), WaterWeatherPolicy.has_liquid_preset(node.terrain_preset) or WaterWeatherPolicy.has_water_plan(blueprint.env_hazard), node.time_of_day)
	if WaterMapDirector.has_water_spawn_plan(blueprint):
		node.spawn_entries.assign(blueprint.spawn_entries.duplicate(true)); node.zombie_preview.assign(blueprint.zombie_preview.duplicate(true))
	else: _patch_night_roster(node, blueprint)
	ZombieNaturalPool.sanitize_node(node)
	node.tactical_tip = MapEncounterTextHelper.build_tactical_tip(node)
	return node


static func time_of_arrival(rd: Node) -> String:
	return RunTimeService.resolve_time_of_day(int(RunTimeService.get_state(rd).get("total_hours", RunTimeService.START_HOUR)))


static func _retime_weather(source: Dictionary, tod: String, cold: bool) -> Dictionary:
	var weather: Dictionary = WeatherCatalog.normalize_hazard(source, tod, cold)
	var timeline: Array = weather["timeline"]
	var previous: String = ""
	for phase: Dictionary in timeline:
		var primary: String = str(phase.get("primary", "clear"))
		if primary == "heatwave" and tod != "day":
			primary = "overcast"
		if previous != "" and not WeatherCatalog.can_transition(previous, primary, bool(weather.get("is_cold", cold)), tod):
			primary = previous
		phase["primary"] = primary
		phase["overlay"] = WeatherCatalog.resolve_overlay_for_primary(primary, str(phase.get("overlay", "none")), tod)
		previous = primary
	var first: Dictionary = timeline[0]
	var current: String = first["primary"]
	var overlay: String = first["overlay"]
	weather["time_of_day"] = tod
	weather["primary"] = current
	weather["overlay"] = overlay
	weather["id"] = WeatherCatalog._compat_hazard_id(current, overlay)
	weather["forecast_short"] = WeatherCatalog.format_weather_title(current, overlay)
	weather["name"] = weather["forecast_short"]
	weather["fog_cols"] = 4 if overlay == "dense_fog" else (3 if overlay == "haze_fog" else 0)
	var primary_def: Dictionary = WeatherCatalog.get_primary_def(current)
	weather["desc"] = FloodWeatherService.describe_plan(weather) if weather.has("flood_plan") else primary_def.get("desc", "")
	weather["exp_mult"] = 1.0 + clampf(float(primary_def.get("exp_bonus", 0.0)) + float(WeatherCatalog.get_overlay_def(overlay).get("exp_bonus", 0.0)), 0.0, 0.35)
	return weather


static func _patch_night_roster(node: MapNode, blueprint: MapNode) -> void :
	var marked: bool = false
	var night_count: int = 0
	for entry: Dictionary in blueprint.spawn_entries:
		if bool(entry.get(REINFORCEMENT, false)):
			marked = true
			continue
		node.spawn_entries.append(entry.duplicate(true))
		if entry.get("id") == NIGHT_ZOMBIE:
			night_count += 1

	var legacy_night_patch: bool = not marked and blueprint.time_of_day == "night" and night_count > 0
	if node.time_of_day == "night" and (node.act_index >= 2 or node.col >= 3) and not legacy_night_patch and not blueprint.spawn_entries.is_empty():
		node.spawn_entries.append({"id": NIGHT_ZOMBIE, "golden": false, REINFORCEMENT: true})
		night_count += 1
	for entry: Dictionary in blueprint.zombie_preview:
		if entry.get("id") != NIGHT_ZOMBIE:
			node.zombie_preview.append(entry.duplicate(true))
		elif night_count > 0:
			var patched: Dictionary = entry.duplicate(true)
			patched["count"] = night_count
			node.zombie_preview.append(patched)
			night_count = 0
	if night_count > 0:
		node.zombie_preview.append({"id": NIGHT_ZOMBIE, "name": "暗夜疾行僵尸", "count": night_count, "trait_tag": "夜行"})
