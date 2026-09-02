extends Node
class_name LevelManager

## =============================================================================
## 关卡管理器 (LevelManager)
## =============================================================================
## 负责关卡配置的生成与管理，包括：
##   - 波次生成：根据当前关卡等级计算波次数、每波僵尸数量/类型
##   - 环境效果：在特定关卡等级触发负面效果（阳光减少、黑夜模式等）
##   - 难度递进：僵尸数量、类型随关卡等级递增
##
## 难度递进规则：
##   Lv1-2: 仅普通僵尸，2 波
##   Lv3-4: 加入旗帜僵尸，3 波
##   Lv5-6: 加入路障僵尸，阳光减产 50%，4 波
##   Lv7-8: 加入铁桶僵尸，黑夜模式，5 波
##   Lv9+:  墓碑生成僵尸，6+ 波
## =============================================================================

# =============================================================================
# 关卡状态
# =============================================================================

## 当前关卡等级
var current_level: int = 1

## 已生成的僵尸总数
var total_zombies_spawned: int = 0

## 已击杀的僵尸总数
var total_zombies_killed: int = 0

## 剩余存活的僵尸数量
var zombies_remaining: int = 0

## 是否所有波次都已生成完毕
var all_waves_spawned: bool = false

## 当前关卡配置（包含波次和环境效果）
var level_config: Dictionary = {}

# =============================================================================
# 初始化
# =============================================================================

func _ready() -> void:
	EventBus.zombie_died.connect(_on_zombie_died)
	EventBus.zombie_spawned.connect(_on_zombie_spawned)

# =============================================================================
# 关卡初始化
# =============================================================================

## 设置关卡等级并生成配置
## level_index: 关卡编号（1-based）
func setup_level(level_index: int) -> void:
	current_level = level_index
	total_zombies_spawned = 0
	total_zombies_killed = 0
	all_waves_spawned = false
	_generate_level_config()


## 生成关卡配置（波次 + 环境效果）
func _generate_level_config() -> void:
	level_config = {
		"level": current_level,
		"waves": _generate_waves(),
		"environment": _get_environment_modifiers(),
	}


## 生成波次配置数组
## 波次数 = 2 + floor(当前关卡/2)，最多 8 波
## 僵尸总数 = 5 + 关卡×2 × 难度倍率
func _generate_waves() -> Array:
	var waves := []
	var num_waves := 2 + (current_level / 2)
	num_waves = min(num_waves, 8)

	var total_zombie_count := int(5 + current_level * 2 * RunData.zombie_count_multiplier)
	var zombies_per_wave := total_zombie_count / num_waves
	var remainder := total_zombie_count % num_waves

	for w in range(num_waves):
		var count := zombies_per_wave + (1 if w < remainder else 0)
		var wave := {
			"wave_index": w + 1,
			"zombie_count": count,
			"zombie_types": _get_zombie_types_for_wave(w + 1),
			"spawn_interval": max(3.0, 8.0 - current_level * 0.3),
			"delay_before_wave": 5.0 if w == 0 else 10.0
		}
		waves.append(wave)

	return waves


## 获取该波次可出现的僵尸类型
## 根据关卡等级逐步解锁更强力的僵尸
func _get_zombie_types_for_wave(_wave: int) -> Array:
	var types := ["basic"]

	if current_level >= 2:
		types.append("flag")    # 旗帜僵尸：速度快
	if current_level >= 3:
		types.append("cone")    # 路障僵尸：有护甲
	if current_level >= 5:
		types.append("bucket")  # 铁桶僵尸：高护甲

	return types


## 获取当前关卡的环境负面效果
func _get_environment_modifiers() -> Array:
	var modifiers := []

	if current_level >= 3:
		modifiers.append("increased_zombie_types")
	if current_level >= 5:
		modifiers.append("reduced_sun_production")  # 阳光产量减半
	if current_level >= 7:
		modifiers.append("night_mode")              # 阳光降落减少
	if current_level >= 9:
		modifiers.append("grave_spawn")             # 墓碑生成僵尸

	return modifiers

# =============================================================================
# 查询接口
# =============================================================================

## 获取指定波次的配置
func get_wave_config(wave_index: int) -> Dictionary:
	if level_config.has("waves") and wave_index - 1 < level_config["waves"].size():
		return level_config["waves"][wave_index - 1]
	return {}


## 检查是否有指定的环境负面效果
func has_environment_modifier(modifier: String) -> bool:
	if level_config.has("environment"):
		return modifier in level_config["environment"]
	return false


## 检查是否还有更多波次
func has_more_waves() -> bool:
	if level_config.has("waves"):
		return current_wave_index() < level_config["waves"].size()
	return false


## 获取当前波次索引（1-based）
func current_wave_index() -> int:
	# 从已生成的波次推断
	var waves: Array = level_config.get("waves", [])
	if waves.is_empty():
		return 0
	return min(total_zombies_spawned, waves.size())

# =============================================================================
# 事件回调
# =============================================================================

func _on_zombie_died(_zombie: Node) -> void:
	total_zombies_killed += 1
	zombies_remaining -= 1
	if all_waves_spawned and zombies_remaining <= 0:
		EventBus.all_zombies_defeated.emit()


func _on_zombie_spawned(_zombie: Node) -> void:
	total_zombies_spawned += 1
	zombies_remaining += 1