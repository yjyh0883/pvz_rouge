extends Node
class_name ZombieSpawner

## 僵尸生成器 (ZombieSpawner)
## 按威胁预算（threat_cost × theme.difficulty_scale × wave_mod）动态出怪

var current_wave: int = 1
var spawn_queue: Array[Dictionary] = []
var spawn_timer: float = 0.0
var spawn_interval: float = 2.6
var is_spawning: bool = false
var wave_delay_timer: float = 0.0
var is_waiting_for_wave: bool = false
var speed_mult: float = 1.0
var hp_mult: float = 1.0

## 本波是否处于"进行中"（已开波、尚未收口）
var wave_active: bool = false
## 本波是否已发出 all_zombies_defeated，防止重复触发
var clear_emitted: bool = false

var level_manager: LevelManager
var zombie_scenes: Dictionary = {}


func _ready() -> void:
	_build_zombie_scene_cache()
	EventBus.zombie_died.connect(_on_zombie_died)
	EventBus.zombie_reached_house.connect(_on_zombie_reached_house)


func _build_zombie_scene_cache() -> void:
	zombie_scenes.clear()
	for zombie_id in DataRegistry.get_all_zombie_ids():
		var scene_path := "res://scenes/zombies/%s.tscn" % zombie_id
		if ResourceLoader.exists(scene_path):
			zombie_scenes[zombie_id] = load(scene_path)


func start_brotato_wave(wave: int, theme: ThemeData, wave_mod: Dictionary) -> void:
	current_wave = wave
	spawn_queue.clear()
	var diff := theme.difficulty_scale if theme else 1.0
	var count_mult := float(wave_mod.get("count_mult", 1.0))
	speed_mult = float(wave_mod.get("speed_mult", 1.0)) * (1.0 + float(wave - 1) * 0.03)
	hp_mult = diff * (1.0 + float(wave - 1) * 0.14)

	var base_budget := 40.0 + float(wave - 1) * 32.0
	if wave == 5:
		base_budget *= 1.35
	elif wave >= RunData.max_waves:
		base_budget *= 1.65
	var budget := int(round(base_budget * diff * count_mult))

	var tags: Array[String] = theme.zombie_pool_tags if theme else ["common"]
	var max_threat := 14 if wave <= 1 else (18 if wave == 2 else (28 if wave <= 4 else 999))
	var pool := DataRegistry.query_zombies_by_tags(tags, max_threat)
	if pool.is_empty():
		pool = DataRegistry.query_zombies_by_tags(["common"], max_threat)

	while budget > 0 and pool.size() > 0:
		var zd: ZombieData = pool[randi() % pool.size()]
		spawn_queue.append({"id": zd.zombie_id, "golden": false})
		budget -= maxi(8, zd.threat_cost)

	if wave == 5:
		var theme_id := theme.theme_id if theme else "day_frontyard"
		var elite_id := "frost_bucket" if theme_id == "frostbite_cave" else ("newspaper" if theme_id == "mist_night" else "bucket")
		spawn_queue.append({"id": elite_id, "golden": false})

	if str(wave_mod.get("id", "")) == "treasure":
		spawn_queue.append({"id": "flag", "golden": true})
		spawn_queue.append({"id": "basic", "golden": true})

	if wave >= RunData.max_waves and theme:
		spawn_queue.append({"id": theme.boss_zombie_id, "golden": true, "boss": true})

	spawn_queue.shuffle()
	# 首波给足布阵时间（每波都是新场景、空草坪，2.5 秒根本来不及种）
	spawn_interval = 3.0 if wave <= 1 else maxf(0.85, 2.5 - float(wave) * 0.14)
	wave_delay_timer = 8.0 if wave <= 1 else 5.0
	spawn_timer = 0.0
	is_waiting_for_wave = true
	is_spawning = true
	wave_active = true
	clear_emitted = false


func spawn_wave(wave_index: int) -> void:
	start_brotato_wave(wave_index, DataRegistry.get_theme(RunData.selected_theme_id), RunData.next_wave_mod)


func _process(delta: float) -> void:
	if not wave_active or clear_emitted:
		return
	if is_spawning:
		if is_waiting_for_wave:
			wave_delay_timer -= delta
			if wave_delay_timer <= 0.0:
				is_waiting_for_wave = false
				spawn_timer = 0.0
			return

		spawn_timer -= delta
		if spawn_timer <= 0.0:
			if spawn_queue.size() > 0:
				_spawn_from_entry(spawn_queue.pop_back())
				spawn_timer = spawn_interval
			if spawn_queue.is_empty():
				is_spawning = false
		return

	# 出怪队列已空：每帧巡检存活数收口，
	# 这样无论僵尸是被打死、走进屋子还是被其他原因移除，都能正常结束波次
	_check_wave_cleared()


func _spawn_from_entry(entry: Dictionary) -> void:
	var type_id := str(entry.get("id", "basic"))
	var scene: PackedScene = zombie_scenes.get(type_id, zombie_scenes.get("basic"))
	if scene == null:
		return

	var zombie := scene.instantiate() as ZombieBase
	var z_data := DataRegistry.get_zombie(type_id)
	zombie.is_golden = bool(entry.get("golden", false))
	zombie.is_boss = bool(entry.get("boss", false))
	zombie.custom_hp_mult = hp_mult * (2.6 if zombie.is_boss else 1.0)
	zombie.custom_speed_mult = speed_mult
	if z_data:
		zombie.setup(z_data)

	zombie.row = randi() % GridManager.ROWS
	zombie.position = Vector2(
		1320.0,
		GridManager.GRID_START_Y + zombie.row * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	)
	get_parent().add_child(zombie)
	EventBus.zombie_spawned.emit(zombie)


func _on_zombie_died(_zombie: Node) -> void:
	_check_wave_cleared()


func _on_zombie_reached_house(_zombie: Node) -> void:
	_check_wave_cleared()


func _check_wave_cleared() -> void:
	if not wave_active or clear_emitted:
		return
	if is_spawning or is_waiting_for_wave or not spawn_queue.is_empty():
		return
	if _count_alive_zombies() > 0:
		return
	clear_emitted = true
	wave_active = false
	EventBus.all_zombies_defeated.emit()


func _count_alive_zombies() -> int:
	var count := 0
	var parent := get_parent()
	if parent:
		for child in parent.get_children():
			if child is ZombieBase and child.is_active:
				count += 1
	return count
