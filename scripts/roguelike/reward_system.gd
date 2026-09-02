extends Node
class_name RewardSystem

## 奖励系统
## 管理关卡完成后的奖励生成与发放

enum RewardType { UPGRADE, PLANT_UNLOCK, ITEM, SUN_BONUS, HEAL }

var reward_pool: Array = []


func generate_rewards(node_type: int, count: int = 3) -> Array:
	"""根据节点类型生成奖励选项"""
	reward_pool.clear()
	var rewards: Array = []

	match node_type:
		MapNode.NodeType.BATTLE:
			rewards = _generate_battle_rewards(count)
		MapNode.NodeType.ELITE:
			rewards = _generate_elite_rewards(count)
		MapNode.NodeType.SHOP:
			rewards = _generate_shop_items(count)
		MapNode.NodeType.REST:
			rewards = _generate_rest_options(count)
		MapNode.NodeType.BOSS:
			rewards = _generate_boss_rewards(count)

	return rewards


func _generate_battle_rewards(count: int) -> Array:
	"""普通战斗奖励"""
	var rewards: Array = []
	var options := UpgradeData.generate_random_upgrades(count, RunData.unlocked_plants)
	for i in range(min(count, options.size())):
		rewards.append({
			"type": "upgrade",
			"data": options[i],
			"name": options[i].upgrade_name,
			"description": options[i].description,
		})
	# 可能加入植物解锁
	if randf() < 0.2:
		var unlocks := UpgradeData.get_plant_unlock_upgrades()
		if unlocks.size() > 0:
			var unlock = unlocks[randi() % unlocks.size()]
			rewards[randi() % rewards.size()] = {
				"type": "plant_unlock",
				"data": unlock,
				"name": unlock.upgrade_name,
				"description": unlock.description,
			}
	return rewards


func _generate_elite_rewards(count: int) -> Array:
	"""精英战斗奖励（更好）"""
	var rewards := _generate_battle_rewards(count)
	# 精英奖励有几率包含稀有强化
	for i in range(rewards.size()):
		if randf() < 0.4:
			var all_upgrades := UpgradeData.get_all_possible_upgrades(RunData.unlocked_plants)
			var rare_upgrades: Array = []
			for up in all_upgrades:
				if up.rarity == "rare":
					rare_upgrades.append(up)
			if rare_upgrades.size() > 0:
				var rare: UpgradeData = rare_upgrades[randi() % rare_upgrades.size()]
				rewards[i] = {
					"type": "upgrade",
					"data": rare,
					"name": rare.upgrade_name,
					"description": rare.description,
				}
	return rewards


func _generate_shop_items(count: int) -> Array:
	"""商店物品"""
	var items: Array = []
	var possible_items := [
		{"type": "sun_bonus", "name": "阳光补给", "description": "获得 +150 阳光", "value": 150},
		{"type": "heal", "name": "植物修复", "description": "修复所有植物 50% 生命", "value": 0.5},
		{"type": "item", "name": "冰冻卷轴", "description": "冻结所有僵尸 3 秒", "value": "freeze_scroll"},
		{"type": "item", "name": "阳光雨", "description": "立即获得 300 阳光", "value": "sun_rain"},
	]
	possible_items.shuffle()
	for i in range(min(count, possible_items.size())):
		items.append(possible_items[i])
	return items


func _generate_rest_options(count: int) -> Array:
	"""休息选项"""
	return [
		{"type": "heal", "name": "全面修复", "description": "修复所有植物至满血", "value": 1.0},
		{"type": "sun_bonus", "name": "阳光储备", "description": "获得 +100 阳光", "value": 100},
		{"type": "upgrade", "name": "临时强化", "description": "随机植物攻击力 +10% (本局)", "value": "random_temp"},
	]


func _generate_boss_rewards(count: int) -> Array:
	"""BOSS 奖励（最好）"""
	var rewards: Array = []
	# 永久强化 + 植物解锁
	var all_upgrades := UpgradeData.get_all_possible_upgrades(RunData.unlocked_plants)
	var permanent_options: Array = []
	for up in all_upgrades:
		var perm := UpgradeData.new()
		perm.upgrade_id = up.upgrade_id + "_perm"
		perm.upgrade_name = "[永久] " + up.upgrade_name
		perm.description = up.description + " (永久)"
		perm.target_plant = up.target_plant
		perm.stat = up.stat
		perm.value = up.value * 0.5  # 永久强化值减半
		perm.is_permanent = true
		perm.rarity = "epic"
		permanent_options.append(perm)

	permanent_options.shuffle()
	for i in range(min(count, permanent_options.size())):
		rewards.append({
			"type": "permanent_upgrade",
			"data": permanent_options[i],
			"name": permanent_options[i].upgrade_name,
			"description": permanent_options[i].description,
		})

	return rewards


func apply_reward(reward: Dictionary) -> void:
	"""应用奖励效果"""
	match reward["type"]:
		"upgrade":
			var upgrade: UpgradeData = reward["data"]
			RunData.add_upgrade(upgrade.target_plant, upgrade.stat, upgrade.value)
		"permanent_upgrade":
			var up: UpgradeData = reward["data"]
			RunData.add_permanent_upgrade(up.target_plant, up.stat, up.value)
		"plant_unlock":
			var unlock: UpgradeData = reward["data"]
			RunData.unlock_plant(unlock.target_plant)
		"sun_bonus":
			EventBus.sun_collected.emit(reward["value"])
		"heal":
			_heal_all_plants(reward["value"])
		"item":
			RunData.add_item(reward["value"])


func _heal_all_plants(amount: float) -> void:
	"""治疗所有植物"""
	var grid := _get_grid_manager()
	if grid:
		for plant in grid.get_all_plants():
			if is_instance_valid(plant) and plant.has_method("take_damage"):
				plant.current_health = min(plant.current_health + plant.plant_data.max_health * amount, plant.plant_data.max_health)
				plant._update_health_bar()


func _get_grid_manager() -> GridManager:
	"""获取网格管理器"""
	var tree := Engine.get_main_loop()
	if tree is SceneTree:
		var root: Node = tree.current_scene
		if root and root.has_node("GridManager"):
			return root.get_node("GridManager")
	return null