extends Node2D
class_name PlantBase

## =============================================================================
## 植物基类 (PlantBase)
## =============================================================================
## 所有植物的父类，定义了植物通用的属性和行为。具体的植物子类
## （如 Peashooter、Sunflower）只需重写 _attack_process() 实现各自逻辑。
##
## 核心功能：
##   - 生命周期管理：setup() → _ready() → 每帧 _attack_process() → die()
##   - 生命值系统：接收伤害，更新血条，死亡时自动从网格移除
##   - 强化系统：通过 get_effective_stat() 获取经过肉鸽强化的属性
##   - 视觉效果：原型阶段使用 ColorRect + Label 显示
##
## 添加新植物步骤：
##   1. 创建子类脚本（如 my_plant.gd），继承 PlantBase
##   2. 重写 _attack_process(delta) 实现攻击/生产逻辑
##   3. 创建场景（my_plant.tscn），根节点挂载子类脚本
##   4. 在 resources/plants/ 目录创建对应的 .tres 数据文件
##   5. 在 DataRegistry 中 plant_id 会自动映射到场景路径
## =============================================================================

# =============================================================================
# 属性
# =============================================================================

## 植物配置数据（从 DataRegistry 获取的 PlantData 资源）
var plant_data: PlantData

## 植物在网格中的位置（行, 列）
var grid_pos: Vector2i = Vector2i.ZERO

## 当前生命值
var current_health: float = 100.0

## 攻击/生产计时器（累计时间，用于控制冷却）
var attack_timer: float = 0.0

## 是否处于激活状态（死亡后设为 false）
var is_active: bool = true

# =============================================================================
# 子节点引用
# =============================================================================

## 生命值显示条
@onready var health_bar: ProgressBar = $HealthBar

## 颜色矩形（原型阶段的视觉表示，替换为 Sprite2D 后可移除）
@onready var sprite_rect: ColorRect = $SpriteRect

## 名称标签（原型阶段显示植物名称，替换素材后可移除）
@onready var label: Label = $Label

# =============================================================================
# 生命周期
# =============================================================================

func _ready() -> void:
	if plant_data != null:
		_setup_visuals()


## 初始化植物数据
## 在场景实例化后、添加到场景树前调用
## pp_data: 从 DataRegistry 获取的 PlantData 资源
func setup(pp_data: PlantData) -> void:
	plant_data = pp_data
	if is_inside_tree():
		_setup_visuals()


## 设置植物外观（原型阶段使用矩形+文字）
## 获得正式美术素材后，可改为加载 Sprite2D 和动画
func _setup_visuals() -> void:
	current_health = plant_data.max_health
	if sprite_rect:
		sprite_rect.position = Vector2(-30, -70)
		sprite_rect.color = plant_data.color
	if label:
		label.position = Vector2(-30, -70)
		label.text = plant_data.plant_name
	if health_bar:
		health_bar.position = Vector2(-30, -80)
	_update_health_bar()

# =============================================================================
# 生命值系统
# =============================================================================

## 更新生命值条的显示
func _update_health_bar() -> void:
	if health_bar:
		health_bar.max_value = plant_data.max_health
		health_bar.value = current_health
		# 只在受伤时显示血条
		health_bar.visible = current_health < plant_data.max_health


## 受到伤害
## amount: 伤害值
func take_damage(amount: float) -> void:
	current_health -= amount
	if health_bar:
		health_bar.position = Vector2(-30, -80)
	_update_health_bar()
	EventBus.plant_damaged.emit(self, amount)
	if current_health <= 0:
		die()


## 植物死亡：从网格中移除并销毁
func die() -> void:
	is_active = false
	EventBus.plant_died.emit(self)
	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x)
	queue_free()

# =============================================================================
# 强化系统
# =============================================================================

## 获取经过肉鸽强化后的实际属性值
## 例如：基础攻击力 20 × 强化倍率 1.2 = 实际攻击力 24
func get_effective_stat(stat: String) -> float:
	if plant_data == null:
		return 0.0
	return plant_data.get_effective_stat(stat)

# =============================================================================
# 工具方法
# =============================================================================

## 查找场景中的 GridManager 实例
## 向上遍历场景树，直到找到 GridManager 类型的节点
func _get_grid_manager() -> GridManager:
	var parent := get_parent()
	while parent:
		if parent is GridManager:
			return parent
		parent = parent.get_parent()
	return null

# =============================================================================
# 每帧更新（子类重写 _attack_process）
# =============================================================================

func _process(delta: float) -> void:
	if not is_active or plant_data == null:
		return
	_attack_process(delta)


## 攻击/生产逻辑（子类必须重写此方法）
## 不同类型的植物实现不同行为：
##   - attacker  类：检测僵尸 → 发射子弹
##   - producer  类：计时生产阳光
##   - defender  类：无主动行为，依靠高血量阻挡
##   - bomber    类：延迟后爆炸
func _attack_process(_delta: float) -> void:
	pass