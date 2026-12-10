extends Node2D
class_name GameManager

## 游戏主控制器 (GameManager)
## 10波土豆兄弟式战斗循环：主题/地图加载、天降阳光、铲子返还、星级种植、脑币吸取

enum GameState { READY, PLAYING, PAUSED, WAVE_CLEAR, LEVEL_COMPLETE, GAME_OVER }

var game_state: GameState = GameState.READY
var current_sun: int = 150
var max_sun: int = 9990
var lives: int = 5
var is_shovel_mode: bool = false
var sky_sun_interval: float = 11.0
var sky_sun_timer: float = 6.0
var brain_bonus_mult: float = 1.0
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
	_start_wave_battle()


func _build_plant_scene_cache() -> void:
	_plant_scene_cache.clear()
	for plant_id in DataRegistry.get_all_plant_ids():
		var scene_path := "res://scenes/plants/%s.tscn" % plant_id
		if ResourceLoader.exists(scene_path):
			_plant_scene_cache[plant_id] = scene_path


func _connect_signals() -> void:
	EventBus.sun_collected.connect(_on_sun_collected)
	EventBus.zombie_died.connect(_on_zombie_died)
	EventBus.zombie_reached_house.connect(_on_zombie_reached_house)
	EventBus.all_zombies_defeated.connect(_on_all_zombies_defeated)
	EventBus.plant_placed.connect(_on_plant_placed_request)


func _start_wave_battle() -> void:
	game_state = GameState.PLAYING
	lives = 5
	is_shovel_mode = false

	var theme := DataRegistry.get_theme(RunData.selected_theme_id)
	var map_id := theme.battle_map_id if theme else "frontyard_standard"
	var map_data := DataRegistry.get_battle_map(map_id)
	var wave_mod := RunData.next_wave_mod

	VisualAssets.set_active_theme(RunData.selected_theme_id)
	if background and theme:
		background.texture = VisualAssets.get_texture(theme.background_path)
		background.modulate = theme.ambient_tint
	grid_manager.apply_battle_map(map_data, wave_mod)

	sky_sun_interval = map_data.sky_sun_interval if map_data else (theme.sky_sun_interval if theme else 11.0)
	sky_sun_timer = 5.0
	brain_bonus_mult = (map_data.brain_bonus_mult if map_data else 1.0) * float(wave_mod.get("brain_mult", 1.0))

	var totals := StatPipeline.get_total_stats()
	var eff := 1.0 + float(totals["sun_efficiency"])
	current_sun = maxi(50, int(round(150.0 * eff)) + RunData.starting_sun_bonus)

	if hud:
		if hud.has_method("initialize"):
			hud.initialize(self)
		if hud.has_method("update_lives"):
			hud.update_lives(lives)
		if hud.has_method("update_wave_hud"):
			hud.update_wave_hud(RunData.current_wave, RunData.max_waves, theme, wave_mod)

	EventBus.sun_changed.emit(current_sun, 0)
	EventBus.brain_changed.emit(RunData.brains, 0)
	EventBus.wave_started.emit(RunData.current_wave)
	zombie_spawner.level_manager = level_manager
	zombie_spawner.start_brotato_wave(RunData.current_wave, theme, wave_mod)


func _process(delta: float) -> void:
	if game_state != GameState.PLAYING or sky_sun_interval <= 0.0:
		return
	sky_sun_timer -= delta
	if sky_sun_timer <= 0.0:
		sky_sun_timer = sky_sun_interval
		_spawn_sky_sun()


func _spawn_sky_sun() -> void:
	var sun_ps: PackedScene = load("res://scenes/effects/sun.tscn")
	if sun_ps == null:
		return
	var sun := sun_ps.instantiate() as Sun
	sun.position = Vector2(randf_range(220.0, 980.0), 84.0)
	var eff := 1.0 + float(StatPipeline.get_total_stats()["sun_efficiency"])
	sun.sun_amount = maxi(15, int(round(25.0 * eff)))
	add_child(sun)


func _on_sun_collected(amount: int) -> void:
	current_sun = mini(current_sun + amount, max_sun)
	RunData.total_sun_collected += amount
	EventBus.sun_changed.emit(current_sun, amount)


func _on_zombie_died(zombie: Node) -> void:
	RunData.total_zombies_killed += 1
	if zombie is ZombieBase:
		var zb := zombie as ZombieBase
		var base_drop := zb.zombie_data.brain_drop if zb.zombie_data else 8
		var drop_val := maxi(3, int(round(float(base_drop) * (3.0 if zb.is_golden else 1.0) * brain_bonus_mult)))
		_spawn_brain_drop(zb.position, drop_val)


func _spawn_brain_drop(pos: Vector2, amount: int) -> void:
	var ps: PackedScene = load("res://scenes/effects/brain_drop.tscn")
	if ps == null:
		RunData.add_brains(amount)
		return
	var drop := ps.instantiate() as BrainDrop
	drop.position = pos
	drop.brain_amount = amount
	add_child(drop)


func _on_zombie_reached_house(_zombie: Node) -> void:
	lives -= 1
	if hud and hud.has_method("update_lives"):
		hud.update_lives(lives)
	if lives <= 0:
		_game_over(false)


func _on_all_zombies_defeated() -> void:
	if game_state != GameState.PLAYING:
		return
	game_state = GameState.WAVE_CLEAR
	EventBus.wave_cleared.emit(RunData.current_wave)
	_finish_wave_and_transition()


func _finish_wave_and_transition() -> void:
	# 全屏吸取地上未捡起的脑币
	for drop in get_tree().get_nodes_in_group("brain_drops"):
		if is_instance_valid(drop) and drop.has_method("collect"):
			drop.collect()

	# 结算收获属性奖励 + 词条奖励
	var harvest := int(round(float(StatPipeline.get_total_stats()["harvesting"])))
	var wave_clear_bonus := 12 + RunData.current_wave * 4 + harvest
	RunData.add_brains(wave_clear_bonus)
	if str(RunData.next_wave_mod.get("id", "")) == "grave_ambush":
		RunData.free_rerolls += 1

	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree():
		return

	if RunData.current_wave >= RunData.max_waves:
		SaveService.record_run(true)
		RunData.last_run_victory = true
		get_tree().change_scene_to_file("res://scenes/ui/game_over.tscn")
	else:
		RunData.current_wave += 1
		RunData.next_wave_mod = ShopService.roll_wave_mod(RunData.current_wave, RunData.selected_theme_id)
		get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")


func _game_over(victory: bool) -> void:
	if game_state == GameState.GAME_OVER:
		return
	game_state = GameState.GAME_OVER
	SaveService.record_run(victory)
	var scene: PackedScene = load("res://scenes/ui/game_over.tscn")
	if scene:
		var screen: Node = scene.instantiate()
		screen.set("victory", victory)
		screen.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().paused = true
		get_tree().root.add_child(screen)


func set_shovel_mode(enabled: bool) -> void:
	is_shovel_mode = enabled


func shovel_plant_at(grid_pos: Vector2i) -> void:
	if game_state != GameState.PLAYING:
		return
	var plant := grid_manager.get_plant_at(grid_pos.y, grid_pos.x)
	if plant == null or not is_instance_valid(plant):
		return
	var refund := 25
	if plant is PlantBase and plant.plant_data:
		refund = maxi(10, int(round(StatPipeline.get_plant_stat(plant.plant_data, "sun_cost", plant.star_level) * 0.5)))
	grid_manager.remove_plant(grid_pos.y, grid_pos.x)
	plant.queue_free()
	current_sun = mini(current_sun + refund, max_sun)
	EventBus.sun_changed.emit(current_sun, refund)
	is_shovel_mode = false
	if hud and hud.has_method("set_shovel_active"):
		hud.set_shovel_active(false)


func can_afford_plant(cost: int) -> bool:
	return current_sun >= cost


func spend_sun(amount: int) -> bool:
	if current_sun < amount:
		return false
	current_sun -= amount
	EventBus.sun_changed.emit(current_sun, -amount)
	return true


func _on_plant_placed_request(_plant: Node, grid_pos: Vector2i) -> void:
	if _plant != null or game_state != GameState.PLAYING:
		return
	if is_shovel_mode:
		shovel_plant_at(grid_pos)
		return

	var slot_idx: int = hud.get_selected_slot() if hud and hud.has_method("get_selected_slot") else -1
	if slot_idx < 0 or slot_idx >= RunData.deck.size():
		return
	var slot: Dictionary = RunData.deck[slot_idx]
	var selected_id := str(slot["plant_id"])
	var star := int(slot["star"])
	var pd := DataRegistry.get_plant(selected_id)
	if pd == null:
		return

	var terrain := grid_manager.get_terrain_at(grid_pos.y, grid_pos.x)
	if not grid_manager.can_place_at(grid_pos.y, grid_pos.x, pd):
		return
	var eff_cost := int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star, terrain)))
	if not spend_sun(eff_cost):
		return

	var plant_scene := _get_plant_scene(selected_id)
	if plant_scene == null:
		current_sun += eff_cost
		EventBus.sun_changed.emit(current_sun, eff_cost)
		return

	var plant := plant_scene.instantiate() as PlantBase
	plant.setup(pd, star, terrain)
	if grid_manager.place_plant(plant, grid_pos.y, grid_pos.x):
		add_child(plant)
		RunData.total_plants_placed += 1
		var eff_cd := StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain)
		if hud and hud.has_method("start_card_cooldown"):
			hud.start_card_cooldown(slot_idx, eff_cd)
		if hud and hud.has_method("clear_selection"):
			hud.clear_selection()
	else:
		current_sun += eff_cost
		EventBus.sun_changed.emit(current_sun, eff_cost)
		plant.queue_free()


func _get_plant_scene(plant_id: String) -> PackedScene:
	return load(_plant_scene_cache[plant_id]) if _plant_scene_cache.has(plant_id) else null
