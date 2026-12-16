extends Node2D
class_name GameManager

## 游戏主控制器 (GameManager)
## 管理波次循环、地形、随机气候机制、顺滑点击/右键交互与手感反馈

enum GameState { READY, PLAYING, PAUSED, WAVE_CLEAR, LEVEL_COMPLETE, GAME_OVER }

var game_state: GameState = GameState.READY
var current_sun: int = 150
var max_sun: int = 9990
var lives: int = 5
var is_shovel_mode: bool = false
var sky_sun_interval: float = 11.0
var sky_sun_timer: float = 6.0
var _plant_scene_cache: Dictionary = {}

var environment_controller: EnvironmentController = null
var tactical_controller: TacticalController = null; var battle_camera: BattleCamera = null
var placement_preview: PlacementPreview = null; var wave_director: NodeWaveDirector = null; var brain_runtime: BrainTraitRuntime = null; var zen_tool_controller: ZenToolController = null

@onready var background: TextureRect = $Background
@onready var grid_manager: GridManager = $GridManager
@onready var zombie_spawner: ZombieSpawner = $ZombieSpawner
@onready var level_manager: LevelManager = $LevelManager
@onready var hud: CanvasLayer = $HUD


func _ready() -> void:
	add_to_group("game_manager")
	_ensure_fx_layers()
	_build_plant_scene_cache()
	_connect_signals()
	_start_wave_battle()


func _ensure_fx_layers() -> void:
	if environment_controller == null: environment_controller = EnvironmentController.new(); add_child(environment_controller)
	if tactical_controller == null: tactical_controller = TacticalController.new(); tactical_controller.game_manager = self; add_child(tactical_controller)
	if battle_camera == null: battle_camera = BattleCamera.new(); add_child(battle_camera)
	if placement_preview == null: placement_preview = PlacementPreview.new(); placement_preview.game_manager = self; add_child(placement_preview)
	if wave_director == null: wave_director = NodeWaveDirector.new(); add_child(wave_director)
	if brain_runtime == null: brain_runtime = BrainTraitRuntime.new(); brain_runtime.game_manager = self; add_child(brain_runtime)
	if zen_tool_controller == null: zen_tool_controller = ZenToolController.new(); zen_tool_controller.game_manager = self; add_child(zen_tool_controller)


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


func _start_wave_battle() -> void:
	game_state = GameState.PLAYING; FactorComposer.set_pause_factor(get_tree(), "pause_menu", false); FactorComposer.set_pause_factor(get_tree(), "game_over", false)
	lives = clampi(RunData.run_lives, 1, RunData.MAX_RUN_LIVES)
	RunData.wave_start_lives = lives
	RunData.wave_mowers_used = 0
	RunData.wave_yeti_gold = 0
	is_shovel_mode = false; BuildCombatEngine.reset_wave_counters()
	LawnMower.spawn_row_mowers(self, RunData.damaged_mower_rows, _on_mower_triggered); GardenRake.spawn_if_owned(self)

	var theme := DataRegistry.get_theme(RunData.selected_theme_id)
	var active_node := RunData.get_pending_map_node()
	var wave_mod := active_node.wave_mod if (active_node != null and not active_node.wave_mod.is_empty()) else RunData.next_wave_mod
	var env_hazard := active_node.env_hazard if (active_node != null and not active_node.env_hazard.is_empty()) else (RunData.next_env_hazard if not RunData.next_env_hazard.is_empty() else EnvironmentService.roll_hazard(RunData.current_wave, RunData.selected_theme_id))
	RunData.next_wave_mod = wave_mod
	RunData.next_env_hazard = env_hazard

	VisualAssets.set_active_theme(RunData.selected_theme_id)
	if active_node != null:
		sky_sun_interval = MapGenerator.apply_node_environment(active_node, background, grid_manager, theme)
	else:
		var map_data := DataRegistry.get_battle_map(theme.battle_map_id if theme else "frontyard_standard")
		if background and theme:
			background.texture = VisualAssets.get_texture(theme.background_path)
			background.modulate = theme.ambient_tint
		grid_manager.apply_battle_map(map_data, wave_mod)
		sky_sun_interval = map_data.sky_sun_interval if map_data else (theme.sky_sun_interval if theme else 11.0)
	environment_controller.apply_hazard(env_hazard, self)
	sky_sun_timer = 5.0
	if brain_runtime: brain_runtime.on_battle_start()

	var totals := StatPipeline.get_total_stats()
	var carry := RunData.consume_carryover_sun()
	var diff_sun := int(DifficultyConfig.get_tier(RunData.difficulty_id)["sun_bonus"])
	current_sun = maxi(50, int(round(150.0 * (1.0 + float(totals["sun_efficiency"])))) + RunData.starting_sun_bonus + carry + diff_sun)
	if carry > 0 and hud and hud.has_method("show_toast"):
		hud.show_toast("结转上关余阳 +%d☀" % carry, Color(1.0, 0.92, 0.38))

	if hud and hud.has_method("initialize"):
		hud.initialize(self); hud.update_lives(lives)
		hud.update_wave_hud(1, _node_wave_count(active_node), theme, wave_mod, env_hazard)

	EventBus.sun_changed.emit(current_sun, 0)
	EventBus.brain_changed.emit(RunData.brain_cells, 0)
	EventBus.gold_changed.emit(RunData.gold, 0)
	Sfx.bgm(BgmLayerController.resolve_battle_bgm_id(theme, active_node, RunData.current_act))
	zombie_spawner.level_manager = level_manager
	if active_node != null and not active_node.spawn_entries.is_empty():
		wave_director.begin(self, active_node.spawn_entries, _node_wave_count(active_node), theme, wave_mod)
	else:
		wave_director.reset()
		EventBus.wave_started.emit(RunData.current_wave)
		zombie_spawner.start_brotato_wave(RunData.current_wave, theme, wave_mod)


func _node_wave_count(active_node: MapNode) -> int:
	return maxi(1, active_node.sub_waves) if active_node != null else maxi(1, RunData.max_waves)


func cancel_active_tool() -> void:
	is_shovel_mode = false
	if tactical_controller: tactical_controller.cancel_modes()
	if zen_tool_controller: zen_tool_controller.cancel_tool()
	if hud: hud.set_shovel_active(false); hud.clear_selection()

func _process(delta: float) -> void:
	if game_state != GameState.PLAYING or sky_sun_interval <= 0.0: return
	var env_mult := environment_controller.get_sky_sun_interval_mult() if environment_controller != null else 1.0
	if env_mult <= 0.0: return
	sky_sun_timer -= delta
	if sky_sun_timer <= 0.0: sky_sun_timer = sky_sun_interval * env_mult; _spawn_sky_sun()


func _spawn_sky_sun() -> void:
	var sun_ps: PackedScene = load("res://scenes/effects/sun.tscn")
	if sun_ps == null: return
	var sun := sun_ps.instantiate() as Sun
	sun.position = Vector2(randf_range(220.0, 980.0), 84.0)
	var eff := 1.0 + float(StatPipeline.get_total_stats()["sun_efficiency"])
	sun.sun_amount = maxi(15, int(round(25.0 * eff))); add_child(sun)


func _on_sun_collected(amount: int) -> void:
	current_sun = mini(current_sun + amount, max_sun); RunData.total_sun_collected += amount; EventBus.sun_changed.emit(current_sun, amount); BuildCombatEngine.on_sun_collected(self, amount)
func _on_zombie_died(zombie: Node) -> void:
	RunData.total_zombies_killed += 1; if brain_runtime: brain_runtime.on_zombie_killed(zombie)


func _on_zombie_reached_house(_zombie: Node) -> void:
	lives -= 1
	RunData.run_lives = maxi(0, lives)
	if brain_runtime: brain_runtime.on_life_lost()
	FeedbackFX.shake_node(self, 7.0, 0.26)
	if hud and hud.has_method("update_lives"):
		hud.update_lives(lives)
		hud.show_toast("防线受损！剩余生命 ♥ × %d" % maxi(0, lives), Color(1.0, 0.35, 0.35))
	if lives <= 0: _game_over(false)


func _on_mower_triggered(row: int) -> void:
	RunData.mark_mower_damaged(row)
	if brain_runtime: brain_runtime.on_mower_triggered()
	if hud and hud.has_method("show_toast"): hud.show_toast("第 %d 路小推车启动清场！（休整营可修复）" % (row + 1), Color(1.0, 0.78, 0.30))

func _on_all_zombies_defeated() -> void:
	if game_state != GameState.PLAYING: return
	if wave_director != null and wave_director.on_cleared(): return
	game_state = GameState.WAVE_CLEAR
	EventBus.wave_cleared.emit(RunData.current_wave)
	_finish_wave_and_transition()


func _finish_wave_and_transition() -> void:
	var p_node := RunData.get_pending_map_node()
	var will_final := (p_node != null and p_node.node_type == MapNode.NodeType.BOSS and RunData.current_act >= RunData.max_acts) or (RunData.current_map.is_empty() and RunData.current_wave >= RunData.max_waves)
	Sfx.jingle("final_victory" if will_final else "victory")
	if tactical_controller: tactical_controller.reset_time_scale()
	if brain_runtime: brain_runtime.on_wave_finished()
	for child in get_children():
		if (child is Sun or child is GoldCoin) and is_instance_valid(child): child.collect()

	RunData.record_battle_outcome(lives, current_sun)
	RunData.shop_discount_mult = 1.0; RunData.shop_offer_count = 4; RunData.shop_heal_used = false
	RunData.free_rerolls = (RunData.free_rerolls + 1) if str(RunData.next_wave_mod.get("id", "")) == "grave_ambush" else (0 if RunData.current_map.is_empty() else RunData.free_rerolls)
	await get_tree().create_timer(0.85).timeout
	if not is_inside_tree(): return
	if TowerActConfig.finalize_battle_settlement(RunData, lives, current_sun):
		RunSaveService.clear_save(); SaveService.record_run(true)
		RunData.last_run_victory = true
		get_tree().change_scene_to_file("res://scenes/ui/game_over.tscn")
	else:
		if RunData.current_map.is_empty():
			RunData.current_wave = mini(RunData.max_waves, RunData.current_wave + 1)
			RunData.next_wave_mod = ShopService.roll_wave_mod(RunData.current_wave, RunData.selected_theme_id)
			RunData.next_env_hazard = EnvironmentService.roll_hazard(RunData.current_wave, RunData.selected_theme_id)
		get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn" if RunData.current_map.is_empty() else "res://scenes/level_select.tscn")


func _game_over(victory: bool) -> void:
	if game_state == GameState.GAME_OVER:
		return
	cancel_active_tool()
	if tactical_controller: tactical_controller.reset_time_scale()
	if not victory: RunData.last_defeat_context = TowerActConfig.capture_defeat_context(RunData)
	Sfx.jingle("final_victory" if victory else "defeat")
	game_state = GameState.GAME_OVER; RunSaveService.clear_save(); SaveService.record_run(victory)
	FactorComposer.set_pause_factor(get_tree(), "game_over", true)
	var scene: PackedScene = load("res://scenes/ui/game_over.tscn")
	if scene:
		var host := CanvasLayer.new(); host.name = "GameOverLayer"; host.layer = 128; host.process_mode = Node.PROCESS_MODE_ALWAYS
		var screen: Node = scene.instantiate()
		screen.set("victory", victory); screen.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(screen); get_tree().root.add_child(host)


func set_shovel_mode(enabled: bool) -> void:
	is_shovel_mode = enabled


func shovel_plant_at(grid_pos: Vector2i) -> void:
	if game_state != GameState.PLAYING: return
	var plant := grid_manager.get_plant_at(grid_pos.y, grid_pos.x)
	if plant == null or not is_instance_valid(plant):
		if is_shovel_mode and hud and hud.has_method("show_toast"): hud.show_toast("该格没有植物", Color(0.95, 0.85, 0.55))
		return
	var refund := 25
	if plant is PlantBase and plant.plant_data:
		refund = maxi(10, int(round(StatPipeline.get_plant_stat(plant.plant_data, "sun_cost", plant.star_level, plant.cell_terrain, plant.exp_level) * BrainTraitService.get_shovel_refund_ratio(RunData))))
	var wpos := grid_manager.grid_to_world(grid_pos.y, grid_pos.x)
	if brain_runtime: brain_runtime.on_plant_shoveled(plant, grid_pos)
	grid_manager.remove_plant(grid_pos.y, grid_pos.x, plant)
	plant.queue_free(); Sfx.play("shovel_dig", 0.06)
	current_sun = mini(current_sun + refund, max_sun)
	EventBus.sun_changed.emit(current_sun, refund)
	FeedbackFX.spawn_ring_burst(self, wpos, Color(1.0, 0.78, 0.35, 0.85), 42.0, 0.24)
	FeedbackFX.spawn_floating_text(self, wpos + Vector2(0, -18), "+%d☀" % refund, Color(1.0, 0.92, 0.35), 16)
	cancel_active_tool()


func can_afford_plant(cost: int) -> bool:
	return current_sun >= cost

func spend_sun(amount: int) -> bool:
	if current_sun < amount:
		return false
	current_sun -= amount; EventBus.sun_changed.emit(current_sun, -amount)
	return true


func try_place_selected_at(grid_pos: Vector2i, slot_idx: int) -> void:
	var bdeck := RunData.get_battle_deck()
	if slot_idx < 0 or slot_idx >= bdeck.size(): return
	var eff := RunData.resolve_battle_slot(slot_idx)
	var selected_id := str(eff.get("plant_id", ""))
	var star := int(eff.get("star", 1)); var exp := int(eff.get("exp", 0)); var is_im := bool(eff.get("is_imitater", false))
	var pd := DataRegistry.get_plant(selected_id); var cell := grid_manager.get_cell(grid_pos.y, grid_pos.x)
	if pd == null or cell == null: return
	if not cell.can_place_plant(pd):
		_reject_feedback(slot_idx, CellSlotHelper.get_placement_reject_reason(cell, pd)); return
	var cap_chk := BrainTraitService.can_place_more_plants(self, pd)
	if not bool(cap_chk["ok"]):
		_reject_feedback(slot_idx, str(cap_chk["reason"])); return
	var eco_chk := environment_controller.can_place_plant_eco(grid_pos.y, grid_pos.x, pd) if environment_controller != null else {"ok": true}
	if not bool(eco_chk.get("ok", true)):
		_reject_feedback(slot_idx, str(eco_chk.get("reason", "土壤积水过深！"))); return
	var terrain := cell.terrain_type
	var base_cost := int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star, terrain, exp)))
	var disc_b := BrainTraitService.get_placement_sun_discount(self)
	var eff_cost := maxi(0 if disc_b > 0 else 25, base_cost - int(eff.get("cost_discount", 0)) - disc_b)
	if not spend_sun(eff_cost):
		_reject_feedback(slot_idx, "阳光不足（需要 %d）" % eff_cost); return
	var real_id := BrainTraitService.maybe_misfire_plant_id(self, selected_id)
	var misfired := (real_id != selected_id)
	var plant_pd := DataRegistry.get_plant(real_id) if misfired else pd
	var plant_scene: PackedScene = load(_plant_scene_cache[real_id]) if _plant_scene_cache.has(real_id) else null
	if plant_scene == null or plant_pd == null:
		_on_sun_collected(eff_cost); return
	var was_occupied := cell.is_occupied
	var plant := plant_scene.instantiate() as PlantBase
	plant.is_imitater_copy = is_im; plant.imitater_bonus_mult = float(eff.get("bonus_mult", 1.0))
	plant.setup(plant_pd, star, terrain, exp)
	if not grid_manager.place_plant(plant, grid_pos.y, grid_pos.x):
		_on_sun_collected(eff_cost); plant.queue_free(); return
	add_child(plant); RunData.total_plants_placed += 1
	if plant.has_method("on_carrier_placed"): plant.call("on_carrier_placed", self, was_occupied)
	if is_im: Sfx.play("imitater_morph", 0.04)
	cell.on_plant_freshly_placed(self)
	if brain_runtime: brain_runtime.on_plant_placed(plant, grid_pos, eff_cost)
	var wpos := grid_manager.grid_to_world(grid_pos.y, grid_pos.x)
	if misfired: FeedbackFX.spawn_floating_text(self, wpos + Vector2(0, -48), "🎲走火变身!", Color(1.0, 0.72, 0.24), 14)
	FeedbackFX.spawn_ring_burst(self, wpos, Color(0.76, 0.72, 1.0, 0.90) if is_im else Color(0.55, 1.0, 0.45, 0.85), 46.0, 0.26)
	FeedbackFX.spawn_floating_text(self, wpos + Vector2(0, -24), ("变身! -%d☀" if is_im else "-%d☀") % eff_cost, Color(0.84, 0.82, 1.0) if is_im else Color(1.0, 0.86, 0.35), 15)
	if hud:
		var cd := clampf(StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain, exp) * float(eff.get("cd_mult", 1.0)), 1.5, 60.0) if is_im else StatPipeline.get_plant_stat(pd, "cooldown_time", star, terrain, exp)
		hud.start_card_cooldown(slot_idx, cd); hud.clear_selection()
func _reject_feedback(slot_idx: int, reason: String) -> void:
	Sfx.play("ui_error", 0.03)
	if hud: hud.shake_card(slot_idx); hud.show_toast(reason, Color(1.0, 0.42, 0.36))
