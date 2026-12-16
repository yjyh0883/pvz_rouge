extends Resource
class_name PlantData

## =============================================================================
## 植物属性数据资源 (PlantData)
## =============================================================================
## 这是项目中所有植物的数据定义类。每个植物对应一个 .tres 资源文件，
## 存放在 resources/plants/ 目录下。添加新植物只需创建新的 .tres 文件，
## 无需修改任何代码，实现了完全的数据驱动设计。
##
## 使用方式：
##   1. 在 Godot 编辑器中右键 → 新建资源 → PlantData
##   2. 在检查器中填写各项属性
##   3. 保存到 resources/plants/ 目录
##   4. 游戏启动时 DataRegistry 会自动加载该目录下所有 .tres 文件
## =============================================================================

# =============================================================================
# 基础标识
# =============================================================================

## 植物唯一标识符，用于代码中引用，如 "peashooter"、"sunflower"
## 命名规范：小写英文，单词间用下划线分隔
@export var plant_id: String = ""

## 植物显示名称，在 UI 中展示给玩家
@export var plant_name: String = ""

## 植物描述文本，在卡片悬停或选择时显示
@export_multiline var description: String = ""

# =============================================================================
# 战斗属性
# =============================================================================

## 植物最大生命值。当生命值归零时植物死亡。
## 坚果墙类植物应设置较高值（如 400）。
@export var max_health: float = 100.0

## 攻击力。每次攻击对僵尸造成的伤害值。
## 非攻击型植物（如向日葵、坚果墙）设为 0。
@export var attack_damage: float = 20.0

## 攻击冷却时间（秒）。两次攻击之间的最小间隔。
## 值越小攻击越快。受攻速强化影响。
@export var attack_cooldown: float = 1.5

## 攻击范围（像素）。植物能检测到僵尸的最大距离。
## 豌豆射手类通常设置较大值（如 500），近战类可设为 0。
@export var attack_range: float = 400.0

# =============================================================================
# 经济属性
# =============================================================================

## 阳光费用。放置该植物需要消耗的阳光数量。
## 受费用强化影响（可减少）。
@export var sun_cost: int = 100

## 冷却时间（秒）。放置后到可再次放置的等待时间。
## 强力植物的冷却时间应更长以保持平衡。
@export var cooldown_time: float = 7.5

# =============================================================================
# 分类与外观
# =============================================================================

## 植物类型，决定行为逻辑：
##   "attacker"  - 攻击型：定期向僵尸发射子弹
##   "defender"  - 防御型：高血量，阻挡僵尸前进
##   "producer"  - 生产型：定期产生阳光资源
##   "bomber"    - 爆炸型：放置后延迟爆炸，造成范围伤害
@export var plant_type: String = "attacker"

## 子弹场景路径。攻击型植物发射的子弹预制体。
## 例如："res://scenes/projectile/pea.tscn"
## 非攻击型植物留空。
@export var projectile_scene: String = ""

## 原型显示颜色。在缺少美术素材时，用此颜色绘制矩形表示植物。
## 获得正式素材后可替换为 Sprite2D。
@export var color: Color = Color.WHITE

## 肉鸽标签与主题配置
@export var tags: Array[String] = []
@export var theme_tags: Array[String] = ["common"]
@export var shop_price: int = 28
@export var rarity: String = "common"

# =============================================================================
# 特殊属性（仅特定植物类型使用）
# =============================================================================

## ---------- 生产型专属 ----------
## 每次生产的阳光数量（仅 sunflower 等生产型植物使用）
@export var sun_production: int = 0

## 阳光生产间隔（秒）。每隔此时间生产一次阳光。
@export var sun_production_interval: float = 0.0

## ---------- 爆炸型专属 ----------
## 爆炸伤害值（仅 cherry_bomb 等爆炸型植物使用）
@export var explosion_damage: float = 0.0

## 爆炸范围（像素）。爆炸影响半径。
@export var explosion_range: float = 0.0

## ---------- 减速型专属 ----------
## 减速效果系数（0.0 ~ 1.0）。仅 snow_pea 等减速型植物使用。
## 0.5 表示减速 50%（僵尸移速减半）。
@export var slow_effect: float = 0.0

## ---------- 扩充机制字段（双发/三线/爆炸模式/阳光成长） ----------
@export var shots_per_burst: int = 1
@export var multi_lane: bool = false
@export var bomber_mode: String = "area"
@export var grow_time: float = 0.0
@export var grown_sun_production: int = 0

## ---------- 多槽位格子 / 紫卡升级 / 地形位掩码 / 抛物线投掷 ----------
@export var cell_slot: String = "main"
@export var upgrade_from: String = ""
@export_flags("Grass:1", "Water:2", "Ice:4", "Grave:8", "Power:16", "Sun:32", "Lava:64", "Carrier:128") var terrain_mask: int = 0
@export var lobbed_projectile: bool = false


## 获取经过 6 维属性与阶数/经验强化后的实际属性值
func get_effective_stat(stat: String, star: int = 1, terrain: int = 0, exp: int = 0) -> float:
	return StatPipeline.get_plant_stat(self, stat, star, terrain, exp)
