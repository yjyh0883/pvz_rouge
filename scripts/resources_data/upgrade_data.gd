extends Resource
class_name UpgradeData

## =============================================================================
## 强化项数据资源 (UpgradeData)
## =============================================================================
## 定义肉鸽模式中的强化项。强化项分为两种：
##   - 局内强化（is_permanent=false）：仅当前关卡有效，通关后消失
##   - 永久强化（is_permanent=true）：跨关卡保留，在 RunData 中记录
##
## 强化属性说明：
##   - attack_damage  : 攻击力倍率（1.2 表示提升 20%）
##   - attack_cooldown: 攻速增量（-0.15 表示减少 15% 冷却）
##   - sun_cost       : 费用减少（-10 表示减少 10 阳光）
##   - max_health     : 生命值倍率（1.25 表示提升 25%）
##   - "all"          : 全部属性提升
##   - "unlock"       : 解锁新植物
## =============================================================================

## 强化项唯一标识符
@export var upgrade_id: String = ""

## 强化项显示名称
@export var upgrade_name: String = ""

## 强化项描述文本
@export_multiline var description: String = ""

## 目标植物 ID，"all" 表示所有植物生效
@export var target_plant: String = "all"

## 强化属性类型
@export var stat: String = ""

## 强化值（倍率增量或绝对值）
@export var value: float = 0.0

## 是否永久强化（跨关卡保留）
@export var is_permanent: bool = false

## 稀有度：common / rare / epic
@export var rarity: String = "common"


## =============================================================================
## 静态工厂方法 - 随机生成强化选项
## =============================================================================

## 随机生成指定数量的强化选项
## count: 需要生成的强化项数量
## unlocked_plants: 当前已解锁的植物 ID 列表
static func generate_random_upgrades(count: int, unlocked_plants: Array) -> Array:
	var all_upgrades := get_all_possible_upgrades(unlocked_plants)
	var loop := Engine.get_main_loop() as SceneTree
	var rd := loop.root.get_node_or_null("RunData") if loop else null
	var cur_wave := int(rd.get("current_wave")) if rd else 1
	var selected: Array = []
	var available: Array = []
	for up in all_upgrades:
		if cur_wave < 5 and (up.stat == "all" or absf(up.value) >= 0.25):
			continue
		available.append(up)
	available.shuffle()

	for i in range(min(count, available.size())):
		selected.append(available[i])
	return selected


## 获取所有可能的强化项（基于已解锁植物动态生成）
static func get_all_possible_upgrades(unlocked_plants: Array) -> Array:
	var upgrades: Array = []

	# 通用属性强化（每种植物 × 4 种属性 = 多种组合）
	var common_stats := [
		{"stat": "attack_damage", "name": "攻击力", "desc": "攻击力 +20%", "value": 0.2},
		{"stat": "attack_cooldown", "name": "攻速", "desc": "攻击速度 +20%", "value": -0.15},
		{"stat": "sun_cost", "name": "费用", "desc": "阳光费用 -10", "value": -10},
		{"stat": "max_health", "name": "生命", "desc": "生命值 +25%", "value": 0.25},
	]

	for plant_id in unlocked_plants:
		var pd: PlantData = DataRegistry.get_plant(str(plant_id))
		var ptype: String = pd.plant_type if pd != null else "attacker"
		var has_atk: bool = pd == null or pd.attack_damage > 0.0 or pd.explosion_damage > 0.0
		var is_producer: bool = (ptype == "producer") or (pd != null and pd.sun_production > 0.0)
		var is_passive: bool = ptype in ["defender", "carrier"] and not has_atk and not is_producer
		var has_cd: bool = pd == null or pd.attack_cooldown > 0.0
		for s in common_stats:
			var st: String = str(s["stat"])
			if st == "attack_damage" and (is_passive or is_producer or not has_atk):
				continue
			if st == "attack_cooldown" and (is_passive or not has_cd):
				continue
			var up_name: String = str(s["name"])
			var up_desc: String = str(s["desc"])
			if st == "attack_cooldown" and is_producer:
				up_name = "产速"
				up_desc = "产阳速度 +20%"
			var up := UpgradeData.new()
			up.upgrade_id = "%s_%s_%d" % [plant_id, st, randi()]
			up.upgrade_name = "%s - %s" % [plant_id.capitalize(), up_name]
			up.description = up_desc
			up.target_plant = plant_id
			up.stat = st
			up.value = s["value"]
			up.is_permanent = false
			up.rarity = "common"
			upgrades.append(up)

	# 稀有强化：全属性提升
	for plant_id in unlocked_plants:
		var rare_up := UpgradeData.new()
		rare_up.upgrade_id = "%s_super_%d" % [plant_id, randi()]
		rare_up.upgrade_name = "%s - 超级强化" % plant_id.capitalize()
		rare_up.description = "所有属性 +30%"
		rare_up.target_plant = plant_id
		rare_up.stat = "all"
		rare_up.value = 0.3
		rare_up.is_permanent = false
		rare_up.rarity = "rare"
		upgrades.append(rare_up)

	return upgrades


## 获取植物解锁强化项（奖励中可选的解锁选项）
static func get_plant_unlock_upgrades() -> Array:
	## 从 DataRegistry 获取所有植物数据
	var all_plant_ids := DataRegistry.get_all_plant_ids()
	var upgrades: Array = []

	for plant_id in all_plant_ids:
		# 已解锁的植物不重复出现
		if plant_id in RunData.unlocked_plants:
			continue
		var pd: PlantData = DataRegistry.get_plant(plant_id)
		if pd == null:
			continue
		var up := UpgradeData.new()
		up.upgrade_id = "unlock_%s" % plant_id
		up.upgrade_name = "解锁: %s" % pd.plant_name
		up.description = pd.description
		up.target_plant = plant_id
		up.stat = "unlock"
		up.value = 1.0
		up.is_permanent = true
		up.rarity = "epic"
		upgrades.append(up)

	return upgrades