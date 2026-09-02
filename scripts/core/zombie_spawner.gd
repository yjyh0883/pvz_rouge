extends Node
class_name ZombieSpawner

## =============================================================================
## 僵尸生成器 (ZombieSpawner)
## =============================================================================
## 负责按波次配置生成僵尸。每个波次从 LevelManager 获取配置，
## 包括僵尸类型、数量、生成间隔等。通过 DataRegistry 获取僵尸数据，
## 通过命名约定自动加载僵尸场景。
##
## 工作流程：
##   1. GameManager 调用 spawn_wave(wave_index) 开始一波
##   2. 从 LevelManager 获取波次配置（zombie_types, zombie_count, spawn_interval）
##   3. 在 _process() 中按间隔逐个生成僵尸
##   4. 每个僵尸随机选择行（row），从右侧屏幕外生成
##   5. 波次生成完毕，通知 LevelManager
## =============================================================================

# =============================================================================
# 生成状态
# =============================================================================

## 当前正在生成的波次索引
var current_wave: int = 0

## 当前波次需要生成的僵尸总数
var zombies_to_spawn: int = 0

## 已生成的僵尸数量
var zombies_spawned: int = 0

## 生成计时器（累计时间，用于控制间隔）
var spawn_timer: float = 0.0

## 生成间隔（秒），两个僵尸之间的最小时间间隔
var spawn_interval: float = 5.0

## 是否正在生成僵尸
var is_spawning: bool = false

## 波次延迟计时器（波次开始前的等待时间）
var wave_delay_timer: float = 0.0

## 是否在等待波次延迟
var is_waiting_for_wave: bool = false

# =============================================================================
# 依赖引用
# =============================================================================

## 关卡管理器引用（由 GameManager 设置）
var level_manager: LevelManager

## 僵尸场景缓存（zombie_id → PackedScene）
## 通过命名约定自动加载：scenes/zombies/{zombie_id}.tscn
var zombie_scenes: Dictionary = {}

# =============================================================================
# 初始化
# =============================================================================

func _ready() -> void:
	_build_zombie_scene_cache()
	EventBus.zombie_died.connect(_on_zombie_died)


## 自动构建僵尸场景缓存
## 从 DataRegistry 获取所有僵尸 ID，按命名约定加载场景
func _build_zombie_scene_cache() -> void:
	zombie_scenes.clear()
	var zombie_ids := DataRegistry.get_all_zombie_ids()
	for zombie_id in zombie_ids:
		var scene_path := "res://scenes/zombies/%s.tscn" % zombie_id
		if ResourceLoader.exists(scene_path):
			zombie_scenes[zombie_id] = load(scene_path)
		else:
			push_warning("[ZombieSpawner] 未找到僵尸场景: %s" % scene_path)

# =============================================================================
# 波次生成
# =============================================================================

## 开始生成一波僵尸
## wave_index: 波次编号（从 1 开始）
func spawn_wave(wave_index: int) -> void:
	if level_manager == null:
		push_warning("[ZombieSpawner] level_manager 未设置")
		return

	current_wave = wave_index
	var wave_config := level_manager.get_wave_config(wave_index)

	if wave_config.is_empty():
		# 没有更多波次配置
		if level_manager.all_waves_spawned:
			return
		level_manager.all_waves_spawned = true
		return

	# 读取波次配置
	zombies_to_spawn = wave_config.get("zombie_count", 5)
	zombies_spawned = 0
	spawn_interval = wave_config.get("spawn_interval", 5.0)
	wave_delay_timer = wave_config.get("delay_before_wave", 5.0)
	spawn_timer = 0.0
	is_waiting_for_wave = true
	is_spawning = true

	print("[ZombieSpawner] 波次 %d 开始，共 %d 个僵尸" % [wave_index, zombies_to_spawn])

# =============================================================================
# 每帧更新
# =============================================================================

func _process(delta: float) -> void:
	if not is_spawning:
		return

	# 波次延迟（给玩家准备时间）
	if is_waiting_for_wave:
		wave_delay_timer -= delta
		if wave_delay_timer <= 0:
			is_waiting_for_wave = false
			spawn_timer = 0.0
		return

	# 按间隔生成僵尸
	spawn_timer -= delta
	if spawn_timer <= 0:
		_spawn_zombie()
		spawn_timer = spawn_interval

		if zombies_spawned >= zombies_to_spawn:
			# 当前波次生成完毕
			if level_manager:
				level_manager.all_waves_spawned = true
			is_spawning = false

# =============================================================================
# 僵尸生成
# =============================================================================

## 生成单个僵尸
## 随机选择僵尸类型和行，从右侧屏幕外生成
func _spawn_zombie() -> void:
	var wave_config := level_manager.get_wave_config(current_wave)
	var zombie_types: Array = wave_config.get("zombie_types", ["basic"])

	# 根据难度筛选可用僵尸类型（排除 min_difficulty 过高的）
	var available_types: Array = []
	for type_id in zombie_types:
		var zd := DataRegistry.get_zombie(type_id)
		if zd and zd.min_difficulty <= RunData.difficulty_level:
			available_types.append(type_id)

	if available_types.is_empty():
		available_types = ["basic"]

	# 随机选择僵尸类型
	var type_id: String = available_types[randi() % available_types.size()]
	var scene: PackedScene = zombie_scenes.get(type_id)
	if scene == null:
		push_warning("[ZombieSpawner] 未找到僵尸场景: %s" % type_id)
		return

	# 实例化并设置僵尸
	var zombie := scene.instantiate() as ZombieBase
	var z_data := DataRegistry.get_zombie(type_id)
	if z_data and zombie.has_method("setup"):
		zombie.setup(z_data)

	# 随机选择行（0-4）
	zombie.row = randi() % GridManager.ROWS
	zombie.position = Vector2(
		1350,
		GridManager.GRID_START_Y + zombie.row * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	)

	get_parent().add_child(zombie)
	zombies_spawned += 1
	EventBus.zombie_spawned.emit(zombie)

# =============================================================================
# 事件回调
# =============================================================================

## 僵尸死亡时的回调
func _on_zombie_died(_zombie: Node) -> void:
	# 检查是否所有僵尸都已死亡
	if not is_spawning and _count_alive_zombies() == 0:
		EventBus.all_zombies_defeated.emit()


## 统计场景中存活的僵尸数量
func _count_alive_zombies() -> int:
	var count := 0
	var parent := get_parent()
	if parent:
		for child in parent.get_children():
			if child is ZombieBase:
				count += 1
	return count


## 检查是否还有更多波次
func has_more_waves() -> bool:
	if level_manager:
		return level_manager.has_more_waves()
	return false