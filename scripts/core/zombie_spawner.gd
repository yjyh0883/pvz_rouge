extends Node
class_name ZombieSpawner

## =============================================================================
## 僵尸生成器 (ZombieSpawner)
## 按波次配置生成僵尸，僵尸类型由难度表权重决定
## =============================================================================

var current_wave: int = 0
var zombies_to_spawn: int = 0
var zombies_spawned: int = 0
var spawn_timer: float = 0.0
var spawn_interval: float = 5.0
var is_spawning: bool = false
var wave_delay_timer: float = 0.0
var is_waiting_for_wave: bool = false

var level_manager: LevelManager
var zombie_scenes: Dictionary = {}

func _ready() -> void:
	_build_zombie_scene_cache()
	EventBus.zombie_died.connect(_on_zombie_died)


func _build_zombie_scene_cache() -> void:
	zombie_scenes.clear()
	for zombie_id in DataRegistry.get_all_zombie_ids():
		var scene_path := "res://scenes/zombies/%s.tscn" % zombie_id
		if ResourceLoader.exists(scene_path):
			zombie_scenes[zombie_id] = load(scene_path)
		else:
			push_warning("[ZombieSpawner] 未找到僵尸场景: %s" % scene_path)

# =============================================================================
# 波次生成
# =============================================================================

func spawn_wave(wave_index: int) -> void:
	if level_manager == null:
		push_warning("[ZombieSpawner] level_manager 未设置")
		return

	current_wave = wave_index
	level_manager.all_waves_spawned = false
	var wave_config := level_manager.get_wave_config(wave_index)

	if wave_config.is_empty():
		if level_manager.all_waves_spawned:
			return
		level_manager.all_waves_spawned = true
		return

	zombies_to_spawn = wave_config.get("zombie_count", 5)
	zombies_spawned = 0
	spawn_interval = wave_config.get("spawn_interval", 5.0)
	wave_delay_timer = wave_config.get("delay_before_wave", 5.0)
	spawn_timer = 0.0
	is_waiting_for_wave = true
	is_spawning = true
	print("[ZombieSpawner] 波次 %d 开始，共 %d 个僵尸" % [wave_index, zombies_to_spawn])


func _process(delta: float) -> void:
	if not is_spawning:
		return
	if is_waiting_for_wave:
		wave_delay_timer -= delta
		if wave_delay_timer <= 0:
			is_waiting_for_wave = false
			spawn_timer = 0.0
		return

	spawn_timer -= delta
	if spawn_timer <= 0:
		_spawn_zombie()
		spawn_timer = spawn_interval
		if zombies_spawned >= zombies_to_spawn:
			if level_manager:
				level_manager.all_waves_spawned = true
			is_spawning = false

# =============================================================================
# 僵尸生成（权重随机）
# =============================================================================

func _spawn_zombie() -> void:
	var wave_config := level_manager.get_wave_config(current_wave)
	var weights: Dictionary = wave_config.get("zombie_weights", {"basic": 100})

	var type_id := _pick_weighted_zombie(weights)
	var scene: PackedScene = zombie_scenes.get(type_id)
	if scene == null:
		push_warning("[ZombieSpawner] 未找到僵尸场景: %s" % type_id)
		return

	var zombie := scene.instantiate() as ZombieBase
	var z_data := DataRegistry.get_zombie(type_id)
	if z_data and zombie.has_method("setup"):
		zombie.setup(z_data)

	zombie.row = randi() % GridManager.ROWS
	zombie.position = Vector2(
		1350,
		GridManager.GRID_START_Y + zombie.row * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	)
	get_parent().add_child(zombie)
	zombies_spawned += 1
	EventBus.zombie_spawned.emit(zombie)


## 按权重随机选择僵尸 ID
func _pick_weighted_zombie(weights: Dictionary) -> String:
	var total := 0
	for key in weights:
		total += int(weights[key])
	if total <= 0:
		return "basic"
	var roll := randi() % total
	var cumulative := 0
	for key in weights:
		cumulative += int(weights[key])
		if roll < cumulative:
			return key
	return "basic"

# =============================================================================
# 事件回调
# =============================================================================

func _on_zombie_died(_zombie: Node) -> void:
	if not is_spawning and _count_alive_zombies() == 0:
		EventBus.all_zombies_defeated.emit()


func _count_alive_zombies() -> int:
	var count := 0
	var parent := get_parent()
	if parent:
		for child in parent.get_children():
			if child is ZombieBase and child.is_active:
				count += 1
	return count


func has_more_waves() -> bool:
	if level_manager:
		return level_manager.has_more_waves()
	return false
