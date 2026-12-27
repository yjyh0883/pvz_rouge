extends Node
class_name ZombieSpawner


const DEFAULT_MAX_ALIVE_ZOMBIES: = 50
const MAX_ZOMBIE_SPEED_MULT: = 1.6

var current_wave: int = 1
var spawn_queue: Array[Dictionary] = []
var spawn_timer: float = 0.0
var spawn_interval: float = 2.0
var max_alive_zombies: int = DEFAULT_MAX_ALIVE_ZOMBIES
var is_spawning: bool = false
var wave_delay_timer: float = 0.0
var is_waiting_for_wave: bool = false
var speed_mult: float = 1.0
var hp_mult: float = 1.0
var dmg_mult: float = 1.0
var boss_hp_mult: float = 4.2
var boss_speed_mult: float = 1.0
var _hp_boost: float = 1.0
var _travel_boss_base_hp_mult: float = -1.0
var _sub_wave_idx: int = 0
var row_selector: RowSpawnSelector = RowSpawnSelector.new()
var spawn_rank_runtime := SpawnRankRuntime.new()


var wave_active: bool = false

var clear_emitted: bool = false
var debug_pause_spawning: bool = false
var debug_pause_progress: bool = false

var level_manager: LevelManager
var zombie_scenes: Dictionary = {}
var total_spawn_count: int = 0
var spawned_count: int = 0
var defeated_count: int = 0
var current_batch_initial_hp: float = 0.0
var current_batch_refs: Array[WeakRef] = []
var flag_ratios: Array[float] = []
var flag_version: int = 0

func _ready() -> void :
	add_to_group("zombie_spawner")
	_build_zombie_scene_cache()
	EventBus.zombie_died.connect(_on_zombie_removed)
	EventBus.zombie_reached_house.connect(_on_zombie_removed)

func _exit_tree() -> void :
	current_batch_refs.clear()
	ZombieSpatialCache.invalidate()

func _build_zombie_scene_cache() -> void :
	zombie_scenes.clear()
	for zombie_id in DataRegistry.get_all_zombie_ids():
		var scene_path: = "res://scenes/zombies/%s.tscn" % zombie_id
		if ResourceLoader.exists(scene_path):
			zombie_scenes[zombie_id] = load(scene_path)

func start_brotato_wave(wave: int, theme: ThemeData, wave_mod: Dictionary) -> void :
	var entries: = ZombieQueueBuilder.build_brotato_entries(get_parent(), row_selector, wave, theme, wave_mod, RunData.difficulty_id, RunData.max_waves)
	start_node_wave(wave, theme, wave_mod, entries)

func start_node_wave(wave: int, theme: ThemeData, wave_mod: Dictionary, preset_entries: Array, prepare_delay: float = -1.0, hp_boost: float = 1.0, sub_wave_idx: int = 0) -> void :
	current_wave = wave;_sub_wave_idx = sub_wave_idx;clear_emitted = false;wave_active = true;spawn_queue.clear()
	current_batch_initial_hp = 0.0;current_batch_refs.clear()
	spawn_rank_runtime.configure(wave_mod.get("spawn_rank_rules", {}) as Dictionary, sub_wave_idx == 0)
	if sub_wave_idx == 0 or not row_selector._initialized:
		var gm_node: = get_parent()
		row_selector.configure_from_grid(gm_node.get("grid_manager") as GridManager if gm_node != null else null, GridManager.ROWS)
	var diff: = 1.0 if not RunData.current_map.is_empty() else (theme.difficulty_scale if theme else 1.0)
	var d_cfg: = DifficultyConfig.get_tier(RunData.difficulty_id)
	var is_elite: = str(wave_mod.get("id", "")) == "elite"
	var is_boss_mod: = str(wave_mod.get("id", "")) == "boss"
	var act_hp: = 1.0; var act_spd: = 1.0; var g: = maxi(1, wave)
	dmg_mult = 1.0;boss_hp_mult = 4.2;boss_speed_mult = float(wave_mod.get("boss_speed_mult", 1.0));_hp_boost = maxf(0.01, hp_boost);_travel_boss_base_hp_mult = -1.0
	if not RunData.current_map.is_empty():
		var act_cfg: = TowerActConfig.get_act(RunData.current_act)
		act_hp = float(act_cfg.get("hp_mult", 1.0))
		if not is_elite and not is_boss_mod and not bool(wave_mod.get("travel_mode", false)):
			act_hp *= BalanceCurveService.get_act_entry_hp_mult(RunData.current_act, g)
		act_spd = float(act_cfg.get("speed_mult", 1.0))
		dmg_mult = BalanceCurveService.get_floor_dmg_mult(RunData.current_act, g, float(act_cfg.get("dmg_mult", 1.0)))
		boss_hp_mult = float(wave_mod.get("boss_hp_mult", act_cfg.get("boss_hp_mult", 4.2)))
	var gf: = (BalanceCurveService.get_progress_floor(g) - 1.0) if not RunData.current_map.is_empty() else float(g - 1)
	var node_hp_m: = (1.2 * float(wave_mod.get("elite_hp_mult", 1.0))) if is_elite else 1.0
	speed_mult = minf(MAX_ZOMBIE_SPEED_MULT, float(wave_mod.get("speed_mult", 1.0)) * act_spd * (1.00 + gf * 0.012) * float(d_cfg["speed_mult"]) * AscensionConfig.get_enemy_speed_mult(RunData))
	hp_mult = diff * act_hp * (1.0 + gf * 0.085 + gf * gf * 0.0038) * node_hp_m * float(d_cfg["hp_mult"]) * AscensionConfig.get_enemy_hp_mult(RunData, is_elite, is_boss_mod) * _hp_boost * EndingRouteService.get_enemy_hp_mult(RunData) * BossCurseService.get_overflow_enemy_hp_mult(RunData) * SecretSeedService.get_enemy_hp_mult(RunData)
	spawn_interval = maxf(0.48, (2.55 - gf * 0.105) * float(d_cfg["interval_mult"]) * AscensionConfig.get_spawn_interval_mult(RunData))
	if bool(wave_mod.get("travel_mode", false)):
		hp_mult = float(wave_mod.get("travel_hp_mult", hp_mult)) * _hp_boost
		speed_mult = minf(MAX_ZOMBIE_SPEED_MULT, float(wave_mod.get("travel_speed_mult", speed_mult)))
		dmg_mult = float(wave_mod.get("travel_dmg_mult", dmg_mult))
		boss_hp_mult = float(wave_mod.get("travel_boss_hp_mult", boss_hp_mult))
		_travel_boss_base_hp_mult = float(wave_mod.get("travel_boss_base_hp_mult", hp_mult / maxf(0.01, _hp_boost)))
		spawn_interval = float(wave_mod.get("travel_spawn_interval", spawn_interval))
	max_alive_zombies = int(wave_mod.get("max_alive_zombies", DEFAULT_MAX_ALIVE_ZOMBIES))

	var qres: = ZombieQueueBuilder.build_spawn_queue(preset_entries, wave, sub_wave_idx, wave_mod, d_cfg, RunData.current_act, spawn_interval, prepare_delay, RunData)
	spawn_queue.assign(qres["queue"] as Array)
	flag_ratios.assign(qres["flag_ratios"] as Array)
	spawn_interval = float(qres["spawn_interval"])
	wave_delay_timer = float(qres["wave_delay_timer"])
	total_spawn_count = maxi(1, spawn_queue.size());spawned_count = 0;defeated_count = 0
	flag_version += 1
	spawn_timer = 0.0;is_waiting_for_wave = true;is_spawning = true

func spawn_wave(wave_index: int) -> void :
	start_brotato_wave(wave_index, DataRegistry.get_theme(RunData.selected_theme_id), RunData.next_wave_mod)

func _process(delta: float) -> void :
	if not wave_active or clear_emitted:
		return
	spawn_rank_runtime.tick(delta, get_tree())
	if is_spawning:
		if debug_pause_spawning:
			return
		if is_waiting_for_wave:
			wave_delay_timer -= delta
			if wave_delay_timer <= 0.0:
				is_waiting_for_wave = false
				spawn_timer = 0.0
				if _sub_wave_idx == 0:
					Sfx.play("wave_horn", 0.02, -1.0)
			return

		spawn_timer -= delta
		if spawn_timer <= 0.0:
			if spawn_queue.size() > 0:
				var next_e: Dictionary = spawn_queue[spawn_queue.size() - 1]
				if max_alive_zombies > 0 and not bool(next_e.get("boss", false)) and _count_alive_zombies() >= max_alive_zombies:
					spawn_timer = 0.25
					return
				var index := spawn_rank_runtime.pick_queue_index(spawn_queue, RunData.wave_mowers_used)
				if index < 0:
					spawn_timer = 0.15
					return
				var entry := ZombieNaturalPool.sanitize_entry(spawn_queue[index])
				spawn_queue.remove_at(index)
				if entry.has("banner"):
					var b_val: = str(entry["banner"])
					var is_final_banner: = (b_val == "final" or ("最后" in b_val))
					Sfx.set_bgm_intensity(2 if is_final_banner else 1)
					var gm: = get_parent()
					if gm != null and gm.has_method("on_major_wave_banner"): gm.call("on_major_wave_banner", is_final_banner)
					var hud_n: = gm.get("hud") as Node if gm else null
					if hud_n != null and hud_n.has_method("show_wave_banner"):
						hud_n.call("show_wave_banner", "final" if is_final_banner else "huge")
					elif hud_n != null and hud_n.has_method("show_toast"):
						hud_n.call("show_toast", str(entry["banner"]), Color(1.0, 0.36, 0.32))
				_spawn_from_entry(entry)
				spawn_timer = float(entry.get("delay", spawn_interval))
			if spawn_queue.is_empty():
				is_spawning = false
		return

	_check_wave_cleared()

func _spawn_from_entry(entry: Dictionary) -> void :
	entry = ZombieDuckTube.prepare_spawn_entry(get_parent().get("grid_manager") as Node, SecretSeedWaterworld.sanitize_spawn_entry(get_parent().get("grid_manager") as Node, entry))
	if entry.is_empty(): return
	var type_id: = str(entry.get("id", "basic"))
	var scene: PackedScene = zombie_scenes.get(type_id, zombie_scenes.get("basic"))
	if scene == null:
		return

	var zombie: = scene.instantiate() as ZombieBase
	var z_data: = DataRegistry.get_zombie(type_id)
	var affinity: = RowSpawnSelector.resolve_zombie_affinity(z_data)
	if affinity == "water" and not row_selector.has_water_rows() and not bool(entry.get("debug_spawn", false)) and type_id not in ZombieDuckTube.IDS:
		type_id = "polevault" if zombie_scenes.has("polevault") else "basic"
		scene = zombie_scenes.get(type_id, zombie_scenes.get("basic"))
		if scene == null:
			zombie.queue_free();return
		zombie.queue_free()
		zombie = scene.instantiate() as ZombieBase
		z_data = DataRegistry.get_zombie(type_id)
		affinity = "land"
	zombie.is_golden = bool(entry.get("golden", false))
	zombie.is_boss = bool(entry.get("boss", false))
	var eff_hp_m: = (_travel_boss_base_hp_mult if _travel_boss_base_hp_mult > 0.0 else (hp_mult / maxf(0.01, _hp_boost))) if zombie.is_boss else hp_mult
	zombie.custom_hp_mult = eff_hp_m * (boss_hp_mult if zombie.is_boss else 1.0)
	zombie.custom_speed_mult = speed_mult * (boss_speed_mult if zombie.is_boss else 1.0)
	if zombie.is_boss and (EarlyBossCatalog.is_sample(type_id) or bool(RunData.next_wave_mod.get("absolute_base_stats",false))):
		zombie.custom_hp_mult = EarlyBossCatalog.absolute_hp_mult(type_id,RunData.next_wave_mod,RunData.difficulty_id,AscensionConfig.get_level(RunData))
		zombie.custom_speed_mult = EarlyBossCatalog.absolute_speed_mult(type_id,RunData.next_wave_mod,RunData.difficulty_id)
	if bool(entry.get("elite_captain", false)) and AscensionConfig.get_elite_cc_shield_charges(RunData) > 0:
		zombie.set_meta("asc_cc_shield", AscensionConfig.get_elite_cc_shield_charges(RunData))
	zombie.custom_dmg_mult = dmg_mult
	var local_w: = maxi(1, ((current_wave - 1) % TowerActConfig.LAYERS_PER_ACT) + 1)
	var is_el: = str(RunData.next_wave_mod.get("id", "")) == "elite"
	if type_id != "yeti_treasure":
		if entry.has("affix"):
			zombie.affix_id = str(entry["affix"])
		elif spawn_rank_runtime.rules.is_empty() or zombie.is_boss:
			zombie.affix_id = ZombieAffix.roll_affix(RunData.current_act, local_w, is_el, zombie.is_boss, _sub_wave_idx)
	if zombie.affix_id == "frenzied" and not spawn_rank_runtime.rules.is_empty():
		zombie.custom_speed_mult = minf(zombie.custom_speed_mult, MAX_ZOMBIE_SPEED_MULT / 1.25)
	if z_data: zombie.setup(z_data)
	var rank := int(entry.get("spawn_rank", -1))
	var chosen_row: = int(entry.get("row", -1))
	if affinity == "water" and chosen_row >= 0 and not row_selector.is_water_row(chosen_row) and not bool(entry.get("debug_spawn", false)) and type_id not in ZombieDuckTube.IDS:
		chosen_row = -1
	if chosen_row >= 0 and chosen_row < GridManager.ROWS:
		row_selector.record_spawn(chosen_row)
	else:
		chosen_row = row_selector.select_row(affinity, spawn_rank_runtime.row_weights(entry.get("row_weights", []), rank == 3))
		if chosen_row < 0: chosen_row = randi() % GridManager.ROWS
	zombie.row = chosen_row
	zombie.set_meta("spawn_rank", rank)
	spawn_rank_runtime.record(rank, chosen_row)
	var sx: float = 1320.0 + float(entry.get("formation_offset",0.0))
	var grid_n: Node = get_parent().get("grid_manager") as Node if get_parent() != null else null
	var def_pos: = Vector2(sx, RoofLayoutHelper.get_entity_ground_y(grid_n, zombie.row, sx))
	zombie.position = (entry["spawn_pos"] as Vector2) if (entry.has("spawn_pos") and entry["spawn_pos"] is Vector2) else def_pos
	get_parent().add_child(zombie)
	current_batch_initial_hp += maxf(0.0, zombie.current_health) + maxf(0.0, zombie.current_armor_health)
	current_batch_refs.append(weakref(zombie))
	ZombieSpatialCache.invalidate()
	if bool(entry.get("from_grave", false)) and zombie.anim_sprite != null:
		BodyShaderHelper.play_ground_rise(zombie, zombie.anim_sprite, zombie.position.y + 34.0, 0.55)
		Sfx.play("dirt_rise", 0.06, -4.0)
	elif row_selector.is_water_row(chosen_row) and (z_data == null or z_data.trait_id != "dolphin_leap"):
		Sfx.play("water_enter", 0.06, -3.0)
	if zombie.is_boss:
		if z_data == null or z_data.trait_id != "gargantuar_smash": Sfx.play("boss_siren", 0.02, -2.0)
		BossFsmController.attach_to_boss(zombie, null, BossSkillConfig.resolve_debug_boss(RunData.current_act, type_id, DataRegistry.get_theme(RunData.selected_theme_id)) if bool(entry.get("debug_spawn", false)) else BossSkillConfig.resolve_for_spawn(not RunData.current_map.is_empty(), RunData.current_act, type_id, DataRegistry.get_theme(RunData.selected_theme_id)))
	spawned_count = mini(spawned_count + 1, maxi(1, total_spawn_count))
	EventBus.zombie_spawned.emit(zombie);BattleMetricsService.record_zombie_spawn(zombie)

func _on_zombie_removed(_zombie: Node) -> void :
	defeated_count = mini(defeated_count + 1, maxi(1, total_spawn_count))
	_check_wave_cleared()

func _check_wave_cleared() -> void :
	if not wave_active or clear_emitted or debug_pause_progress:
		return
	if is_spawning or is_waiting_for_wave or not spawn_queue.is_empty():
		return
	if _count_alive_zombies() > 0 or ZombossDefeatFX.is_playing(get_tree()): return
	clear_emitted = true;wave_active = false;EventBus.all_zombies_defeated.emit()

func _count_alive_zombies() -> int:
	return ZombieSpatialCache.count_alive(get_tree())

func get_current_batch_remaining_hp() -> float:
	var total: float = 0.0
	for wr in current_batch_refs:
		if wr == null:
			continue
		var obj: Object = wr.get_ref()
		if obj == null or not is_instance_valid(obj) or not bool(obj.get("is_active")):
			continue
		total += maxf(0.0, float(obj.get("current_health"))) + maxf(0.0, float(obj.get("current_armor_health")))
	return total

func get_wave_progress() -> float:
	if clear_emitted:
		return 1.0
	var denom: = float(maxi(1, total_spawn_count))
	return clampf((float(spawned_count) / denom) * 0.94 + (float(defeated_count) / denom) * 0.06, 0.0, 1.0)

func get_flag_ratios() -> Array[float]:
	return flag_ratios

func has_spawn_rank_relief() -> bool:
	return spawn_rank_runtime.relief(RunData.wave_mowers_used)
