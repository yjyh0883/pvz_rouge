extends Node
class_name DifficultyScaler

## 难度递进器
## 管理战斗中的难度递进

var base_zombie_hp: float = 100.0
var base_zombie_speed: float = 40.0
var base_zombie_count: int = 5

# 环境因素
var sun_production_penalty: float = 0.0    # 阳光产量惩罚 (0-1)
var is_night: bool = false
var has_graves: bool = false
var terrain_restrictions: Array = []        # 地形限制的格子位置


func calculate_difficulty_params(level: int) -> Dictionary:
	"""根据关卡计算难度参数"""
	var params := {
		"zombie_hp_mult": 1.0 + (level - 1) * 0.25,
		"zombie_speed_mult": 1.0 + (level - 1) * 0.10,
		"zombie_count_mult": 1.0 + (level - 1) * 0.15,
		"sun_production_penalty": 0.0,
		"is_night": false,
		"has_graves": false,
		"terrain_restrictions": [],
	}

	if level >= 5:
		params["sun_production_penalty"] = 0.3
	if level >= 7:
		params["is_night"] = true
		params["sun_production_penalty"] = 0.5
	if level >= 9:
		params["has_graves"] = true

	return params


func apply_environment(level_data: Dictionary) -> void:
	"""应用环境效果到当前关卡"""
	is_night = level_data.get("is_night", false)
	has_graves = level_data.get("has_graves", false)
	sun_production_penalty = level_data.get("sun_production_penalty", 0.0)
	terrain_restrictions = level_data.get("terrain_restrictions", [])


func get_effective_sun_production(base_amount: int) -> int:
	"""获取实际阳光产量（考虑环境惩罚）"""
	if sun_production_penalty >= 1.0:
		return 0
	return int(base_amount * (1.0 - sun_production_penalty))