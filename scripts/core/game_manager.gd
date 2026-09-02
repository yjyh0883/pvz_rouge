extends Node2D
class_name GameManager

## =============================================================================
## 游戏主控制器 (GameManager)
## =============================================================================
## 战斗场景的全局管理模块，负责：
##   1. 游戏状态机（READY → PLAYING → WAVE_CLEAR → LEVEL_COMPLETE / GAME_OVER）
##   2. 阳光资源管理（获取、消费、UI 更新）
##   3. 植物放置逻辑（响应用户点击 → 校验 → 放置）
##   4. 波次控制（配合 ZombieSpawner 和 LevelManager）
##   5. 关卡完成/失败后的界面切换
##
## 依赖关系：
##   - DataRegistry: 获取植物/僵尸配置数据（自动加载单例）
##   - GridManager: 网格放置管理
##   - ZombieSpawner: 僵尸生成控制
##   - LevelManager: 关卡/波次配置
##   - HUD: 战斗 UI
## =============================================================================

# =============================================================================
# 游戏状态枚举
# =============================================================================
## READY          - 准备阶段（刚进入关卡，等待开始）
## PLAYING        - 战斗中（玩家可操作）
## PAUSED         - 暂停
## WAVE_CLEAR     - 一波结束（等待下一波）
## LEVEL_COMPLETE - 关卡完成（所有波次结束）
## GAME_OVER      - 游戏结束
enum GameState { READY, PLAYING, PAUSED, WAVE_CLEAR, LEVEL_COMPLETE, GAME_OVER }

# =============================================================================
# 运行时状态变量
# =============================================================================

## 当前游戏状态
var game_state: GameState = GameState.READY

## 当前阳光数量。玩家放置植物需要消耗阳光。
## 初始值 150，可通过向日葵生产或收集掉落阳光增加。
var current_sun: int = 150

## 阳光上限。防止阳光无限累积。
var max_sun: int = 9990

## 当前关卡数据（由 LevelManager 提供）
var current_level_data: Dictionary = {}

## 当前波次索引（从 1 开始）
var current_wave_index: int = 0

## 剩余生命数。僵尸到达最左侧时扣减，归零则游戏结束。
var lives: int = 5

## 植物场景路径映射表（plant_id → scene_path）
## 用于在放置植物时加载对应的场景预制体
## 添加新植物时，在此处注册场景路径即可
var _plant_scene_cache: Dictionary = {}

# =============================================================================
# 子节点引用
# =============================================================================

## 网格管理器：负责 5×9 的植物放置网格
@onready var grid_manager: GridManager = $GridManager

## 僵尸生成器：负责按波次生成僵尸
@onready var zombie_spawner: ZombieSpawner = $ZombieSpawner

## 关卡管理器：负责关卡配置和波次定义
@onready var level_manager: LevelManager = $LevelManager

## 战斗 HUD：显示阳光、波次、植物卡片等
@onready var hud: CanvasLayer = $HUD

# =============================================================================
# 初始化
# =============================================================================

func _ready() -> void:
	_build_plant_scene_cache()
	_connect_signals()
	_init_subsystems()
	_start_level()


## 构建植物场景路径缓存
## 通过命名约定自动查找：scenes/plants/{plant_id}.tscn
## 如果文件不存在则跳过，使用 ColorRect 作为默认显示
func _build_plant_scene_cache() -> void:
	_plant_scene_cache.clear()
	var plant_ids := DataRegistry.get_all_plant_ids()
	for plant_id in plant_ids:
		var scene_path := "res://scenes/plants/%s.tscn" % plant_id
		if ResourceLoader.exists(scene_path):
			_plant_scene_cache[plant_id] = scene_path
		else:
			push_warning("[GameManager] 未找到植物场景: %s" % scene_path)


## 连接全局事件信号
func _connect_signals() -> void:
	EventBus.sun_collected.connect(_on_sun_collected)
	EventBus.zombie_died.connect(_on_zombie_died)
	EventBus.zombie_reached_house.connect(_on_zombie_reached_house)
	EventBus.all_zombies_defeated.connect(_on_all_zombies_defeated)
	EventBus.plant_placed.connect(_on_plant_placed_request)


## 初始化子系统和 HUD
func _init_subsystems() -> void:
	# 关卡管理器：根据当前进度设置关卡
	level_manager.setup_level(RunData.current_level_index + 1)
	zombie_spawner.level_manager = level_manager

	# HUD 初始化：传入 self 引用以便 HUD 访问游戏管理器
	if hud and hud.has_method("initialize"):
		hud.initialize(self)

# =============================================================================
# 关卡流程控制
# =============================================================================

## 开始关卡：重置状态，开始第一波
func _start_level() -> void:
	game_state = GameState.PLAYING
	current_wave_index = 0
	current_sun = 150
	lives = 5
	EventBus.sun_changed.emit(current_sun, 0)
	EventBus.game_started.emit()
	_start_next_wave()


## 开始下一波僵尸
func _start_next_wave() -> void:
	current_wave_index += 1
	EventBus.wave_started.emit(current_wave_index)

	if zombie_spawner and zombie_spawner.has_method("spawn_wave"):
		zombie_spawner.spawn_wave(current_wave_index)

# =============================================================================
# 事件回调
# =============================================================================

## 收集阳光回调
func _on_sun_collected(amount: int) -> void:
	current_sun = min(current_sun + amount, max_sun)
	EventBus.sun_changed.emit(current_sun, amount)


## 僵尸死亡回调
func _on_zombie_died(_zombie: Node) -> void:
	RunData.total_zombies_killed += 1


## 僵尸到达房屋回调（扣减生命）
func _on_zombie_reached_house(_zombie: Node) -> void:
	lives -= 1
	if lives <= 0:
		_game_over(false)


## 所有僵尸被消灭回调
func _on_all_zombies_defeated() -> void:
	game_state = GameState.WAVE_CLEAR
	EventBus.wave_cleared.emit(current_wave_index)

	# 检查是否还有更多波次
	if zombie_spawner and zombie_spawner.has_method("has_more_waves"):
		if zombie_spawner.has_more_waves():
			_start_next_wave()
		else:
			_level_complete()
	else:
		_level_complete()


## 关卡完成：切换到奖励选择界面
func _level_complete() -> void:
	game_state = GameState.LEVEL_COMPLETE
	EventBus.level_completed.emit(current_level_data)
	_show_reward_screen()


## 游戏结束：切换到结果界面
func _game_over(victory: bool) -> void:
	game_state = GameState.GAME_OVER
	EventBus.game_over.emit(victory)
	_show_game_over_screen(victory)

# =============================================================================
# 界面切换
# =============================================================================

## 显示奖励选择界面
func _show_reward_screen() -> void:
	RunData.current_level_index += 1
	var reward_scene: PackedScene = load("res://scenes/ui/reward_select.tscn")
	if reward_scene:
		var reward_screen: Node = reward_scene.instantiate()
		get_tree().root.add_child(reward_screen)
		game_state = GameState.READY


## 显示游戏结束界面
func _show_game_over_screen(victory: bool) -> void:
	var scene: PackedScene = load("res://scenes/ui/game_over.tscn")
	if scene:
		var screen: Node = scene.instantiate()
		screen.set("victory", victory)
		get_tree().root.add_child(screen)

# =============================================================================
# 阳光资源管理
# =============================================================================

## 检查是否可以支付阳光费用
func can_afford_plant(cost: int) -> bool:
	return current_sun >= cost


## 消费阳光（返回是否成功）
func spend_sun(amount: int) -> bool:
	if current_sun < amount:
		return false
	current_sun -= amount
	EventBus.sun_changed.emit(current_sun, -amount)
	return true

# =============================================================================
# 数据查询接口（委托给 DataRegistry）
# =============================================================================

## 获取植物数据（从 DataRegistry 自动加载单例查询）
func get_plant_data(plant_id: String) -> PlantData:
	return DataRegistry.get_plant(plant_id)


## 获取僵尸数据
func get_zombie_data(zombie_id: String) -> ZombieData:
	return DataRegistry.get_zombie(zombie_id)

# =============================================================================
# 植物放置逻辑
# =============================================================================

## 处理植物放置请求（来自网格点击事件）
##
## 流程：
##   1. 检查游戏状态（只能在 PLAYING 状态放置）
##   2. 获取 HUD 中当前选中的植物 ID
##   3. 从 DataRegistry 获取植物配置数据
##   4. 检查阳光是否足够、是否可支付
##   5. 实例化植物场景并调用 setup() 初始化
##   6. 通过 GridManager 放置到网格
##   7. 消除 HUD 选择状态
func _on_plant_placed_request(_plant: Node, grid_pos: Vector2i) -> void:
	if game_state != GameState.PLAYING:
		return

	# 获取当前选中的植物
	var selected_id := ""
	if hud and hud.has_method("get_selected_plant"):
		selected_id = hud.get_selected_plant()

	if selected_id == "":
		return

	# 从 DataRegistry 获取植物数据
	var pd := get_plant_data(selected_id)
	if pd == null:
		push_warning("[GameManager] 未找到植物数据: %s" % selected_id)
		return

	# 检查阳光是否足够
	if not can_afford_plant(pd.sun_cost):
		return

	# 消费阳光
	if not spend_sun(pd.sun_cost):
		return

	# 加载并实例化植物场景
	var plant_scene := _get_plant_scene(selected_id)
	if plant_scene == null:
		push_warning("[GameManager] 未找到植物场景: %s" % selected_id)
		return

	var plant := plant_scene.instantiate() as PlantBase
	if plant.has_method("setup"):
		plant.setup(pd)

	# 放置到网格
	if grid_manager.place_plant(plant, grid_pos.y, grid_pos.x):
		add_child(plant)
		RunData.total_plants_placed += 1
		# 清除选择
		if hud and hud.has_method("clear_selection"):
			hud.clear_selection()


## 获取植物场景（从缓存中查找，不存在则回退到动态加载）
func _get_plant_scene(plant_id: String) -> PackedScene:
	if _plant_scene_cache.has(plant_id):
		return load(_plant_scene_cache[plant_id])
	return null