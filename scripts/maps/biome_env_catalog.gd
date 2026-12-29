extends RefCounted
class_name BiomeEnvCatalog

## 三大主题专属天气与节日静态配置表（零 Autoload 静态引用，兼容 --script 数据校验）

const BIOME_WEATHER_DEFS := {
	"silk_miasma": {
		"name": "悬丝毒瘴", "sky_sun_mult": 1.15, "darkness": [0.06, 0.16, 0.24],
		"temp_day": 18.0, "temp_night": 14.0, "tint": Color(0.26, 0.68, 0.38, 0.20),
		"dur": [24.0, 30.0], "exp_bonus": 0.18, "wind": 0.25,
		"icon": "res://assets/weather/icon_haze_fog.png",
		"desc": "垂落毒丝绑缚滞攻，火弹/灰烬穿格引爆75伤解缚；菌菇强、三叶草可吹散",
	},
	"bone_gale": {
		"name": "蚀骨阴风", "sky_sun_mult": 1.15, "darkness": [0.08, 0.20, 0.30],
		"temp_day": 12.0, "temp_night": 6.0, "tint": Color(0.20, 0.72, 0.50, 0.22),
		"dur": [24.0, 30.0], "exp_bonus": 0.20, "wind": 0.35,
		"icon": "res://assets/weather/icon_overcast.png",
		"desc": "最右直立株挡风承蚀(锁1HP)，地刺不挡风；菌菇/穿透强，非白骨甲脆",
	},
	"osmanthus_mist": {
		"name": "烟雨桂岚", "sky_sun_mult": 1.0, "darkness": [0.04, 0.12, 0.18],
		"temp_day": 20.0, "temp_night": 15.0, "tint": Color(0.95, 0.80, 0.34, 0.18),
		"dur": [24.0, 32.0], "exp_bonus": 0.14, "wind": 0.60,
		"icon": "res://assets/weather/icon_rain.png",
		"desc": "抛投/产阳/防御+14%且缓回，冰控延长；抑火呛烟、轻弹速-15%、园林身法闪避",
	},
}

const FESTIVAL_DEFS := {
	"silk_loom": {
		"id": "silk_loom", "name": "百蛛织夜", "full_name": "七夕乞巧·百蛛织夜",
		"icon": "🕸", "dur": 25.0, "accent": Color(0.84, 0.56, 1.0),
		"base_weathers": ["overcast", "clear"], "base_overlays": ["haze_fog", "none"],
		"desc": "双相邻水平金线：连心丝共享攻速缩冷，破丝盾封死僵尸换道",
	},
	"soul_lantern": {
		"id": "soul_lantern", "name": "盂兰焚灯", "full_name": "中元鬼节·盂兰焚灯",
		"icon": "🏮", "dur": 28.0, "accent": Color(0.38, 0.94, 0.98),
		"base_weathers": ["overcast", "clear"], "base_overlays": ["haze_fog", "none"],
		"desc": "亡者落魂火：滑过+15☀，路灯/火炬自动吸魂+20☀灵光，累计3/7/12钟响",
	},
	"firecracker_fest": {
		"id": "firecracker_fest", "name": "爆竹迎春", "full_name": "新春年节·爆竹迎春",
		"icon": "🧧", "dur": 30.0, "accent": Color(1.0, 0.42, 0.28),
		"base_weathers": ["clear", "overcast"], "winter_snow": true,
		"desc": "每8s右场爆竹预警震爆并掉限量红包(封顶40G)；火伤+25%/CD-18%，护伞免惊颤",
	},
}

const COUNTER_PREF := {
	"silk_miasma": ["torchwood", "jalapeno", "cherry_bomb", "blover", "fume_shroom", "gloom_shroom"],
	"silk_loom": ["melon_pult", "kernel_pult", "fume_shroom", "gloom_shroom", "starfruit"],
	"bone_gale": ["fume_shroom", "gloom_shroom", "tall_nut", "pumpkin", "torchwood", "sun_shroom"],
	"soul_lantern": ["plantern", "torchwood", "ice_shroom", "cherry_bomb", "jalapeno", "sun_shroom"],
	"osmanthus_mist": ["melon_pult", "winter_melon", "kernel_pult", "snow_pea", "fume_shroom", "umbrella_leaf"],
	"firecracker_fest": ["umbrella_leaf", "tall_nut", "torchwood", "jalapeno", "cherry_bomb", "sunflower"],
}

const COUNTER_LABELS := {
	"silk_miasma": "★ 焚瘴对策",
	"silk_loom": "★ 破丝对策",
	"bone_gale": "★ 抗煞对策",
	"soul_lantern": "★ 镇魂对策",
	"osmanthus_mist": "★ 桂岚对策",
	"firecracker_fest": "★ 迎春对策",
}

const PLANT_TAG_IDS := {
	"mushroom": ["puff_shroom", "sun_shroom", "fume_shroom", "gloom_shroom", "ice_shroom", "sea_shroom", "magnet_shroom"],
	"flame": ["torchwood", "jalapeno", "cherry_bomb", "explode_o_nut", "cob_cannon"],
	"frost": ["snow_pea", "ice_shroom", "winter_melon"],
	"lobbed": ["cabbage_pult", "kernel_pult", "melon_pult", "winter_melon", "cob_cannon"],
	"pierce": ["fume_shroom", "gloom_shroom", "starfruit", "spikeweed", "spikerock", "cattail"],
	"illuminator": ["plantern", "torchwood"],
	"hardy": ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "explode_o_nut", "umbrella_leaf", "flower_pot", "garlic", "squash"],
	"solar": ["sunflower", "marigold", "sun_shroom"],
}

const DEFENDER_IDS: Array[String] = ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "explode_o_nut"]
const GARDEN_AGILITY_IDS: Array[String] = ["garden_face_changer", "garden_stilt_walker", "garden_taiji", "garden_official"]


static func is_biome_weather(primary: String) -> bool:
	return BIOME_WEATHER_DEFS.has(primary)


static func get_weather_def(primary: String) -> Dictionary:
	return (BIOME_WEATHER_DEFS.get(primary, {}) as Dictionary)


static func get_festival_def(fid: String) -> Dictionary:
	return (FESTIVAL_DEFS.get(fid, {}) as Dictionary)


static func get_counter_plants(tag: String) -> Array:
	return COUNTER_PREF.get(tag, []) as Array


static func get_counter_label(tag: String) -> String:
	return str(COUNTER_LABELS.get(tag, ""))


static func plant_has_tag(pd_or_id: Variant, tag: String) -> bool:
	var pid := ""
	if pd_or_id is String:
		pid = pd_or_id as String
	elif pd_or_id is Resource:
		pid = str((pd_or_id as Resource).get("plant_id"))
		var tags_v: Variant = (pd_or_id as Resource).get("tags")
		if tags_v is Array and (tag in (tags_v as Array)):
			return true
	if pid == "":
		return false
	return pid in (PLANT_TAG_IDS.get(tag, []) as Array)


static func is_defender_plant(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var pd := plant.get("plant_data") as PlantData
	if pd == null:
		return false
	return (pd.plant_id in DEFENDER_IDS) or ("defender" in pd.tags)


static func is_ground_hugger(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var pd := plant.get("plant_data") as PlantData
	if pd == null:
		return false
	if pd.plant_id in ["spikeweed", "spikerock"]:
		return true
	if pd.plant_id == "potato_mine":
		return not bool(plant.get("is_armed"))
	return false


static func roll_node_biome_env(node: MapNode, rng: RandomNumberGenerator, season_idx: int = -1, is_travel: bool = false, travel_round: int = 0) -> void:
	if node == null or not node.is_combat_node() or rng == null:
		return
	var mod_id := str(node.wave_mod.get("id", ""))
	if mod_id in ["conveyor", "wallnut_bowling"]:
		return
	var preset := node.terrain_preset
	if not (preset in ["pansidong_cavern", "baiguling_ridge", "chinese_garden"]):
		return
	var is_high := node.node_type in [MapNode.NodeType.ELITE, MapNode.NodeType.BOSS]
	if not is_travel and node.act_index == 1 and node.col <= 4 and not is_high:
		return
	var fid := ""
	var wid := ""
	match preset:
		"pansidong_cavern":
			var f_ch := 0.35 if is_high else 0.25
			if rng.randf() < f_ch: fid = "silk_loom"
			elif rng.randf() < 0.40: wid = "silk_miasma"
		"baiguling_ridge":
			if rng.randf() < 0.30: fid = "soul_lantern"
			elif rng.randf() < 0.45: wid = "bone_gale"
		"chinese_garden":
			var force_fc := is_travel and travel_round > 0 and (travel_round % 3 == 0)
			var f_ch_g := 0.40 if (season_idx in [0, 3]) else 0.30
			if force_fc or rng.randf() < f_ch_g: fid = "firecracker_fest"
			elif season_idx != 3 and rng.randf() < 0.40: wid = "osmanthus_mist"
	if fid != "":
		_apply_festival_to_node(node, fid, season_idx, rng)
	elif wid != "":
		_apply_biome_weather_to_node(node, wid, season_idx)


static func _apply_festival_to_node(node: MapNode, fid: String, season_idx: int, rng: RandomNumberGenerator) -> void:
	var fdef := get_festival_def(fid)
	if fdef.is_empty():
		return
	var majors := WaveBatchSplitter.get_major_wave_indices(node.sub_waves)
	var flag_idx := 0 if majors.size() <= 1 else (0 if rng.randf() < 0.5 else 1)
	if fid == "silk_loom" and majors.size() >= 2:
		flag_idx = 1
	node.wave_mod["festival_id"] = fid
	node.wave_mod["festival_name"] = str(fdef["name"])
	node.wave_mod["festival_full_name"] = str(fdef["full_name"])
	node.wave_mod["festival_flag_idx"] = flag_idx
	node.wave_mod["festival_desc"] = str(fdef["desc"])
	node.wave_mod["festival_icon"] = str(fdef["icon"])
	var b_weathers: Array = (fdef.get("base_weathers", ["clear"]) as Array).duplicate()
	if bool(fdef.get("winter_snow", false)) and season_idx == 3:
		b_weathers.append("snow")
	var base_p := str(b_weathers[rng.randi() % b_weathers.size()])
	var b_ovs: Array = fdef.get("base_overlays", ["none"]) as Array
	var base_o := str(b_ovs[rng.randi() % b_ovs.size()]) if base_p != "snow" else "none"
	base_o = WeatherCatalog.resolve_overlay_for_primary(base_p, base_o, node.time_of_day)
	var pdef := WeatherCatalog.get_primary_def(base_p)
	var exp_b := float(pdef.get("exp_bonus", 0.0)) + float(WeatherCatalog.get_overlay_def(base_o).get("exp_bonus", 0.0))
	var title := WeatherCatalog.format_weather_title(base_p, base_o)
	node.env_hazard = {
		"id": WeatherCatalog._compat_hazard_id(base_p, base_o), "name": title,
		"primary": base_p, "overlay": base_o, "timeline": [{"primary": base_p, "overlay": base_o, "duration": 9999.0}],
		"forecast_short": title, "time_of_day": node.time_of_day, "is_cold": base_p == "snow",
		"season_index": season_idx, "temp_offset": SeasonWeatherHelper.get_temp_offset(season_idx),
		"intensity": 1.0, "fog_cols": 3 if base_o == "haze_fog" else 0,
		"exp_mult": clampf(1.0 + exp_b + (0.15 if node.time_of_day == "night" else 0.0), 1.0, 1.45),
		"desc": str(pdef.get("desc", "")),
	}


static func _apply_biome_weather_to_node(node: MapNode, wid: String, season_idx: int) -> void:
	var def := get_weather_def(wid)
	if def.is_empty():
		return
	var title := str(def.get("name", wid))
	var exp_b := float(def.get("exp_bonus", 0.0))
	var dur_arr: Array = def.get("dur", [24.0, 30.0]) as Array
	node.env_hazard = {
		"id": wid, "name": title, "primary": wid, "overlay": "none",
		"timeline": [{"primary": wid, "overlay": "none", "duration": float(dur_arr[1])}],
		"forecast_short": title, "time_of_day": node.time_of_day, "is_cold": false,
		"season_index": season_idx, "temp_offset": SeasonWeatherHelper.get_temp_offset(season_idx),
		"intensity": 1.0, "fog_cols": 0,
		"exp_mult": clampf(1.0 + exp_b + (0.15 if node.time_of_day == "night" else 0.0), 1.0, 1.45),
		"desc": str(def.get("desc", "")),
	}


static func get_node_counter_tag(node: MapNode) -> String:
	if node == null:
		return ""
	var fid := str(node.wave_mod.get("festival_id", ""))
	if FESTIVAL_DEFS.has(fid):
		return fid
	var pri := str(node.env_hazard.get("primary", node.env_hazard.get("id", "")))
	return pri if BIOME_WEATHER_DEFS.has(pri) else ""


static func get_tactical_tip(node: MapNode) -> String:
	if node == null:
		return ""
	var fid := str(node.wave_mod.get("festival_id", ""))
	if FESTIVAL_DEFS.has(fid):
		return "节日【%s】：%s" % [str(FESTIVAL_DEFS[fid]["name"]), str(FESTIVAL_DEFS[fid]["desc"])]
	var pri := str(node.env_hazard.get("primary", node.env_hazard.get("id", "")))
	if BIOME_WEATHER_DEFS.has(pri):
		return "气候【%s】：%s" % [str(BIOME_WEATHER_DEFS[pri]["name"]), str(BIOME_WEATHER_DEFS[pri]["desc"])]
	return ""


static func get_battle_gold_mult(wave_mod: Dictionary) -> float:
	return 1.15 if str(wave_mod.get("festival_id", "")) == "firecracker_fest" else 1.0
