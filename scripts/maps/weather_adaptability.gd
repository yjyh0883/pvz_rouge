extends RefCounted
class_name WeatherAdaptability



const PLANT_ECO_GROUPS: = {
	"snow_pea": ["frost", "straight_shooter"], 
	"ice_shroom": ["frost", "mushroom", "bomber"], 
	"torchwood": ["flame", "heat_source", "light_source"], 
	"jalapeno": ["flame", "bomber"], 
	"cherry_bomb": ["flame", "bomber"], 
	"puff_shroom": ["mushroom", "fog_pierce"], 
	"fume_shroom": ["mushroom", "fog_pierce"], 
	"sun_shroom": ["mushroom", "light_source"], 
	"sunflower": ["solar", "light_source"], 
	"peashooter": ["herb", "straight_shooter"], 
	"repeater": ["herb", "straight_shooter"], 
	"threepeater": ["herb", "straight_shooter"], 
	"starfruit": ["herb", "fog_pierce"], 
	"wallnut": ["hardy", "herb"], 
	"tall_nut": ["hardy", "herb"], "explode_o_nut": ["flame", "bomber", "hardy"], "giant_wallnut": ["hardy", "herb"], 
	"potato_mine": ["hardy", "underground", "fog_pierce"], 
	"spikeweed": ["hardy", "underground", "fog_pierce"], 
	"chomper": ["herb", "fog_pierce"], 
	"imitater": ["hardy", "fog_pierce"], 
	"lily_pad": ["aquatic", "carrier"], 
	"flower_pot": ["carrier", "hardy"], 
	"cattail": ["aquatic", "herb", "fog_pierce"], 
	"sea_shroom": ["aquatic", "mushroom", "fog_pierce"], 
	"plantern": ["hardy", "light_source", "fog_pierce"], 
	"umbrella_leaf": ["hardy", "herb"], 
	"magnet_shroom": ["mushroom", "hardy"], 
	"blover": ["bomber", "fog_pierce"], 
	"pumpkin": ["hardy", "herb"], "squash": ["hardy", "fog_pierce"], 
	"kernel_pult": ["herb", "fog_pierce"], "melon_pult": ["herb"], 
	"winter_melon": ["frost"], "gloom_shroom": ["mushroom", "fog_pierce"], 
	"garlic": ["hardy", "herb"], "marigold": ["solar", "herb"], 
}


static func _get_env(node: Node) -> Node:
	if node != null and node.is_inside_tree():
		return node.get_tree().get_first_node_in_group("environment_controller")
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.get_first_node_in_group("environment_controller") if loop else null


static func get_groups(plant_id: String, pd: PlantData = null) -> Array:
	var gs: Array = (PLANT_ECO_GROUPS.get(plant_id, ["herb"]) as Array).duplicate()
	if pd != null and ("aquatic" in pd.tags) and not ("aquatic" in gs):
		gs.append("aquatic")
	return gs


static func get_weather_snapshot(node: Node = null) -> Dictionary:
	var env: = _get_env(node)
	if env != null and env.has_method("get_weather_state"):
		return env.call("get_weather_state") as Dictionary
	return {"primary": "clear", "overlay": "none", "time_of_day": "day", "wind": 0.0}


static func get_cell_eco_for_plant(plant: Node, env: Node) -> Dictionary:
	if plant == null or env == null or not env.has_method("get_cell_eco"):
		return {"puddle_level": 0, "temp_zone": SoilEcologyService.TempZone.COMFORT, "warmed": false}
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	return env.call("get_cell_eco", gp.y, gp.x) as Dictionary


static func get_plant_stat_mult(plant: Node, stat: String) -> float:
	if plant == null: return 1.0
	var pd: = plant.get("plant_data") as PlantData
	var env: = _get_env(plant)
	if pd == null: return 1.0
	if stat == "max_health": return WeatherTrinketHelper.get_plant_hp_mult(pd) * (1.25 if int(plant.get("cell_terrain")) == TerrainRule.TerrainType.LAVA_TILE and ElementStatusHelper.has_cool_aura(plant) and str(plant.get("carrier_id")) != "flower_pot" else 1.0)
	if env == null: return 1.0
	var gs: = get_groups(pd.plant_id, pd); var ws: = get_weather_snapshot(plant)
	var primary: = str(ws.get("primary", "clear")); var overlay: = str(ws.get("overlay", "none")); var tod: = str(ws.get("time_of_day", "day"))
	var eco: = get_cell_eco_for_plant(plant, env)
	var plv: = int(eco.get("puddle_level", 0)); var tzone: = int(eco.get("temp_zone", SoilEcologyService.TempZone.COMFORT)); var warmed: = bool(eco.get("warmed", false))
	var cid: = str(plant.get("carrier_id"))
	var eff_plv: = 0 if (cid == "lily_pad" or (cid == "flower_pot" and plv <= 1)) else plv
	var is_aquatic: = "aquatic" in gs; var is_frost: = "frost" in gs; var is_mush: = "mushroom" in gs; var is_flame: = "flame" in gs

	if stat in ["attack_damage", "explosion_damage"]:
		var dmg_m: = 1.0
		if is_frost: dmg_m *= (1.25 if (primary == "blizzard" or tzone == SoilEcologyService.TempZone.EXTREME_COLD) else (1.15 if (primary == "snow" or tzone == SoilEcologyService.TempZone.CHILLY) else 1.0))
		if is_mush and tod == "night": dmg_m *= 1.15
		if is_flame and primary == "heatwave": dmg_m *= 1.1
		return dmg_m * WeatherTrinketHelper.get_plant_dmg_mult(gs, tzone) * RowWarmthHelper.get_warmth_stat_mult(plant, stat, env, primary) * BiomeEnvCombatHooks.get_plant_stat_mult(plant, stat)

	if stat == "attack_cooldown":
		var spd: = 1.0
		if is_frost: spd *= (1.12 if (primary == "blizzard" or tzone == SoilEcologyService.TempZone.EXTREME_COLD) else (1.08 if (primary == "snow" or tzone == SoilEcologyService.TempZone.CHILLY) else 1.0))
		elif warmed:
			if primary == "blizzard": spd *= 1.08
		elif not ("hardy" in gs):
			if tzone == SoilEcologyService.TempZone.EXTREME_COLD: spd *= EnvAdaptItemEffects.adjust_cold_speed_mult(plant, 0.8)
			elif tzone == SoilEcologyService.TempZone.CHILLY: spd *= EnvAdaptItemEffects.adjust_cold_speed_mult(plant, 0.9)
		elif pd.plant_id == "spikeweed" and tzone == SoilEcologyService.TempZone.EXTREME_COLD: spd *= 0.9
		if is_mush:
			if tod == "night": spd *= 1.12
			elif primary in ["overcast", "rain", "flood_rain"] or overlay in ["haze_fog", "dense_fog"]: spd *= 1.08
			elif tod == "day" and primary in ["clear", "heatwave"] and overlay == "none": spd *= 0.9
		if eff_plv >= 1 and not is_aquatic and not is_mush: spd *= EnvAdaptItemEffects.adjust_penalty_mult(plant, 0.75 if eff_plv >= 2 else 0.88, "puddle")
		elif plv >= 1 and is_aquatic: spd *= (1.2 if plv >= 2 else 1.1)
		elif pd.plant_id == "cattail":
			if int(plant.get("cell_terrain")) == TerrainRule.TerrainType.WATER: spd *= 1.2
			else: spd *= (0.8 if primary == "heatwave" else 0.85)
		if tzone >= SoilEcologyService.TempZone.HOT and not (cid in ["flower_pot", "lily_pad"]) and not is_flame and not ("solar" in gs) and not ("hardy" in gs): spd *= EnvAdaptItemEffects.adjust_penalty_mult(plant, 0.88, "heat")
		spd *= WeatherTrinketHelper.get_puddle_speed_mult(gs, env)
		return clampf((1.0 / maxf(0.45, spd)) * RowWarmthHelper.get_warmth_stat_mult(plant, stat, env, primary) * (ElementStatusHelper.COOL_INTERVAL_MULT if ElementStatusHelper.has_cool_aura(plant) else 1.0) * EarlyBossCombat.interval_mult(plant) * BiomeEnvCombatHooks.get_plant_stat_mult(plant, stat), 0.5, 2.2)

	if stat == "sun_production":
		var prod: = EcoAuraHelper.get_plantern_sun_mult(plant)
		if pd.plant_id in ["sunflower", "marigold"]:
			if primary == "heatwave": prod *= 1.2
			elif tzone == SoilEcologyService.TempZone.EXTREME_COLD: prod *= EnvAdaptItemEffects.adjust_penalty_mult(plant, 0.9, "cold")
			if eff_plv >= 2: prod *= EnvAdaptItemEffects.adjust_penalty_mult(plant, 0.7, "puddle")
		elif pd.plant_id == "sun_shroom":
			if tod == "night": prod *= 1.15
			if tzone == SoilEcologyService.TempZone.EXTREME_COLD: prod *= EnvAdaptItemEffects.adjust_penalty_mult(plant, 0.88, "cold")
		return prod * BiomeEnvCombatHooks.get_plant_stat_mult(plant, stat)
	return 1.0


static func get_sun_interval_mult(plant: Node) -> float:
	if plant == null:
		return 1.0
	var pd: = plant.get("plant_data") as PlantData
	if pd == null:
		return 1.0
	var ws: = get_weather_snapshot(plant)
	var env: = _get_env(plant)
	var primary: = str(ws.get("primary", "clear"))
	var tod: = str(ws.get("time_of_day", "day"))
	var eco: = get_cell_eco_for_plant(plant, env)
	var tzone: = int(eco.get("temp_zone", SoilEcologyService.TempZone.COMFORT))
	var plv: = int(eco.get("puddle_level", 0))
	var cid: = str(plant.get("carrier_id"))
	var eff_plv: = 0 if (cid == "lily_pad" or (cid == "flower_pot" and plv <= 1)) else plv
	var m: = EcoAuraHelper.get_plantern_sun_interval_mult(plant)
	if pd.plant_id in ["sunflower", "marigold"]:
		if primary == "heatwave": m *= 0.85
		elif primary == "clear" and tod == "day": m *= 0.88
		elif primary == "overcast": m *= 1.12
		elif primary in ["rain", "flood_rain", "thunderstorm", "hail"]: m *= 1.22
		if tod == "night": m *= 1.15
		if tzone == SoilEcologyService.TempZone.EXTREME_COLD: m *= EnvAdaptItemEffects.adjust_interval_penalty(plant, 1.22, "cold")
		elif tzone == SoilEcologyService.TempZone.CHILLY: m *= EnvAdaptItemEffects.adjust_interval_penalty(plant, 1.12, "cold")
		if int(plant.get("cell_terrain")) == TerrainRule.TerrainType.SUN_TILE and m > 1.0:
			m = lerpf(1.0, m, 0.5)
	elif pd.plant_id == "sun_shroom":
		if tod == "night": m *= 0.9
		elif primary in ["overcast", "rain", "flood_rain"]: m *= 0.95
		if tzone == SoilEcologyService.TempZone.EXTREME_COLD: m *= EnvAdaptItemEffects.adjust_interval_penalty(plant, 1.15, "cold")
	if eff_plv >= 1:
		m *= EnvAdaptItemEffects.adjust_interval_penalty(plant, 1.25 if eff_plv >= 2 else 1.12, "puddle")
	return clampf(m * BiomeEnvCombatHooks.get_sun_interval_mult(plant), 0.65, 1.8)


static func get_grow_speed_mult(plant: Node) -> float:
	if plant == null:
		return 1.0
	var ws: = get_weather_snapshot(plant)
	var primary: = str(ws.get("primary", "clear"))
	var overlay: = str(ws.get("overlay", "none"))
	var tod: = str(ws.get("time_of_day", "day"))
	var env: = _get_env(plant)
	var eco: = get_cell_eco_for_plant(plant, env)
	var tzone: = int(eco.get("temp_zone", SoilEcologyService.TempZone.COMFORT))
	var m: = 1.0
	if tod == "night":
		m *= 1.43
	elif primary in ["overcast", "rain", "flood_rain"] or overlay in ["haze_fog", "dense_fog"]:
		m *= 1.18
	elif tod == "day" and primary in ["clear", "heatwave"] and overlay == "none":
		m *= 0.87
	if tzone == SoilEcologyService.TempZone.EXTREME_COLD:
		m *= 0.8
	return m * BiomeEnvCombatHooks.get_grow_speed_mult(plant)


static func get_range_mult(plant: Node) -> float:
	if plant == null:
		return 1.0
	var pd: = plant.get("plant_data") as PlantData
	if pd == null:
		return 1.0
	var ws: = get_weather_snapshot(plant)
	var m: = 1.0
	if str(ws.get("time_of_day", "day")) == "night" and pd.plant_id in ["puff_shroom", "fume_shroom"]:
		m *= 1.1
	if float(ws.get("wind", 0.0)) >= 0.45 and pd.plant_id == "puff_shroom":
		m *= 0.84
	return m


static func get_slow_dur_mult(plant: Node) -> float:
	var primary: = str(get_weather_snapshot(plant).get("primary", "clear")); var tzone: = int(get_cell_eco_for_plant(plant, _get_env(plant)).get("temp_zone", SoilEcologyService.TempZone.COMFORT))
	var base: = 1.35 if (primary == "blizzard" or tzone == SoilEcologyService.TempZone.EXTREME_COLD) else (1.2 if (primary == "snow" or tzone == SoilEcologyService.TempZone.CHILLY) else 1.0)
	return base * WeatherTrinketHelper.get_frost_cc_dur_mult(primary) * BiomeEnvCombatHooks.get_slow_dur_mult(plant)


static func get_torch_fire_mult(plant: Node) -> float:
	var ws: = get_weather_snapshot(plant)
	var primary: = str(ws.get("primary", "clear"))
	var plv: = int(get_cell_eco_for_plant(plant, _get_env(plant)).get("puddle_level", 0))
	if plv >= 2 and not WeatherTrinketHelper.is_torch_waterproof(): return 0.6
	if primary in ["rain", "flood_rain", "thunderstorm"]: return 0.88 * BiomeEnvCombatHooks.get_torch_fire_mult(plant)
	return 1.0 * BiomeEnvCombatHooks.get_torch_fire_mult(plant)


static func get_card_cooldown_mult(pd: PlantData) -> float:
	if pd == null: return 1.0
	var ws: = get_weather_snapshot(null); var p: = str(ws.get("primary", "clear"))
	var m: = 0.85 if (pd.plant_id == "ice_shroom" and p == "blizzard") else (1.15 if (pd.plant_id == "potato_mine" and p == "blizzard") else 1.0)
	return m * WeatherTrinketHelper.get_card_cooldown_mult(pd, ws) * BiomeEnvCombatHooks.get_card_cooldown_mult(pd)


static func can_plant_detect_zombie(plant: Node, zombie: Node2D, env_ctrl: Node) -> bool:
	if plant == null or zombie == null:
		return true
	var z_st: Variant = zombie.get("trait_state")
	if z_st is Dictionary:
		var st: = z_st as Dictionary
		var pd_chk: = plant.get("plant_data") as PlantData
		var pid_chk: = pd_chk.plant_id if pd_chk != null else ""
		if str(st.get("digger_phase", "")) == "tunnel" and not (pid_chk in ["potato_mine", "spikeweed", "magnet_shroom", "cherry_bomb", "jalapeno", "ice_shroom"]):
			return false
		if bool(st.get("flying", false)) and not (pid_chk in ["cattail", "blover", "starfruit", "cherry_bomb", "jalapeno", "ice_shroom"]):
			return false
	if env_ctrl == null or not env_ctrl.has_method("has_active_fog") or not bool(env_ctrl.call("has_active_fog")):
		return true
	var pd: = plant.get("plant_data") as PlantData
	if pd == null:
		return true
	var gs: = get_groups(pd.plant_id, pd)
	if "fog_pierce" in gs:
		return true
	if env_ctrl.has_method("get_fog_visibility_at"):
		var vis: = float(env_ctrl.call("get_fog_visibility_at", zombie.position))
		if vis >= 0.25:
			return true
		var p2d: = plant as Node2D
		var reach: = 290.0 if str(plant.get("carrier_id")) == "flower_pot" else 230.0
		return p2d != null and (zombie.position.x - p2d.position.x) <= reach
	return true


static func evaluate_plant_eco(plant: Node, primary: String, _overlay: String, time_of_day: String, cell_eco: Dictionary, dt: float) -> Dictionary:
	var pd: = plant.get("plant_data") as PlantData
	if pd == null or pd.plant_type == "bomber":
		return {"status": "", "dps_ratio": 0.0, "heal_ratio": 0.0, "submerged": false}
	var pid: = pd.plant_id
	var gs: = get_groups(pid, pd)
	var cid: = str(plant.get("carrier_id"))
	var plv: = int(cell_eco.get("puddle_level", 0))
	var eff_plv: = 0 if (cid == "lily_pad" or (cid == "flower_pot" and plv <= 1)) else plv
	var tzone: = int(cell_eco.get("temp_zone", SoilEcologyService.TempZone.COMFORT))
	var warmed: = bool(cell_eco.get("warmed", false))
	var is_aquatic: = "aquatic" in gs
	var is_frost: = "frost" in gs
	var is_mush: = "mushroom" in gs
	var is_flame: = "flame" in gs
	var is_solar: = "solar" in gs
	var on_sun_tile: = int(plant.get("cell_terrain")) == TerrainRule.TerrainType.SUN_TILE

	var fl_soak: = FrozenLakeService.evaluate_water_soak(plant, gs, cid)
	if not fl_soak.is_empty(): return fl_soak
	if eff_plv >= 2 and ("underground" in gs):
		return {"status": "submerged", "dps_ratio": 0.0, "dmg_kind": "water", "heal_ratio": 0.0, "submerged": true}
	if eff_plv >= 2 and not is_aquatic and not ("carrier" in gs):
		var rot_dps: = (0.07 if is_flame else (0.0175 if is_mush else 0.035)) * WeatherTrinketHelper.get_waterlog_dps_mult()
		return {"status": "waterlogged", "dps_ratio": rot_dps, "dmg_kind": "water", "heal_ratio": 0.0, "submerged": false}

	if tzone >= SoilEcologyService.TempZone.HOT and not (cid in ["flower_pot", "lily_pad"]) and pid != "flower_pot" and not is_flame and not is_solar and not on_sun_tile:
		var burn_dps: = 0.04 if tzone == SoilEcologyService.TempZone.SCORCHING else 0.025
		if is_mush:
			burn_dps *= 1.5
		return {"status": "scorched", "dps_ratio": EnvAdaptItemEffects.adjust_scorch_dps(plant, burn_dps, dt), "dmg_kind": "heat", "heal_ratio": 0.0, "submerged": false}

	var cold_exp: = float(plant.get("eco_cold_exposure")) if plant.get("eco_cold_exposure") != null else 0.0
	if tzone == SoilEcologyService.TempZone.EXTREME_COLD and not is_frost and not warmed:
		cold_exp += dt
		plant.set("eco_cold_exposure", cold_exp)
		var frost_dps: = 0.02 if (cold_exp >= EnvAdaptItemEffects.get_frostbite_delay(plant) and not ("hardy" in gs)) else 0.0
		return {"status": "chilled", "dps_ratio": frost_dps, "dmg_kind": "cold", "heal_ratio": 0.0, "submerged": false}
	elif cold_exp > 0.0:
		plant.set("eco_cold_exposure", maxf(0.0, cold_exp - dt * 2.0))

	var sh_heal: = WeatherTrinketHelper.get_shallow_puddle_heal_ratio(plv)
	if primary in ["rain", "flood_rain"] and eff_plv == 0 and ("herb" in gs):
		return {"status": "nourished", "dps_ratio": 0.0, "dmg_kind": "", "heal_ratio": 0.015 + sh_heal, "submerged": false}
	if eff_plv == 1 and not is_aquatic and not is_mush and not ("carrier" in gs):
		return {"status": "wet_mild", "dps_ratio": 0.0, "dmg_kind": "", "heal_ratio": sh_heal, "submerged": false}
	var on_water_ok: = int(plant.get("cell_terrain")) == TerrainRule.TerrainType.WATER or plv >= 1
	if (is_frost and tzone <= SoilEcologyService.TempZone.CHILLY) or (is_mush and time_of_day == "night") or (warmed and primary in ["snow", "blizzard"]) or (is_solar and primary in ["clear", "heatwave"]) or (is_aquatic and on_water_ok):
		return {"status": "buffed", "dps_ratio": 0.0, "dmg_kind": "", "heal_ratio": sh_heal, "submerged": false}
	return {"status": "", "dps_ratio": 0.0, "dmg_kind": "", "heal_ratio": sh_heal, "submerged": false}
