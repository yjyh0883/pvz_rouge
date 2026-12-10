extends Node2D
class_name GameManager

## =============================================================================
## 游戏主控制器 (GameManager)
## 战斗场景全局管理：状态机、阳光资源、植物放置、波次控制、界面切换
## 依赖：DataRegistry / GridManager / ZombieSpawner / LevelManager / HUD
## =============================================================================

# 游戏状态枚举
enum GameState { READY, PLAYING, PAUSED, WAVE_CLEAR, LEVEL_COMPLETE, GAME_OVER }

## 当前游戏状态
var game_state: GameState = GameState.READY
## 当前阳光数量（初始 150）
var current_sun: int = 150
## 阳光上限
var max_sun: int = 9990
## 当前波次索引（从 1 开始）
var current_wave_index: int = 0
## 剩余生命数
var lives: int = 5
## 植物场景路径缓存（plant_id → scene_path）
var _plant_scene_cache: Dictionary = {}

@onready var background: TextureRect = $Background
@onready var grid_manager: GridManager = $GridManager
@onready var zombie_spawner: ZombieSpawner = $ZombieSpawner
@onready var level_manager: LevelManager = $LevelManager
@onready var hud: CanvasLayer = $HUD

func _ready() -> void:
	add_to_group("game_manager")
	_build_plant_scene_cache()
	_connect_signals()
	_init_subsystems()
	_start_level()


## 通过命名约定自动查找 scenes/plants/{plant_id}.tscn
func _build_plant_scene_cache() -> void:
	_plant_scene_cache.clear()
	for plant_id in DataRegistry.get_all_plant_ids():
		var scene_path := "res://scenes/plants/%s.tscn" % plant_id
		if ResourceLoader.exists(scene_path):
			_plant_scene_cache[plant_id] = scene_path
		else:
			push_warning("[GameManager] 未找到植物场景: %s" % scene_path)


func _connect_signals() -> void:
	EventBus.sun_collected.connect(_on_sun_collected)
	EventBus.zombie_died.connect(_on_zombie_died)
	EventBus.zombie_reached_house.connect(_on_zombie_reached_house)
	EventBus.all_zombies_defeated.connect(_on_all_zombies_defeated)
	EventBus.plant_placed.connect(_on_plant_placed_request)


func _init_subsystems() -> void:
	level_manager.setup_level(RunData.run_depth + 1)
	zombie_spawner.level_manager = level_manager
	if hud and hud.has_method("initialize"):
		hud.initialize(self)

# =============================================================================
# 关卡流程控制
# =============================================================================

func _start_level() -> void:
	game_state = GameState.PLAYING
	current_wave_index = 0
	current_sun = 150
	lives = 5
	RunData.apply_difficulty(RunData.run_depth)
	var is_low_sun := RunData.has_environment("low_sun")
	if background:
		background.texture = VisualAssets.get_texture(
			"res://assets/backgrounds/lawn_night.jpg" if is_low_sun else "res://assets/backgrounds/lawn_day.jpg"
		)
	if hud:
		if hud.has_method("update_lives"):
			hud.update_lives(lives)
		if hud.has_method("update_level_info"):
			hud.update_level_info(RunData.run_depth + 1, level_manager.get_total_waves(), is_low_sun)
	EventBus.sun_changed.emit(current_sun, 0)
	_start_next_wave()


func _start_next_wave() -> void:
	current_wave_index += 1
	EventBus.wave_started.emit(current_wave_index)
	if zombie_spawner and zombie_spawner.has_method("spawn_wave"):
		zombie_spawner.spawn_wave(current_wave_index)

# =============================================================================
# 事件回调
# =============================================================================

func _on_sun_collected(amount: int) -> void:
	current_sun = min(current_sun + amount, max_sun)
	EventBus.sun_changed.emit(current_sun, amount)


func _on_zombie_died(_zombie: Node) -> void:
	RunData.total_zombies_killed += 1


func _on_zombie_reached_house(_zombie: Node) -> void:
	lives -= 1
	if hud and hud.has_method("update_lives"):
		hud.update_lives(lives)
	if lives <= 0:
		_game_over(false)


func _on_all_zombies_defeated() -> void:
	game_state = GameState.WAVE_CLEAR
	EventBus.wave_cleared.emit(current_wave_index)
	# 用 GameManager 自己的波次计数器判断（LevelManager.current_wave_index 基于僵尸数不可靠）
	if current_wave_index < level_manager.get_total_waves():
		_start_next_wave()
	else:
		_level_complete()


func _level_complete() -> void:
	game_state = GameState.LEVEL_COMPLETE
	_show_reward_screen()


func _game_over(victory: bool) -> void:
	game_state = GameState.GAME_OVER
	_show_game_over_screen(victory)

# =============================================================================
# 界面切换
# =============================================================================

func _show_reward_screen() -> void:
	RunData.complete_pending_node()
	RunData.run_depth += 1
	game_state = GameState.READY
	get_tree().change_scene_to_file("res://scenes/ui/reward_select.tscn")


func _show_game_over_screen(victory: bool) -> void:
	var scene: PackedScene = load("res://scenes/ui/game_over.tscn")
	if scene:
		var screen: Node = scene.instantiate()
		screen.set("victory", victory)
		screen.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().paused = true
		get_tree().root.add_child(screen)

# =============================================================================
# 阳光资源管理
# =============================================================================

func can_afford_plant(cost: int) -> bool:
	return current_sun >= cost


func spend_sun(amount: int) -> bool:
	if current_sun < amount:
		return false
	current_sun -= amount
	EventBus.sun_changed.emit(current_sun, -amount)
	return true

# =============================================================================
# 植物放置逻辑
# =============================================================================

## 处理植物放置请求：校验状态 → 获取选中植物 → 检查阳光 → 实例化 → 放置
func _on_plant_placed_request(_plant: Node, grid_pos: Vector2i) -> void:
	if _plant != null:
		return
	if game_state != GameState.PLAYING:
		return

	var selected_id := ""
	if hud and hud.has_method("get_selected_plant"):
		selected_id = hud.get_selected_plant()
	if selected_id == "":
		return

	var pd := DataRegistry.get_plant(selected_id)
	if pd == null:
		push_warning("[GameManager] 未找到植物数据: %s" % selected_id)
		return

	if not can_afford_plant(pd.sun_cost):
		return
	if not spend_sun(pd.sun_cost):
		return

	var plant_scene := _get_plant_scene(selected_id)
	if plant_scene == null:
		push_warning("[GameManager] 未找到植物场景: %s" % selected_id)
		return

	var plant := plant_scene.instantiate() as PlantBase
	if plant.has_method("setup"):
		plant.setup(pd)

	if grid_manager.place_plant(plant, grid_pos.y, grid_pos.x):
		add_child(plant)
		RunData.total_plants_placed += 1
		if hud and hud.has_method("clear_selection"):
			hud.clear_selection()
	else:
		# 放置失败，退还阳光
		current_sun += pd.sun_cost
		EventBus.sun_changed.emit(current_sun, pd.sun_cost)
		plant.queue_free()


func _get_plant_scene(plant_id: String) -> PackedScene:
	if _plant_scene_cache.has(plant_id):
		return load(_plant_scene_cache[plant_id])
	return null
