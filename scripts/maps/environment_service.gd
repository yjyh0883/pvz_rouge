extends RefCounted
class_name EnvironmentService

## 地图环境机制调度器（兼容新老气象模板，支持动态演进与 DLC 主题权重，严守 <=160 行无 Autoload）

const HAZARDS := {
	"clear": {
		"id": "clear", "name": "晴朗草坪", "tier": 0, "intensity": 0.0,
		"fog_cols": 0, "brain_mult": 1.0,
		"desc": "视野清晰，阳光充足，稳步发育。",
	},
	"overcast": {
		"id": "overcast", "name": "阴云蔽日", "tier": 1, "intensity": 0.85,
		"fog_cols": 0, "exp_mult": 1.05,
		"desc": "阴云汇聚，天降阳光减慢 +20%，系降水与雷暴过渡期。",
	},
	"heatwave": {
		"id": "heatwave", "name": "晴热酷暑", "tier": 1, "intensity": 1.0,
		"fog_cols": 0, "exp_mult": 1.12,
		"desc": "高温酷暑！向日葵增产 +20%，水洼迅速蒸发，非耐旱与菌菇触发烧根。",
	},
	"light_fog": {
		"id": "light_fog", "name": "轻度雾霾", "tier": 1, "intensity": 0.95,
		"fog_cols": 3, "exp_mult": 1.10,
		"desc": "由近及远梯度视野衰减，路灯花/三叶草等可破雾驱散，脑细胞 +10%。",
	},
	"fog": {
		"id": "fog", "name": "浓重雾霾", "tier": 2, "intensity": 1.25,
		"fog_cols": 4, "exp_mult": 1.18,
		"desc": "近清远浓梯度浓雾遮蔽远端，路灯花/三叶草等可驱散迷雾，脑细胞 +18%。",
	},
	"rainstorm": {
		"id": "rainstorm", "name": "狂风暴雨", "tier": 1, "intensity": 1.0,
		"fog_cols": 0, "exp_mult": 1.15,
		"desc": "持续降雨渐生水坑令陆生植物沤根，阵风提速僵尸并略偏弹道。",
	},
	"lightning_blackout": {
		"id": "lightning_blackout", "name": "雷暴强袭", "tier": 2, "intensity": 1.0,
		"fog_cols": 0, "exp_mult": 1.25,
		"desc": "阴云雷暴天降阳光暂停，闪电间歇照亮全场并优先劈击金属护甲。",
	},
	"fog_lightning": {
		"id": "fog_lightning", "name": "迷雾雷暴", "tier": 3, "intensity": 1.35,
		"fog_cols": 4, "exp_mult": 1.30,
		"desc": "高危极端气候：梯度雾霾与雷暴落雷交织，脑细胞 +30%！",
	},
	"snow": {
		"id": "snow", "name": "纷飞降雪", "tier": 1, "intensity": 1.0,
		"fog_cols": 0, "exp_mult": 1.15,
		"desc": "寒冷 Lv.1：寒冰系伤+15%，普通植物攻速-10%（火炬3×3免疫）。",
	},
	"blizzard": {
		"id": "blizzard", "name": "极寒暴雪", "tier": 3, "intensity": 1.25,
		"fog_cols": 0, "exp_mult": 1.28,
		"desc": "寒冷 Lv.2：暴风雪极大增幅寒冰系，无热源植物大幅减速冻伤、草地概率结冰。",
	},
	"hail": {
		"id": "hail", "name": "冰雹突袭", "tier": 2, "intensity": 1.10,
		"fog_cols": 0, "exp_mult": 1.20,
		"desc": "高空冰雹随机砸击暴露在外的植物与无甲僵尸。",
	},
}


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func get_hazard_template(hazard_id: String) -> Dictionary:
	if HAZARDS.has(hazard_id):
		var d: Dictionary = HAZARDS[hazard_id]
		return WeatherCatalog.normalize_hazard(d.duplicate(true))
	if WeatherCatalog.PRIMARY_DEFS.has(hazard_id) or hazard_id == FloodWeatherService.ID:
		return WeatherCatalog.normalize_hazard({"id": hazard_id})
	var dr := _get_data_registry()
	if dr != null and dr.has_method("get_custom_env_hazards"):
		var customs: Array = dr.call("get_custom_env_hazards")
		for h_item in customs:
			if h_item is Dictionary and str((h_item as Dictionary).get("id", "")) == hazard_id:
				return WeatherCatalog.normalize_hazard((h_item as Dictionary).duplicate(true))
	return WeatherCatalog.normalize_hazard((HAZARDS["clear"] as Dictionary).duplicate(true))


static func roll_hazard(wave: int, theme_id: String = "day_frontyard") -> Dictionary:
	if wave <= 2:
		return get_hazard_template("clear")

	var weights: Dictionary = _get_wave_weights(wave, theme_id)
	var dr := _get_data_registry()
	if dr != null:
		var th := dr.call("get_theme", theme_id) as ThemeData
		if th != null and not th.env_hazard_weights.is_empty():
			for k in th.env_hazard_weights:
				weights[k] = float(th.env_hazard_weights[k])

	var picked_id: String = _pick_weighted(weights)
	var out: Dictionary = get_hazard_template(picked_id)
	_apply_wave_scaling(out, wave)
	var tod := "night" if theme_id == "mist_night" else "day"
	var cold := (theme_id == "frostbite_cave")
	return WeatherCatalog.normalize_hazard(out, tod, cold)


static func _get_wave_weights(wave: int, theme_id: String = "day_frontyard") -> Dictionary:
	if theme_id == "frostbite_cave":
		if wave <= 4:
			return {"overcast": 35.0, "snow": 45.0, "hail": 20.0}
		return {"snow": 40.0, "blizzard": 35.0, "hail": 25.0}
	if wave == 3:
		return {"clear": 45.0, "overcast": 25.0, "light_fog": 15.0, "rainstorm": 15.0}
	if wave == 4:
		return {"clear": 20.0, "heatwave": 15.0, "fog": 25.0, "rainstorm": 25.0, "lightning_blackout": 15.0}
	if wave == 5:
		return {"fog": 45.0, "lightning_blackout": 35.0, "rainstorm": 20.0}
	if wave <= 7:
		return {"clear": 10.0, "heatwave": 10.0, "fog": 25.0, "rainstorm": 25.0, "lightning_blackout": 20.0, "fog_lightning": 10.0}
	if wave <= 9:
		return {"fog": 22.0, "rainstorm": 22.0, "lightning_blackout": 30.0, "fog_lightning": 26.0}
	return {"lightning_blackout": 58.0, "fog_lightning": 42.0}


static func _pick_weighted(weights: Dictionary) -> String:
	var total: float = 0.0
	for k in weights:
		total += maxf(0.0, float(weights[k]))
	if total <= 0.0:
		return "clear"
	var roll: float = randf() * total
	var acc: float = 0.0
	for k in weights:
		acc += maxf(0.0, float(weights[k]))
		if roll <= acc:
			return str(k)
	return "clear"


static func _apply_wave_scaling(hazard: Dictionary, wave: int) -> void:
	var hid: String = str(hazard.get("id", "clear"))
	if hid == "clear":
		return
	var base_int: float = float(hazard.get("intensity", 1.0))
	if wave <= 4 and not (hid in ["light_fog", "fog", "fog_lightning"]):
		hazard["intensity"] = minf(base_int, 0.90)
	elif wave >= 8:
		hazard["intensity"] = maxf(base_int, 1.15)
		if hid == "fog":
			hazard["fog_cols"] = 5
	if wave >= 10:
		hazard["intensity"] = 1.25
		if hid in ["fog", "fog_lightning"]:
			hazard["fog_cols"] = 4
