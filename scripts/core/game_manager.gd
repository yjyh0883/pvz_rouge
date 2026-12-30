extends Node2D
class_name GameManager

enum GameState{READY, PLAYING, PAUSED, WAVE_CLEAR, LEVEL_COMPLETE, GAME_OVER}

var game_state: GameState = GameState.READY
var current_sun: int = 50
var max_sun: int = 9990
var lives: int = 5
var is_shovel_mode: bool = false
var sky_sun_interval: float = 10.0
var sky_sun_timer: float = 4.25
var _plant_scene_cache: Dictionary = {}

var environment_controller: EnvironmentController = null
var tactical_controller: TacticalController = null; var battle_camera: BattleCamera = null
var placement_preview: PlacementPreview = null; var wave_director: NodeWaveDirector = null; var brain_runtime: BrainTraitRuntime = null; var zen_tool_controller: ZenToolController = null; var ending_fx: EndingBattleFX = null; var biome_env: BiomeEnvRuntime = null
var _last_zombie_death_pos: Vector2 = Vector2(640.0, 360.0)

@onready var background: TextureRect = $Background
@onready var grid_manager: GridManager = $GridManager
@onready var zombie_spawner: ZombieSpawner = $ZombieSpawner
@onready var level_manager: LevelManager = $LevelManager
@onready var hud: CanvasLayer = $HUD

func _ready() -> void :
	MobileViewportHelper.ensure_android_back_policy(get_tree());MobileViewportHelper.ensure_battle_backdrop(self)
	add_to_group("game_manager");_ensure_fx_layers();_build_plant_scene_cache();_connect_signals();_start_wave_battle()
func _notification(what: int) -> void :
	if what == NOTIFICATION_APPLICATION_PAUSED: MobileViewportHelper.handle_battle_app_pause(self)

func _ensure_fx_layers() -> void :
	if environment_controller == null: environment_controller = EnvironmentController.new();add_child(environment_controller)
	if tactical_controller == null: tactical_controller = TacticalController.new();tactical_controller.game_manager = self;add_child(tactical_controller)
	if battle_camera == null: battle_camera = BattleCamera.new();add_child(battle_camera)
	if placement_preview == null: placement_preview = PlacementPreview.new();placement_preview.game_manager = self;add_child(placement_preview)
	if wave_director == null: wave_director = NodeWaveDirector.new();add_child(wave_director)
	if brain_runtime == null: brain_runtime = BrainTraitRuntime.new();brain_runtime.game_manager = self;add_child(brain_runtime)
	if zen_tool_controller == null: zen_tool_controller = ZenToolController.new();zen_tool_controller.game_manager = self;add_child(zen_tool_controller)
	if ending_fx == null: ending_fx = EndingBattleFX.new();add_child(ending_fx)
	if biome_env == null: biome_env = BiomeEnvRuntime.new();add_child(biome_env)

func _build_plant_scene_cache() -> void :
	_plant_scene_cache.clear()
	for plant_id in DataRegistry.get_all_plant_ids():
		var p: = "res://scenes/plants/%s.tscn" % plant_id
		if ResourceLoader.exists(p): _plant_scene_cache[plant_id] = p

func _connect_signals() -> void :
	EventBus.sun_collected.connect(_on_sun_collected);EventBus.zombie_died.connect(_on_zombie_died)
	EventBus.zombie_reached_house.connect(_on_zombie_reached_house);EventBus.all_zombies_defeated.connect(_on_all_zombies_defeated)
	EventBus.plant_placed.connect( func(p: Node, gp: Vector2i) -> void : UnlockHooks.on_plant_placed(p); if ending_fx: ending_fx.on_plant_placed(p, gp))

func _start_wave_battle() -> void :
	game_state = GameState.PLAYING;FactorComposer.set_pause_factor(get_tree(), "pause_menu", false);FactorComposer.set_pause_factor(get_tree(), "game_over", false)
	lives = clampi(RunData.run_lives, 1, RunModifierHelper.get_max_lives(RunData)); BossEscapeService.reset_battle(self)
	RunData.wave_start_lives = lives
	RunData.wave_mowers_used = 0
	RunData.wave_yeti_gold = 0
	is_shovel_mode = false;BuildCombatEngine.reset_wave_counters();EconomyService.reset_wave_yeti_kills();PlantUsageTracker.begin_battle()
	LawnMower.spawn_row_mowers(self, RunModifierHelper.get_blocked_mower_rows(RunData), _on_mower_triggered);GardenRake.spawn_if_owned(self)

	var theme: = DataRegistry.get_theme(RunData.selected_theme_id)
	var mg_ctx: = MinigameBattleService.setup_battle_if_active(self, RunData)
	var is_conveyor_mg: = not mg_ctx.is_empty() and not bool(mg_ctx.get("use_normal_deck", false))
	var active_node: MapNode = (mg_ctx["active_node"] as MapNode) if not mg_ctx.is_empty() else (TravelRunService.get_active_battle_node(RunData) if TravelRunService.is_active(RunData) else RunData.get_pending_map_node())
	active_node = RunTimeEncounter.begin_battle(self, RunData, active_node)
	var wave_mod: Dictionary = (mg_ctx["wave_mod"] as Dictionary) if not mg_ctx.is_empty() else (active_node.wave_mod if (active_node != null and not active_node.wave_mod.is_empty()) else RunData.next_wave_mod)
	var env_hazard: Dictionary = (mg_ctx["env_hazard"] as Dictionary) if not mg_ctx.is_empty() else (active_node.env_hazard if (active_node != null and not active_node.env_hazard.is_empty()) else (RunData.next_env_hazard if not RunData.next_env_hazard.is_empty() else EnvironmentService.roll_hazard(RunData.current_wave, RunData.selected_theme_id)))
	if mg_ctx.is_empty(): RunData.next_wave_mod = wave_mod;RunData.next_env_hazard = env_hazard

	VisualAssets.set_active_theme(RunData.selected_theme_id)
	set_meta("active_terrain_preset", active_node.terrain_preset if active_node != null else "")
	if active_node != null:
		sky_sun_interval = MapGenerator.apply_node_environment(active_node, background, grid_manager, theme)
	else:
		var map_data: = DataRegistry.get_battle_map(theme.battle_map_id if theme else "frontyard_standard")
		if background and theme:
			background.texture = VisualAssets.get_texture(theme.background_path)
			background.modulate = theme.ambient_tint
		grid_manager.apply_battle_map(map_data, wave_mod)
		sky_sun_interval = map_data.sky_sun_interval if map_data else (theme.sky_sun_interval if theme else 10.0)
	if mg_ctx.is_empty(): BattleDebtService.apply_pending_battle_effects(self, RunData, active_node, wave_mod, env_hazard)
	env_hazard = WaterWeatherPolicy.sanitize(env_hazard, WaterWeatherPolicy.has_liquid_grid(grid_manager) or WaterWeatherPolicy.has_water_plan(env_hazard), str(env_hazard.get("time_of_day", "day")))
	if mg_ctx.is_empty(): RunData.next_env_hazard = env_hazard
	environment_controller.apply_hazard(env_hazard, self)
	RunModifierHelper.apply_battle_start_modifiers(self, RunData, active_node != null and bool(active_node.get_meta("clock_arrival", false)))
	EndingRouteService.apply_battle_start(self, RunData)
	if ending_fx: ending_fx.setup_for_battle(self, RunData)
	if biome_env: biome_env.setup_for_battle(self, active_node, wave_mod, env_hazard)
	WaterEventService.reset_wave_counters()
	if FloodTerrainService.is_active(grid_manager):
		FloodTerrainService.sync_water_background(self)
		FloodTerrainService.spawn_opening_lilies(self)
		FloodTerrainService.tint_pool_cleaners(self)
		WaterparkMapService.reset_slide_conveyor(self)
	if mg_ctx.is_empty(): ItemPoolPolicy.on_battle_start(self, RunData)
	sky_sun_timer = 4.25
	if brain_runtime: brain_runtime.on_battle_start()
	VitalityCombatEffects.on_battle_start(self, RunData); lives = int(self.lives)
	max_sun = WarlordEconomyHelper.get_max_sun_cap(RunData)
	TravelBattleBridge.on_battle_start(self, RunData)
	if not is_conveyor_mg: MapFallbackHelper.begin(self, wave_mod)

	var totals: = StatPipeline.get_total_stats(); var carry: = 0 if is_conveyor_mg else RunData.consume_carryover_sun()
	var diff_sun: = int(DifficultyConfig.get_tier(RunData.difficulty_id)["sun_bonus"])
	current_sun = 0 if is_conveyor_mg else mini(max_sun, StarterShopService.calc_base_opening_sun(float(totals["sun_efficiency"]), RunData.starting_sun_bonus, diff_sun, carry + CampRestService.consume_sun(RunData) + AscensionConfig.get_start_sun_delta(RunData) + ItemRelicBonusHelper.get_night_dew_start_sun(environment_controller, RunData) + ItemPoolPolicy.get_start_sun_bonus(RunData) + TriggerItemEffects.consume_wisdom_start_sun(RunData) - PowerCurseItemEffects.get_start_sun_penalty(RunData)))
	if carry > 0 and hud and hud.has_method("show_toast"):
		hud.show_toast("结转上关余阳 +%d☀" % carry, Color(1.0, 0.92, 0.38))

	if hud and hud.has_method("initialize"):
		hud.initialize(self);hud.update_lives(lives)
		hud.update_wave_hud(1, _node_wave_count(active_node), theme, wave_mod, env_hazard)
		LastStandHudFx.sync(hud, LastStandService.is_latched(self))

	EventBus.sun_changed.emit(current_sun, 0)
	EventBus.brain_changed.emit(RunData.brain_cells, 0)
	EventBus.gold_changed.emit(RunData.gold, 0)
	Sfx.bgm(BgmLayerController.resolve_battle_bgm_id(theme, active_node, active_node.act_index if active_node != null else RunData.current_act))
	BattleEventRing.clear();LawnPotionService.reset_battle();CraterService.clear_all(grid_manager);GraveBuster.reset_battle_counter();ToolUpgradeService.reset_battle_state();AscensionConfig.apply_battle_start(self, RunData, active_node)
	set_meta("lawn_potions_enabled", active_node != null and LawnPotionService.should_spawn_for_node(active_node, AscensionConfig.get_level(RunData)))
	if bool(get_meta("lawn_potions_enabled", false)):
		for _pi: int in range(1 + (1 if active_node.node_type == MapNode.NodeType.ELITE else 0) + (1 if AscensionConfig.get_level(RunData) >= 11 and active_node.act_index >= 2 else 0)): LawnPotionService.spawn_random_potion(grid_manager)
	InspectGuideHelper.try_show_once(hud, grid_manager)
	zombie_spawner.level_manager = level_manager;BattleMetricsService.begin_battle(RunData, active_node, wave_mod, _node_wave_count(active_node))
	if active_node != null and not active_node.spawn_entries.is_empty():
		wave_director.begin(self, active_node.spawn_entries, _node_wave_count(active_node), theme, wave_mod)
	else:
		wave_director.reset()
		EventBus.wave_started.emit(RunData.current_wave)
		zombie_spawner.start_brotato_wave(RunData.current_wave, theme, wave_mod)
	if has_meta("travel_prep_delay"):
		var pd_s: = float(get_meta("travel_prep_delay", 0.0));remove_meta("travel_prep_delay")
		if zombie_spawner: zombie_spawner.wave_delay_timer = maxf(zombie_spawner.wave_delay_timer, pd_s)
	if zombie_spawner and DisplayServer.get_name() != "headless":
		zombie_spawner.wave_delay_timer = maxf(zombie_spawner.wave_delay_timer, 2.0)
	StartBannerOverlay.play(self)

func on_major_wave_banner(is_final: bool) -> void :
	if ending_fx: ending_fx.on_major_wave_banner(is_final)
	if biome_env: biome_env.festival.on_major_wave_banner(self, is_final)
	TacticalItemEffects.on_major_wave_banner(self, is_final); TriggerItemCombat.on_major_wave_banner(self, is_final); MapFallbackHelper.on_flag(self)
	if bool(get_meta("lawn_potions_enabled", false)) and LawnPotionService.spawn_random_potion(grid_manager): InspectGuideHelper.try_show_once(hud, grid_manager)
func _node_wave_count(active_node: MapNode) -> int:
	return maxi(1, active_node.sub_waves) if active_node != null else maxi(1, RunData.max_waves)

func cancel_active_tool() -> void :
	is_shovel_mode = false
	if tactical_controller: tactical_controller.cancel_modes()
	if zen_tool_controller: zen_tool_controller.cancel_tool()
	if hud: hud.set_shovel_active(false);hud.clear_selection()
	var rtray: = get_node_or_null("RelocationTray")
	if rtray != null and rtray.has_method("clear_selection"): rtray.call("clear_selection")

func _process(delta: float) -> void :
	if game_state != GameState.PLAYING: return
	BattleClock.tick(delta);BattleMetricsService.tick(delta);PlantUsageTracker.tick(delta, grid_manager);LawnPotionService.tick(grid_manager, delta);CraterService.tick(grid_manager, delta)
	if BossEscapeService.flush_pending_escapes(self) and game_state != GameState.PLAYING: return
	if sky_sun_interval <= 0.0: return
	var env_mult: = environment_controller.get_sky_sun_interval_mult() if environment_controller != null else 1.0
	if env_mult <= 0.0: return
	sky_sun_timer -= delta
	if sky_sun_timer <= 0.0: sky_sun_timer = sky_sun_interval * env_mult;_spawn_sky_sun()

func _spawn_sky_sun() -> void : BattlePlacementHelper.spawn_sky_sun(self)

func _on_sun_collected(amount: int) -> void :
	var prev: = current_sun
	current_sun = mini(current_sun + amount, max_sun)
	var gained: = maxi(0, current_sun - prev)
	var overflow: = maxi(0, amount - gained)
	if gained > 0:
		RunData.total_sun_collected += gained
		BuildCombatEngine.on_sun_collected(self, gained)
		BattleMetricsService.record_sun(gained)
	if overflow > 0:
		WarlordEconomyHelper.handle_sun_overflow(self, RunData, overflow)
	PowerCurseItemEffects.on_sun_collected(self, amount, RunData)
	EventBus.sun_changed.emit(current_sun, gained)
func _on_zombie_died(zombie: Node) -> void :
	if zombie is Node2D and is_instance_valid(zombie):
		_last_zombie_death_pos = (zombie as Node2D).position
	BossEscapeService.on_boss_killed(self, zombie)
	var zd_id: = str(zombie.get("zombie_data").get("zombie_id")) if (zombie != null and zombie.get("zombie_data") != null) else ""
	BattleEventRing.push("zombie_died", {"id": zd_id, "boss": bool(zombie.get("is_boss")) if zombie != null else false})
	if not BossControlService.is_non_farm_summon(zombie): RunData.total_zombies_killed += 1;UnlockHooks.on_zombie_died(zombie)
	LawnPotionService.on_zombie_died(grid_manager, zombie)
	BattleMetricsService.record_zombie_died(zombie)
	EndingRouteService.on_zombie_killed(self, zombie, RunData)
	PowerCurseItemEffects.on_zombie_killed(self, zombie, RunData)
	if brain_runtime: brain_runtime.on_zombie_killed(zombie)
	if biome_env and zombie is Node2D: biome_env.festival.on_zombie_died(zombie as Node2D)
	if FloodTerrainService.is_full_pool(grid_manager): WaterEventService.on_zombie_died(self, zombie)

func _on_zombie_reached_house(_zombie: Node) -> void :
	if bool(get_meta("debug_god_mode", false)):
		if _zombie != null and is_instance_valid(_zombie): _zombie.queue_free()
		return
	if MinigameBattleService.handle_house_breach(self, RunData): return
	if VitalityItemEffects.try_prevent_breach(self, _zombie, RunData): return
	lives -= 1;RunData.run_lives = maxi(0, lives);BattleMetricsService.record_life_lost()
	BattleEventRing.push("life_lost", {"lives": lives})
	if brain_runtime: brain_runtime.on_life_lost()
	BossCinematicDirector.on_failure_penalty(self, "breach", -1, (_zombie as Node2D).position if _zombie is Node2D else Vector2(220.0, 360.0))
	if hud and hud.has_method("update_lives"): hud.update_lives(lives);hud.show_toast("防线受损！剩余生命 ♥ × %d" % maxi(0, lives), Color(1.0, 0.35, 0.35))
	if lives <= 0: _game_over(false)

func _on_mower_triggered(row: int) -> void :
	if MinigameBattleService.handle_mower_triggered(self, row): return
	if ToolUpgradeService.try_consume_free_mower_repair(RunData):
		RunData.wave_mowers_used += 1
		if hud and hud.has_method("show_toast"): hud.show_toast("涡轮推车本幕免费修复！（仍计入推车消耗）", Color(0.55, 1.0, 0.72))
		BattleMetricsService.record_mower();BattleEventRing.push("mower_triggered", {"row": row})
		TacticalItemCombat.on_mower_launched(self, row);BossCinematicDirector.on_failure_penalty(self, "mower", row)
		if brain_runtime: brain_runtime.on_mower_triggered()
		return
	RunData.mark_mower_damaged(row);BattleMetricsService.record_mower();BattleEventRing.push("mower_triggered", {"row": row})
	TacticalItemCombat.on_mower_launched(self, row);BossCinematicDirector.on_failure_penalty(self, "mower", row)
	if brain_runtime: brain_runtime.on_mower_triggered()

func _on_all_zombies_defeated() -> void :
	BossEscapeService.flush_pending_escapes(self)
	if game_state != GameState.PLAYING: return
	if wave_director != null and wave_director.on_cleared(): return
	game_state = GameState.WAVE_CLEAR
	BattleEventRing.push("wave_cleared", {"wave": RunData.current_wave})
	EventBus.wave_cleared.emit(RunData.current_wave)
	DlcItemEffects.on_wave_cleared(self, RunData)
	_finish_wave_and_transition()

func _finish_wave_and_transition() -> void :
	if BossEscapeService.try_handle_escape_transition(self): return
	GameSpeedHelper.clear_active_scale();FactorComposer.clear_time_scale_factor("boss_impact")
	if MinigameBattleService.is_active(RunData): await MinigameBattleService.handle_victory(self, RunData);return
	if TravelRunService.is_active(RunData): await TravelBattleBridge.on_battle_victory(self, RunData, lives, current_sun);return
	var p_node: = RunData.get_pending_map_node()
	var is_boss_battle: = p_node != null and p_node.node_type == MapNode.NodeType.BOSS
	var will_final: = (p_node != null and p_node.is_act_boss() and RunData.current_act >= RunData.max_acts) or (RunData.current_map.is_empty() and RunData.current_wave >= RunData.max_waves)
	if tactical_controller: tactical_controller.reset_time_scale()
	if brain_runtime: brain_runtime.on_wave_finished()
	for child in get_children():
		if (child is Sun or child is GoldCoin) and is_instance_valid(child): child.collect()

	RunData.record_battle_outcome(lives, current_sun);BattleMetricsService.finish_battle(true, lives, RunData.wave_mowers_used);PlantUsageTracker.finish_battle(grid_manager, RunData);UnlockHooks.on_battle_victory(self, RunData, lives)
	RunData.shop_discount_mult = 1.0;RunData.shop_offer_count = 4;RunData.shop_heal_used = false
	RunData.free_rerolls = (RunData.free_rerolls + 1) if str(RunData.next_wave_mod.get("id", "")) == "grave_ambush" else (0 if RunData.current_map.is_empty() else RunData.free_rerolls)
	await VictoryPrizeFX.play_and_await(self, _last_zombie_death_pos, is_boss_battle, will_final)
	if not is_inside_tree(): return
	if TowerActConfig.finalize_battle_settlement(RunData, lives, current_sun, LastStandService.is_latched(self)):
		TravelRunService.capture_continue_snapshot(self, RunData)
		RunSaveService.clear_save();SaveService.record_run(true)
		RunData.last_run_victory = true
		get_tree().change_scene_to_file("res://scenes/ui/game_over.tscn")
	else:
		if RunData.current_map.is_empty():
			RunData.current_wave = mini(RunData.max_waves, RunData.current_wave + 1)
			RunData.next_wave_mod = ShopService.roll_wave_mod(RunData.current_wave, RunData.selected_theme_id)
			RunData.next_env_hazard = EnvironmentService.roll_hazard(RunData.current_wave, RunData.selected_theme_id)
		get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn" if RunData.current_map.is_empty() else "res://scenes/level_select.tscn")


func _game_over(victory: bool) -> void :
	if game_state == GameState.GAME_OVER: return
	cancel_active_tool()
	if tactical_controller: tactical_controller.reset_time_scale()
	GameSpeedHelper.clear_active_scale();FactorComposer.clear_time_scale_factor("boss_impact")
	if not victory:
		RunData.last_defeat_context = TowerActConfig.capture_defeat_context(RunData)
		BattleMetricsService.finish_battle(false, lives, RunData.wave_mowers_used)
	Sfx.jingle("final_victory" if victory else "defeat"); RunData.set_meta("_go_jingle_played_ms", Time.get_ticks_msec())
	game_state = GameState.GAME_OVER
	if not victory and TravelRunService.is_active(RunData):
		TravelRunService.on_travel_defeat(RunData)
	else:
		RunSaveService.clear_save();SaveService.record_run(victory);UnlockHooks.on_run_end(victory, RunData)
	FactorComposer.set_pause_factor(get_tree(), "game_over", true)
	var scene: PackedScene = load("res://scenes/ui/game_over.tscn")
	if scene:
		var host: = CanvasLayer.new();host.name = "GameOverLayer";host.layer = 128;host.process_mode = Node.PROCESS_MODE_ALWAYS
		var screen: Node = scene.instantiate()
		screen.set("victory", victory);screen.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(screen);get_tree().root.add_child(host)

func set_shovel_mode(enabled: bool) -> void : is_shovel_mode = enabled


func shovel_plant_at(grid_pos: Vector2i) -> void : BattlePlacementHelper.shovel_plant_at(self, grid_pos)
func can_afford_plant(cost: int) -> bool: return current_sun >= cost
func spend_sun(amount: int) -> bool:
	if current_sun < amount: return false
	current_sun -= amount;EventBus.sun_changed.emit(current_sun, - amount);BattleMetricsService.record_sun( - amount)
	return true
func try_place_selected_at(grid_pos: Vector2i, slot_idx: int) -> void : BattlePlacementHelper.try_place_selected_at(self, grid_pos, slot_idx)
func _reject_feedback(slot_idx: int, reason: String) -> void :
	Sfx.play("ui_error", 0.03)
	if hud: hud.shake_card(slot_idx);hud.show_toast(reason, Color(1.0, 0.42, 0.36))
