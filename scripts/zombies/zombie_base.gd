extends Node2D
class_name ZombieBase

## =============================================================================
## 僵尸基类 (ZombieBase)
## =============================================================================
## 所有僵尸的父类，定义了僵尸通用的属性和行为。
##
## 核心功能：
##   - 移动系统：从右向左移动，受减速效果影响
##   - 攻击系统：碰到植物时停下啃食
##   - 生命值系统：分护甲和血量两层，护甲先被打碎
##   - 减速系统：被冰豌豆命中后移速降低
##   - 到达检测：僵尸到达最左侧时触发扣减生命
##
## 添加新僵尸步骤：
##   1. 创建子类脚本（如 flag_zombie.gd），继承 ZombieBase
##   2. 创建场景（flag_zombie.tscn），根节点挂载子类脚本
##   3. 在 resources/zombies/ 目录创建对应的 .tres 数据文件
##   4. 如需特殊行为，重写 _process_movement() 等方法
## =============================================================================

# =============================================================================
# 属性
# =============================================================================

## 僵尸配置数据（从 DataRegistry 获取的 ZombieData 资源）
var zombie_data: ZombieData

## 当前生命值（不包含护甲）
var current_health: float = 100.0

## 当前护甲生命值（护甲被打碎后为 0）
var current_armor_health: float = 0.0

## 移动速度（像素/秒），受难度倍率和减速效果影响
var speed: float = 40.0

## 僵尸所在行（0-4，共 5 行）
var row: int = 0

## 是否处于激活状态（死亡后设为 false）
var is_active: bool = true

## 是否正在啃食植物
var is_eating: bool = false

## 攻击计时器（累计时间，用于控制啃食频率）
var attack_timer: float = 0.0

## 当前啃食目标（植物引用）
var current_target: Node = null

# =============================================================================
# 减速效果
# =============================================================================

## 是否处于减速状态
var is_slowed: bool = false

## 减速剩余时间（秒）
var slow_timer: float = 0.0

## 减速比例（0.0-1.0），0.5 表示减速 50%
var slow_amount: float = 0.0

# =============================================================================
# 子节点引用
# =============================================================================

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite_rect: ColorRect = $SpriteRect
@onready var label: Label = $Label

# =============================================================================
# 生命周期
# =============================================================================

func _ready() -> void:
	# 将僵尸加入 "zombies" 组，方便全局查找
	add_to_group("zombies")
	if zombie_data != null:
		_setup_visuals()


## 初始化僵尸数据
## z_data: 从 DataRegistry 获取的 ZombieData 资源
func setup(z_data: ZombieData) -> void:
	zombie_data = z_data
	if is_inside_tree():
		_setup_visuals()


## 设置僵尸外观（原型阶段使用矩形+文字）
func _setup_visuals() -> void:
	if zombie_data == null:
		return
	# 应用难度倍率后的实际属性
	current_health = zombie_data.get_effective_health()
	speed = zombie_data.get_effective_speed()
	sprite_rect.position = Vector2(-25, -70)
	sprite_rect.color = zombie_data.color
	label.position = Vector2(-25, -70)
	label.text = zombie_data.zombie_name
	health_bar.position = Vector2(-25, -80)
	if zombie_data.is_armored:
		current_armor_health = zombie_data.armor_health * RunData.zombie_hp_multiplier
	_update_health_bar()

# =============================================================================
# 生命值系统
# =============================================================================

## 更新生命值条显示
func _update_health_bar() -> void:
	if health_bar:
		var total_max := zombie_data.max_health + zombie_data.armor_health
		var total_current := current_health + current_armor_health
		health_bar.max_value = total_max * RunData.zombie_hp_multiplier
		health_bar.value = total_current
		health_bar.visible = total_current < total_max * RunData.zombie_hp_multiplier


## 受到伤害
## 伤害先作用于护甲（如果有），护甲破碎后余伤作用于血量
## amount: 伤害值
func take_damage(amount: float) -> void:
	EventBus.zombie_damaged.emit(self, amount)

	# 先扣护甲
	if current_armor_health > 0:
		current_armor_health -= amount
		if current_armor_health <= 0:
			# 护甲被击破，余伤转移到血量
			amount = -current_armor_health
			current_armor_health = 0
			zombie_data.is_armored = false
			# 护甲破碎后恢复原始外观颜色
			if zombie_data.zombie_id == "cone":
				sprite_rect.color = Color(0.45, 0.35, 0.25)
			elif zombie_data.zombie_id == "bucket":
				sprite_rect.color = Color(0.45, 0.35, 0.25)
		else:
			amount = 0  # 护甲完全吸收

	# 扣血量
	if amount > 0:
		current_health -= amount

	_update_health_bar()

	if current_health <= 0:
		die()


## 僵尸死亡
func die() -> void:
	is_active = false
	EventBus.zombie_died.emit(self)
	queue_free()

# =============================================================================
# 减速系统
# =============================================================================

## 施加减速效果
## amount: 减速比例（0.0-1.0），0.5 表示减速 50%
## duration: 减速持续时间（秒）
func apply_slow(amount: float, duration: float) -> void:
	is_slowed = true
	slow_amount = amount
	slow_timer = duration


## 获取僵尸所在行
func get_row() -> int:
	return row

# =============================================================================
# 每帧更新
# =============================================================================

func _process(delta: float) -> void:
	if not is_active:
		return
	_process_slow(delta)
	_process_movement(delta)


## 处理减速效果的计时与视觉效果
func _process_slow(delta: float) -> void:
	if is_slowed:
		slow_timer -= delta
		if slow_timer <= 0:
			# 减速效果结束
			is_slowed = false
			slow_amount = 0.0
			sprite_rect.modulate = Color.WHITE
		else:
			# 减速状态下的蓝色调外观
			sprite_rect.modulate = Color(0.6, 0.8, 1.0)

# =============================================================================
# 移动与碰撞
# =============================================================================

## 移动逻辑：向右移动，碰到植物则停下啃食
func _process_movement(delta: float) -> void:
	if is_eating:
		_attack_plant(delta)
		return

	# 应用减速效果
	var effective_speed := speed
	if is_slowed:
		effective_speed *= (1.0 - slow_amount)

	# 向左移动
	position.x -= effective_speed * delta

	# 检查是否到达左侧（玩家基地）
	if position.x <= 40:
		_reach_house()

	# 检查是否碰到植物
	_check_plant_collision()


## 检查与植物的碰撞
## 如果僵尸位置与植物位置重叠，开始啃食
func _check_plant_collision() -> void:
	var grid := _get_grid_manager()
	if grid == null:
		return

	# 计算当前列位置
	var col := int((position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x)
	var plant := grid.get_plant_at(row, col)

	if plant != null and is_instance_valid(plant) and plant.is_active:
		# 距离检查：50 像素内视为接触
		var dist := position.distance_to(plant.position)
		if dist < 50:
			is_eating = true
			current_target = plant
			attack_timer = zombie_data.attack_cooldown

# =============================================================================
# 攻击系统
# =============================================================================

## 攻击植物（啃食）
## 按攻击间隔对植物造成伤害，植物死亡后恢复移动
func _attack_plant(delta: float) -> void:
	if current_target == null or not is_instance_valid(current_target):
		is_eating = false
		current_target = null
		return

	attack_timer -= delta
	if attack_timer <= 0:
		attack_timer = zombie_data.attack_cooldown
		current_target.take_damage(zombie_data.attack_damage)
		# 目标死亡后恢复移动
		if not is_instance_valid(current_target) or not current_target.is_active:
			is_eating = false
			current_target = null


## 僵尸到达玩家基地
## 触发扣减生命，僵尸销毁
func _reach_house() -> void:
	is_active = false
	EventBus.zombie_reached_house.emit(self)
	queue_free()

# =============================================================================
# 工具方法
# =============================================================================

## 查找场景中的 GridManager 实例
func _get_grid_manager() -> GridManager:
	var parent := get_parent()
	while parent:
		if parent is GridManager:
			return parent
		parent = parent.get_parent()
	return null