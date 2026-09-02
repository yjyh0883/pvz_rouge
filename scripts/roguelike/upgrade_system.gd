extends Node
class_name UpgradeSystem

## 强化系统
## 管理植物的强化应用

var active_upgrades: Dictionary = {}  # plant_id -> {stat: total_bonus}


func apply_upgrade(plant_id: String, stat: String, value: float) -> void:
	"""应用强化"""
	if stat == "all":
		# 所有属性强化
		_apply_all_stats(plant_id, value)
		return

	if not active_upgrades.has(plant_id):
		active_upgrades[plant_id] = {}
	if not active_upgrades[plant_id].has(stat):
		active_upgrades[plant_id][stat] = 0.0
	active_upgrades[plant_id][stat] += value


func _apply_all_stats(plant_id: String, value: float) -> void:
	"""对所有属性应用强化"""
	var stats := ["attack_damage", "attack_cooldown", "max_health", "sun_cost"]
	for stat in stats:
		apply_upgrade(plant_id, stat, value)


func get_bonus(plant_id: String, stat: String) -> float:
	"""获取某个属性的强化加成"""
	if active_upgrades.has(plant_id) and active_upgrades[plant_id].has(stat):
		return active_upgrades[plant_id][stat]
	return 0.0


func get_effective_stat(plant_id: String, stat: String, base_value: float) -> float:
	"""获取经过强化的实际属性值"""
	var bonus := get_bonus(plant_id, stat)
	if stat == "attack_cooldown":
		# 冷却时间：负值表示减少（更快）
		return base_value * (1.0 + bonus)  # bonus is negative for faster cooldown
	elif stat == "sun_cost":
		# 费用：负值表示减少
		return base_value + bonus
	else:
		return base_value * (1.0 + bonus)


func reset_run_upgrades() -> void:
	"""重置局内强化（保留永久强化）"""
	active_upgrades.clear()