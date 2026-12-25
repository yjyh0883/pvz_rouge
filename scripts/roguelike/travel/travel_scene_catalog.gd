extends RefCounted
class_name TravelSceneCatalog



const SCENES: = [
	{
		"id": "sun_frontyard", 
		"name": "阳光前院", 
		"desc": "气候温和、能量砖富集，金币收益 +15%", 
		"bg_path": "res://assets/backgrounds/lawn_day.jpg", 
		"tint": Color(1.0, 1.0, 1.0, 1.0), 
		"terrain_preset": "power_tiles", 
		"weather_primary": "clear", 
		"weather_overlay": "none", 
		"time_of_day": "day", 
		"gold_mult": 1.15, 
		"reward_hint": "全战斗金币收益 +15%", 
	}, 
	{
		"id": "eternal_night", 
		"name": "永夜庭院", 
		"desc": "黑夜天阳稀少且迷雾渐起，菌菇冷却占优", 
		"bg_path": "res://assets/backgrounds/lawn_night.jpg", 
		"tint": Color(0.88, 0.9, 1.04, 1.0), 
		"terrain_preset": "graves", 
		"weather_primary": "clear", 
		"weather_overlay": "haze_fog", 
		"time_of_day": "night", 
		"gold_mult": 1.1, 
		"reward_hint": "战斗金币 +10%，夜战菌菇冷却减免", 
	}, 
	{
		"id": "frost_tundra", 
		"name": "极寒冰原", 
		"desc": "2/4 行冰面加速与间歇降雪，入站免费修复 1 辆推车", 
		"bg_path": "res://assets/backgrounds/lawn_frostbite.jpg", 
		"tint": Color(0.95, 0.98, 1.0, 1.0), 
		"terrain_preset": "ice_lanes", 
		"weather_primary": "snow", 
		"weather_overlay": "none", 
		"time_of_day": "dusk", 
		"gold_mult": 1.1, 
		"reward_hint": "抵达时免费修复 1 辆受损推车", 
	}, 
	{
		"id": "drought_wasteland", 
		"name": "干旱荒地", 
		"desc": "酷暑熔岩交错、向日葵产阳加速但菌菇易烧根，金币收益 +20%", 
		"bg_path": "res://assets/backgrounds/lawn_day.jpg", 
		"tint": Color(1.08, 0.9, 0.68, 1.0), 
		"terrain_preset": "lava_rift", 
		"weather_primary": "heatwave", 
		"weather_overlay": "none", 
		"time_of_day": "day", 
		"gold_mult": 1.2, 
		"reward_hint": "全战斗金币收益 +20%", 
	}, 
	{
		"id": "thunder_garden", 
		"name": "雷暴花园", 
		"desc": "夜幕雷暴停天阳、落雷优先劈向金属甲僵尸，入站赠 120 脑细胞", 
		"bg_path": "res://assets/backgrounds/lawn_night.jpg", 
		"tint": Color(0.76, 0.84, 1.04, 1.0), 
		"terrain_preset": "power_tiles", 
		"weather_primary": "thunderstorm", 
		"weather_overlay": "none", 
		"time_of_day": "night", 
		"gold_mult": 1.15, 
		"reward_hint": "抵达时获得 +120 脑细胞，金币 +15%", 
	}, 
	{
		"id": "pool_canal", 
		"name": "运河泳池", 
		"desc": "中路（第 3 行）为对称运河水路，入站赠睡莲并自动转化中路花盆", 
		"bg_path": "res://assets/backgrounds/lawn_pool_5row_day.jpg", 
		"tint": Color(1.0, 1.0, 1.0, 1.0), 
		"terrain_preset": "pool_canal", 
		"weather_primary": "rain", 
		"weather_overlay": "none", 
		"time_of_day": "day", 
		"gold_mult": 1.2, 
		"reward_hint": "金币 +20%；未拥有时赠 1 阶睡莲；中路花盆最多 3 个自动转为睡莲", 
	}, 
	{
		"id": "moonlit_pool", 
		"name": "月夜泳池", 
		"desc": "月色下的 5 行泳池运河，薄雾与水路交错，金币收益 +22%", 
		"bg_path": "res://assets/backgrounds/lawn_pool_5row_night.jpg", 
		"tint": Color(0.9, 0.94, 1.0, 1.0), 
		"terrain_preset": "pool_canal", 
		"weather_primary": "clear", 
		"weather_overlay": "haze_fog", 
		"time_of_day": "night", 
		"gold_mult": 1.22, 
		"reward_hint": "金币 +22%；未拥有时赠 1 阶睡莲；中路花盆最多 3 个自动转为睡莲", 
	}, 
	{
		"id": "sunny_roof", 
		"name": "阳光屋顶", 
		"desc": "经典原版红瓦白昼屋顶，阳光充沛且视野开阔，金币收益 +15%", 
		"bg_path": "res://assets/backgrounds/lawn_roof_day.jpg", 
		"tint": Color(1.0, 1.0, 1.0, 1.0), 
		"terrain_preset": "roof", 
		"weather_primary": "clear", 
		"weather_overlay": "none", 
		"time_of_day": "day", 
		"gold_mult": 1.15, 
		"reward_hint": "全战斗金币收益 +15%", 
	}, 
	{
		"id": "moonlit_roof", 
		"name": "月夜屋顶", 
		"desc": "经典原版终战月夜屋顶，菌菇冷却更短，金币收益 +20%", 
		"bg_path": "res://assets/backgrounds/lawn_roof_night.jpg", 
		"tint": Color(0.92, 0.92, 1.0, 1.0), 
		"terrain_preset": "roof", 
		"weather_primary": "clear", 
		"weather_overlay": "none", 
		"time_of_day": "night", 
		"gold_mult": 1.2, 
		"reward_hint": "战斗金币 +20%，夜战菌菇冷却减免", 
	}, 
	{
		"id": "pioneer_lawn", 
		"name": "晨曦前院", 
		"desc": "阳光充足的完整五路前院，中路火力与阳光砖集中", 
		"bg_path": "res://assets/backgrounds/lawn_day.jpg", 
		"tint": Color(1.0, 1.0, 1.0, 1.0), 
		"terrain_preset": "power_tiles", 
		"weather_primary": "clear", 
		"weather_overlay": "none", 
		"time_of_day": "day", 
		"gold_mult": 1.15, 
		"reward_hint": "全战斗金币收益 +15%", 
	}, 
	{
		"id": "chinese_garden", 
		"name": "中式园林", 
		"desc": "雕栏竹影古园战场，园林异侠更易现身，金币收益 +18%", 
		"bg_path": "res://assets/backgrounds/lawn_chinese_garden.jpg", 
		"tint": Color(1.0, 1.0, 1.0, 1.0), 
		"terrain_preset": "chinese_garden", 
		"weather_primary": "clear", 
		"weather_overlay": "none", 
		"time_of_day": "day", 
		"gold_mult": 1.18, 
		"reward_hint": "全战斗金币收益 +18%", 
	}, 
]


const DISABLED_NATURAL_SCENE_IDS: Array[String] = ["frost_tundra"]


static func get_all_scenes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in SCENES:
		out.append((s as Dictionary).duplicate(true))
	return out


static func get_scene(scene_id: String) -> Dictionary:
	for s in SCENES:
		if str((s as Dictionary).get("id", "")) == scene_id:
			return (s as Dictionary).duplicate(true)
	return (SCENES[0] as Dictionary).duplicate(true)


static func roll_migration_choices(current_id: String, rd: Node, count: int = 2, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var cands: Array[Dictionary] = []
	for s in SCENES:
		var d: = (s as Dictionary).duplicate(true)
		var sid: = str(d["id"])
		if sid != current_id and not (sid in DISABLED_NATURAL_SCENE_IDS):
			cands.append(d)
	if cands.is_empty():
		return get_all_scenes().slice(0, mini(count, SCENES.size()))
	var use_r: = rng if rng != null else RunRngService.next_for_run(rd, "travel_migrate")
	RunRngService.shuffle_array(cands, use_r)
	return cands.slice(0, mini(count, cands.size()))
