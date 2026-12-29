extends RefCounted
class_name WeatherTrinketHelper

## 八件天气/生态主题饰品的统一规则与实时计算助手（无 Autoload / 无循环类引用）

const WATER_TERRAIN := 1
const TEMP_ZONE_HOT := 3
const WEATHER_TRINKET_IDS := [
	"tidal_moss_stone", "mist_lantern_charm", "helios_mirror", "storm_copper_bell",
	"tailwind_vane", "frost_thermos", "barometer_dial", "terrarium_orb",
]
const ECO_AURA_PLANTS := ["lily_pad", "flower_pot", "plantern", "umbrella_leaf", "torchwood", "magnet_shroom"]
const COUNTER_ITEMS := {
	"fog": ["mist_lantern_charm", "barometer_dial"],
	"rain": ["tidal_moss_stone", "storm_copper_bell", "tailwind_vane", "storm_canopy"],
	"thunder": ["storm_copper_bell", "barometer_dial", "terrarium_orb", "storm_canopy"],
	"hail": ["frost_thermos", "tailwind_vane", "storm_canopy"],
	"heat": ["helios_mirror", "terrarium_orb", "storm_canopy", "seasonal_graft_needle"],
	"ice": ["frost_thermos", "barometer_dial", "storm_canopy", "seasonal_graft_needle"],
	"night": ["mist_lantern_charm", "tidal_moss_stone"],
	"pool": ["folding_planter", "root_brace_belt", "seasonal_graft_needle"],
	"roof": ["folding_planter", "root_brace_belt", "seasonal_graft_needle"],
}

static var wave_fog_gold: int = 0
static var wave_storm_sun: int = 0
static var barometer_surge_timer: float = 0.0


static func _tree() -> SceneTree:
	var ml := Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var t := _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func _env(node: Node = null) -> Node:
	if node != null and node.is_inside_tree():
		return node.get_tree().get_first_node_in_group("environment_controller")
	var t := _tree()
	return t.get_first_node_in_group("environment_controller") if t else null


static func _grid(node: Node = null) -> Node:
	if node != null and node.is_inside_tree():
		return node.get_tree().get_first_node_in_group("grid_manager")
	var t := _tree()
	return t.get_first_node_in_group("grid_manager") if t else null


static func is_weather_trinket(item_id: String) -> bool:
	return item_id in WEATHER_TRINKET_IDS


static func get_counter_item_ids(tag: String) -> Array:
	return COUNTER_ITEMS.get(tag, []) as Array


static func has_item(item_id: String, run_data: Node = null) -> bool:
	var rd := _rd(run_data)
	if rd == null:
		return false
	var items: Variant = rd.get("owned_items")
	return items is Array and item_id in (items as Array)


static func reset_wave_state() -> void:
	wave_fog_gold = 0
	wave_storm_sun = 0
	barometer_surge_timer = 0.0


static func tick(delta: float) -> void:
	if barometer_surge_timer > 0.0:
		barometer_surge_timer = maxf(0.0, barometer_surge_timer - delta)


static func trigger_barometer_surge(duration: float = 8.0) -> void:
	barometer_surge_timer = maxf(barometer_surge_timer, duration)


static func get_waterlog_dps_mult() -> float:
	return 0.5 if has_item("tidal_moss_stone") else 1.0


static func get_shallow_puddle_heal_ratio(puddle_level: int) -> float:
	return 0.01 if (puddle_level == 1 and has_item("tidal_moss_stone")) else 0.0


static func get_puddle_speed_mult(groups: Array, env: Node) -> float:
	if not has_item("tidal_moss_stone") or not ("aquatic" in groups or "mushroom" in groups):
		return 1.0
	if env == null or not env.has_method("get_puddle_count"):
		return 1.0
	var cnt := mini(5, maxi(0, int(env.call("get_puddle_count"))))
	return 1.0 + float(cnt) * 0.03


static func get_light_radius_mult() -> float:
	return 1.22 if has_item("mist_lantern_charm") else 1.0


static func get_target_crit_bonus(zombie: Node) -> float:
	if not has_item("mist_lantern_charm") or not (zombie is Node2D):
		return 0.0
	var env := _env(zombie)
	if env == null or not env.has_method("get_weather_state"):
		return 0.0
	var ws := env.call("get_weather_state") as Dictionary
	if str(ws.get("overlay", "none")) == "none" and str(ws.get("time_of_day", "day")) != "night":
		return 0.0
	var vis := float(env.call("get_fog_visibility_at", (zombie as Node2D).position)) if env.has_method("get_fog_visibility_at") else 1.0
	return 0.10 if vis >= 0.45 else 0.0


static func claim_fog_kill_gold(zombie: Node, run_data: Node = null) -> int:
	if zombie == null or BossControlService.is_non_farm_summon(zombie) or not has_item("mist_lantern_charm", run_data) or not bool(zombie.get_meta("was_in_fog", false)):
		return 0
	if wave_fog_gold >= 16:
		return 0
	var gain := mini(2, 16 - wave_fog_gold)
	wave_fog_gold += gain
	var rd := _rd(run_data)
	if rd != null and rd.has_method("add_gold"):
		rd.call("add_gold", gain)
	return gain


static func get_plant_dmg_mult(groups: Array, temp_zone: int) -> float:
	if not has_item("helios_mirror") or temp_zone < TEMP_ZONE_HOT:
		return 1.0
	return 1.18 if ("flame" in groups) else 1.12


static func get_card_cooldown_mult(pd: Resource, ws: Dictionary) -> float:
	if pd == null or not has_item("helios_mirror"):
		return 1.0
	var tags_v: Variant = pd.get("tags")
	if not (tags_v is Array) or not ("bomber" in (tags_v as Array)):
		return 1.0
	return 0.90 if float(ws.get("ambient_temp", 22.0)) >= 30.0 else 1.0


static func roll_helios_extra_sun(plant: Node, forced_roll: float = -1.0) -> bool:
	if not has_item("helios_mirror"):
		return false
	var env := _env(plant)
	if env == null or not env.has_method("get_weather_state"):
		return false
	var ws := env.call("get_weather_state") as Dictionary
	if float(ws.get("ambient_temp", 22.0)) < 30.0:
		return false
	var r := forced_roll if forced_roll >= 0.0 else randf()
	return r < 0.20


static func get_zombie_vuln_mult(zombie: Node) -> float:
	var mult := DlcItemEffects.get_anchor_vuln_mult(zombie)
	if not has_item("storm_copper_bell") or not (zombie is Node2D):
		return mult
	var env := _env(zombie)
	var grid := _grid(zombie)
	if env == null or grid == null or not env.has_method("get_weather_state"):
		return mult
	var ws := env.call("get_weather_state") as Dictionary
	if not (str(ws.get("primary", "clear")) in ["rain", "thunderstorm", "flood_rain"]):
		return mult
	if not grid.has_method("world_to_grid") or not grid.has_method("get_terrain_at"):
		return mult
	var gp: Vector2i = grid.call("world_to_grid", (zombie as Node2D).position) as Vector2i
	if int(grid.call("get_terrain_at", gp.y, gp.x)) == WATER_TERRAIN:
		return mult * 1.12
	if env.has_method("get_cell_eco"):
		var eco := env.call("get_cell_eco", gp.y, gp.x) as Dictionary
		if int(eco.get("puddle_level", 0)) >= 1:
			return mult * 1.12
	return mult


static func consume_storm_bell_sun(amount: int = 15) -> int:
	if not has_item("storm_copper_bell") or wave_storm_sun >= 90:
		return 0
	var gain := mini(amount, 90 - wave_storm_sun)
	wave_storm_sun += gain
	return gain


static func get_projectile_wind_dmg_mult(node: Node) -> float:
	if not has_item("tailwind_vane"):
		return 1.0
	var env := _env(node)
	if env == null or not env.has_method("get_weather_state"):
		return 1.0
	var ws := env.call("get_weather_state") as Dictionary
	return 1.08 if float(ws.get("wind", 0.0)) >= 0.45 else 1.0


static func get_tailwind_extra_duration() -> float:
	return 3.0 if has_item("tailwind_vane") else 0.0


static func get_tailwind_extra_shot_chance(run_data: Node = null) -> float:
	if not has_item("tailwind_vane", run_data):
		return 0.0
	var env := _env(null)
	return 0.10 if (env != null and float(env.get("tailwind_timer")) > 0.0) else 0.0


static func adjust_cold_speed_mult(raw_mult: float) -> float:
	return lerpf(1.0, raw_mult, 0.5) if has_item("frost_thermos") else raw_mult


static func get_frostbite_delay() -> float:
	return 20.0 if has_item("frost_thermos") else 12.0


static func get_frost_cc_dur_mult(primary: String) -> float:
	return 1.15 if (has_item("frost_thermos") and primary in ["snow", "blizzard", "hail"]) else 1.0


static func get_hazard_exp_mult_bonus(env_hazard: Dictionary, run_data: Node = null) -> float:
	if not has_item("barometer_dial", run_data):
		return 0.0
	var base_m := float(env_hazard.get("exp_mult", env_hazard.get("brain_mult", 1.0)))
	var p := str(env_hazard.get("primary", env_hazard.get("id", "clear")))
	var o := str(env_hazard.get("overlay", "none"))
	return 0.10 if (base_m > 1.001 or (p != "" and p != "clear") or (o != "" and o != "none")) else 0.0


static func get_plant_hp_mult(pd: Resource) -> float:
	if pd == null or not has_item("terrarium_orb"):
		return 1.0
	return 1.25 if (str(pd.get("plant_id")) in ECO_AURA_PLANTS) else 1.0


static func get_umbrella_extra_cooling() -> float:
	return 3.0 if has_item("terrarium_orb") else 0.0


static func is_torch_waterproof() -> bool:
	return has_item("terrarium_orb")


static func get_magnet_rod_extra_range() -> float:
	return 80.0 if has_item("terrarium_orb") else 0.0


static func count_buffed_eco_species(grid: Node = null) -> int:
	var g := grid if grid != null else _grid()
	if g == null or not g.has_method("get_all_plants"):
		return 0
	var seen: Dictionary = {}
	for pv in (g.call("get_all_plants") as Array):
		var p := pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		if str(p.get("eco_status")) != "buffed":
			continue
		var pd := p.get("plant_data") as Resource
		if pd != null:
			var pid := str(pd.get("plant_id"))
			if pid != "":
				seen[pid] = true
	return mini(5, seen.size())


static func get_live_stat_bonuses(run_data: Node = null) -> Dictionary:
	var dmg := 0.0
	var spd := 0.0
	if has_item("barometer_dial", run_data) and barometer_surge_timer > 0.0:
		spd += 0.15
	if has_item("terrarium_orb", run_data):
		var sp := count_buffed_eco_species()
		dmg += float(sp) * 0.03
		spd += float(sp) * 0.02
	return {"damage_pct": dmg, "attack_speed_pct": spd}
