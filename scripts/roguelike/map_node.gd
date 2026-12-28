extends Resource
class_name MapNode




enum NodeType{BATTLE, ELITE, SHOP, REST, BOSS, START, EVENT, TREASURE}

var node_type: NodeType = NodeType.BATTLE
var node_id: String = ""
var node_name: String = ""
var description: String = ""
var is_visited: bool = false
var is_available: bool = false
var level_data: Dictionary = {}
var connected_nodes: Array = []
var position: Vector2 = Vector2.ZERO
var row: int = 0
var col: int = 0
var rewards: Array = []


var act_index: int = 1
var wave_num: int = 1
var time_of_day: String = "day"
var terrain_preset: String = "standard"
var env_hazard: Dictionary = {}
var wave_mod: Dictionary = {}
var spawn_entries: Array[Dictionary] = []
var zombie_preview: Array[Dictionary] = []
var sub_waves: int = 2
var wave_summary: String = ""
var reward_preview: String = ""
var tactical_tip: String = ""
var event_id: String = ""
var risk_level: int = 1


func get_type_name() -> String:
	if terrain_preset == "roof_waterpark": return "特殊战斗"
	if is_early_boss(): return "中段首领"
	if is_hard_battle(): return "困难战"
	match node_type:
		NodeType.BATTLE:
			return "普通战"
		NodeType.ELITE:
			return "精英战"
		NodeType.EVENT:
			return "奇遇"
		NodeType.TREASURE:
			return "宝箱"
		NodeType.SHOP:
			return "商店"
		NodeType.REST:
			return "休整"
		NodeType.BOSS:
			return "BOSS"
		NodeType.START:
			return "起点"
	return "未知"


func get_type_color() -> Color:
	if is_hard_battle():
		return Color(0.76, 0.54, 0.22)
	match node_type:
		NodeType.BATTLE:
			return Color(0.28, 0.72, 0.3)
		NodeType.ELITE:
			return Color(0.92, 0.48, 0.14)
		NodeType.EVENT:
			return Color(0.62, 0.36, 0.88)
		NodeType.TREASURE:
			return Color(0.68, 0.84, 0.94)
		NodeType.SHOP:
			return Color(0.9, 0.74, 0.16)
		NodeType.REST:
			return Color(0.24, 0.64, 0.88)
		NodeType.BOSS:
			return Color(0.86, 0.16, 0.18)
		NodeType.START:
			return Color(0.48, 0.56, 0.44)
	return Color.WHITE


func is_early_boss() -> bool: return node_type == NodeType.BOSS and EarlyBossCatalog.is_early_phase(str(wave_mod.get("boss_tier","")))
func is_act_boss() -> bool: return node_type == NodeType.BOSS and not is_early_boss()
func is_hard_battle() -> bool: return CombatPoolHelper.is_hard_battle(self)

func is_combat_node() -> bool:
	return node_type == NodeType.BATTLE or node_type == NodeType.ELITE or node_type == NodeType.BOSS


func get_time_label() -> String:
	match time_of_day:
		"dawn": return "黎明"
		"night": return "黑夜"
		"dusk": return "黄昏"
		_: return "白昼"


func get_terrain_label() -> String:
	match terrain_preset:
		"flooded_yard": return "洪水后院"
		"roof_waterpark": return "屋顶水上乐园"
		"power_tiles": return "能量丰沛"
		"sun_ruins": return "失落金砖"
		"lava_rift": return "熔岩裂谷"
		"frost_basin": return "冰火盆地"
		"cursed_crypt": return "诅咒墓阵"
		"graves": return "墓碑荒地"
		"ice_lanes": return "寒霜滑道"
		"frozen_lake": return "冰封湖面"
		"roof": return "屋顶瓦坡"
		"sod_3row": return "三行草坪"
		"sod_1row": return "单行草坪"
		"unsodded": return "开荒裸土"
		"pool", "pool_canal": return "运河泳池"
		"pansidong_cavern": return "盘丝溶洞"
		"baiguling_ridge": return "白骨岭荒冢"
		"chinese_garden": return "中式园林"
		"scorch_roof": return "月夜终顶"
		_: return "标准草坪"


func get_brief_env_key() -> String:
	var pts: Array[String] = []
	if terrain_preset == "flooded_yard": pts.append("五路全水 · 每路预置免费睡莲")
	if terrain_preset == "roof_waterpark": pts.append("第2/4行流水滑道 · 其余为屋顶陆地")
	if env_hazard.has("flood_plan"): pts.append(FloodWeatherService.describe_plan(env_hazard))
	if time_of_day == "night": pts.append("黑夜少阳光(脑细胞+15%)")
	elif time_of_day == "dusk": pts.append("黄昏降阳偏慢")
	if terrain_preset == "ice_lanes": pts.append("2/4行冰面提速")
	elif terrain_preset == "frozen_lake": pts.append("冰湖易裂变水")
	elif terrain_preset == "frost_basin": pts.append("边路冰道+中路岩浆")
	elif terrain_preset == "cursed_crypt": pts.append("重墓碑阵+岩浆阻击")
	elif terrain_preset == "graves": pts.append("右侧墓碑禁种")
	elif terrain_preset == "power_tiles": pts.append("多格能量砖加成")
	elif terrain_preset == "sun_ruins": pts.append("阳光砖产阳返阳")
	elif terrain_preset == "lava_rift": pts.append("岩浆块灼烧僵尸")
	elif terrain_preset == "roof": pts.append("屋顶高地开阔防线")
	elif terrain_preset == "chinese_garden": pts.append("雕栏竹影古园·园林僵尸更常现身")
	elif terrain_preset in ["sod_3row", "sod_1row", "unsodded"]: pts.append("原版开荒前院")
	var hid: = str(env_hazard.get("id", "clear"))
	var fc: = str(env_hazard.get("forecast_short", ""))
	if fc != "" and (hid != "clear" or "→" in fc):
		pts.append(fc)
	elif hid != "clear":
		pts.append("【%s】" % str(env_hazard.get("name", "")))
	return " · ".join(pts) if not pts.is_empty() else "常规白昼草坪，稳步布阵"


func get_short_env_tag() -> String:
	if not is_combat_node():
		return get_type_name()
	if terrain_preset == "flooded_yard": return "洪水后院"
	if terrain_preset == "roof_waterpark": return "水上乐园"
	if env_hazard.has("flood_plan"): return "洪涝"
	if terrain_preset == "pansidong_cavern": return "盘丝"
	if terrain_preset == "baiguling_ridge": return "骨冢"
	if terrain_preset == "scorch_roof": return "终顶"
	if terrain_preset == "chinese_garden": return "园林"
	var hid: = str(env_hazard.get("id", "clear"))
	var fc: = str(env_hazard.get("forecast_short", ""))
	if "暴雪" in fc or hid == "blizzard":
		return "暴雪"
	if "降雪" in fc or hid == "snow":
		return "降雪"
	if "冰雹" in fc or hid == "hail":
		return "冰雹"
	if "酷暑" in fc or hid == "heatwave":
		return "酷暑"
	if time_of_day == "night" and (hid == "lightning_blackout" or hid == "fog_lightning"):
		return "夜·雷"
	if hid == "fog" or hid == "light_fog" or hid == "fog_lightning":
		return "迷雾"
	if hid == "rainstorm" or "暴雨" in fc:
		return "暴雨"
	if hid == "lightning_blackout" or "雷暴" in fc:
		return "雷暴"
	if terrain_preset == "frost_basin":
		return "冰火"
	if terrain_preset == "cursed_crypt":
		return "墓阵"
	if terrain_preset == "ice_lanes":
		return "冰道"
	if terrain_preset == "frozen_lake":
		return "冰湖"
	if terrain_preset == "graves":
		return "墓碑"
	if terrain_preset == "power_tiles":
		return "能量"
	if terrain_preset == "sun_ruins":
		return "金砖"
	if terrain_preset == "lava_rift":
		return "岩浆"
	if time_of_day == "night":
		return "黑夜"
	if time_of_day == "dusk":
		return "黄昏"
	return "晴朗"


static func generate_map(_num_layers: int, _difficulty: int) -> Array:
	return MapGenerator.generate_run_map("day_frontyard")
