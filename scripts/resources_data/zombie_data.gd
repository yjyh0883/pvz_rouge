extends Resource
class_name ZombieData

## =============================================================================
## 僵尸属性数据资源 (ZombieData)
## =============================================================================
## 所有僵尸的配置数据。每个僵尸类型对应一个 .tres 文件，
## 存放在 resources/zombies/ 目录下。
##
## 添加新僵尸步骤：
##   1. 创建新的 ZombieData .tres 文件
##   2. 在 resources/zombies/ 目录下保存
##   3. 创建对应的僵尸场景（继承 ZombieBase）
##   4. 在 zombie_spawner.gd 中注册场景映射
## =============================================================================

## 僵尸唯一标识符，如 "basic"、"cone"、"bucket"、"flag"
@export var zombie_id: String = ""

## 僵尸显示名称，在 UI 调试信息中展示
@export var zombie_name: String = ""

## 最大生命值（不含护甲）。受难度倍率影响。
@export var max_health: float = 100.0

## 基础移动速度（像素/秒）。受难度倍率和减速效果影响。
@export var speed: float = 40.0

## 对植物的攻击伤害。僵尸啃食植物时每攻击间隔造成的伤害。
@export var attack_damage: float = 10.0

## 攻击间隔（秒）。僵尸啃食植物的频率。
@export var attack_cooldown: float = 1.0

## 原型显示颜色。在缺少美术素材时用此颜色绘制矩形。
@export var color: Color = Color(0.5, 0.4, 0.3, 1)

## 击杀得分（预留，暂未使用）

## 最低出现难度等级。难度低于此值时不会生成该僵尸。
## 例如：bucket 僵尸 min_difficulty=3，前两关不出现。
@export var min_difficulty: int = 1

## 是否有护甲。有护甲的僵尸先扣护甲再扣血量。
@export var is_armored: bool = false

## 护甲生命值。护甲被打碎后外观改变，剩余伤害作用于主血量。
@export var armor_health: float = 0.0

## 威胁预算与主题变体配置（brain_drop 保留字段兼容只读旧配置）
@export var threat_cost: int = 10
@export var brain_drop: int = 8
@export var theme_tags: Array[String] = ["common"]
@export var trait_id: String = ""
@export var lane_affinity: String = "land"


## 获取基础生命值（倍率由 ZombieSpawner 注入）
func get_effective_health() -> float:
	return max_health


## 获取基础速度（倍率由 ZombieSpawner 注入）
func get_effective_speed() -> float:
	return speed