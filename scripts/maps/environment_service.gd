extends RefCounted
class_name EnvironmentService

## 地图环境机制调度器（随波次递增概率与强度，同时支持 DLC 主题权重覆盖）

const HAZARDS := {
	"clear": {
		"id": "clear", "name": "晴朗草坪", "tier": 0, "intensity": 0.0,
		"fog_cols": 0, "brain_mult": 1.0,
		"desc": "视野清晰，阳光充足，稳步发育。",
	},
	"light_fog": {
		"id": "light_fog", "name": "轻薄晨雾", "tier": 1, "intensity": 0.95,
		"fog_cols": 3, "exp_mult": 1.10,
		"desc": "右侧 3 列笼罩迷雾，爆破植物可短暂驱散，脑细胞 +10%。",
	},
	"fog": {
		"id": "fog", "name": "迷雾笼罩", "tier": 2, "intensity": 1.25,
		"fog_cols": 4, "exp_mult": 1.18,
		"desc": "浓雾彻底遮蔽右侧防线与僵尸，樱桃/辣椒可驱散迷雾 3.5 秒，脑细胞 +18%。",
	},
	"rainstorm": {
		"id": "rainstorm", "name": "狂风暴雨", "tier": 1, "intensity": 1.0,
		"fog_cols": 0, "exp_mult": 1.15,
		"desc": "阴云密雨，周期阵风令僵尸短暂提速，脑细胞 +15%。",
	},
	"lightning_blackout": {
		"id": "lightning_blackout", "name": "雷暴黑屏", "tier": 2, "intensity": 1.0,
		"fog_cols": 0, "exp_mult": 1.25,
		"desc": "黑夜降临！仅植物与鼠标微光照明，闪电间歇照亮全场，脑细胞 +25%。",
	},
	"fog_lightning": {
		"id": "fog_lightning", "name": "迷雾雷暴", "tier": 3, "intensity": 1.35,
		"fog_cols": 4, "exp_mult": 1.30,
		"desc": "高层极端气候：浓雾与黑夜闪电交织，高危高回报，脑细胞 +30%！",
	},
}


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func get_hazard_template(hazard_id: String) -> Dictionary:
	if HAZARDS.has(hazard_id):
		var d: Dictionary = HAZARDS[hazard_id]
		return d.duplicate(true)
	var dr := _get_data_registry()
	if dr != null and dr.has_method("get_custom_env_hazards"):
		var customs: Array = dr.call("get_custom_env_hazards")
		for h_item in customs:
			if h_item is Dictionary and str(h_item.get("id", "")) == hazard_id:
				return (h_item as Dictionary).duplicate(true)
	var fallback: Dictionary = HAZARDS["clear"]
	return fallback.duplicate(true)


static func roll_hazard(wave: int, theme_id: String = "day_frontyard") -> Dictionary:
	if wave <= 2:
		return get_hazard_template("clear")

	var weights: Dictionary = _get_wave_weights(wave)
	var dr := _get_data_registry()
	if dr != null:
		var th := dr.call("get_theme", theme_id) as ThemeData
		if th != null and not th.env_hazard_weights.is_empty():
			for k in th.env_hazard_weights:
				weights[k] = float(th.env_hazard_weights[k])

	var picked_id: String = _pick_weighted(weights)
	var out: Dictionary = get_hazard_template(picked_id)
	_apply_wave_scaling(out, wave)
	return out


static func _get_wave_weights(wave: int) -> Dictionary:
	if wave == 3:
		return {"clear": 55.0, "light_fog": 25.0, "rainstorm": 20.0}
	if wave == 4:
		return {"clear": 30.0, "fog": 30.0, "rainstorm": 20.0, "lightning_blackout": 20.0}
	if wave == 5:
		return {"fog": 50.0, "lightning_blackout": 50.0}
	if wave <= 7:
		return {"clear": 15.0, "fog": 28.0, "rainstorm": 22.0, "lightning_blackout": 25.0, "fog_lightning": 10.0}
	if wave <= 9:
		return {"clear": 10.0, "fog": 22.0, "rainstorm": 18.0, "lightning_blackout": 28.0, "fog_lightning": 22.0}
	return {"lightning_blackout": 60.0, "fog_lightning": 40.0}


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
		hazard["intensity"] = minf(base_int, 0.85)
	elif wave >= 8:
		hazard["intensity"] = maxf(base_int, 1.15)
		if hid == "fog":
			hazard["fog_cols"] = 5
	if wave >= 10:
		hazard["intensity"] = 1.25
		if hid in ["fog", "fog_lightning"]:
			hazard["fog_cols"] = 4
