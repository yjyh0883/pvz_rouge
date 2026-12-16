extends Node
class_name ZombieSpawner

## 僵尸生成器 (ZombieSpawner)
## 参照经典 PvZ 难度曲线：开局探测 -> 中段压力/旗帜小潮 -> 终段旗帜总攻
## 出怪队列清空后逐帧巡检存活数，漏怪或异常移除也能正常结束波次

var current_wave: int = 1
var spawn_queue: Array[Dictionary] = []
var spawn_timer: float = 0.0
var spawn_interval: float = 2.0
var is_spawning: bool = false
var wave_delay_timer: float = 0.0
var is_waiting_for_wave: bool = false
var speed_mult: float = 1.0
var hp_mult: float = 1.0
var dmg_mult: float = 1.0
var boss_hp_mult: float = 3.4
var _sub_wave_idx: int = 0
var row_selector: RowSpawnSelector = RowSpawnSelector.new()

## 本波是否处于"进行中"（已开波、尚未收口）
var wave_active: bool = false
## 本波是否已发出 all_zombies_defeated，防止重复触发
var clear_emitted: bool = false

var level_manager: LevelManager
var zombie_scenes: Dictionary = {}
var total_spawn_count: int = 0
var spawned_count: int = 0
var defeated_count: int = 0
var flag_ratios: Array[float] = []
var flag_version: int = 0


func _ready() -> void:
	add_to_group("zombie_spawner")
	_build_zombie_scene_cache()
	EventBus.zombie_died.connect(_on_zombie_removed)
	EventBus.zombie_reached_house.connect(_on_zombie_removed)

func _build_zombie_scene_cache() -> void:
	zombie_scenes.clear()
	for zombie_id in DataRegistry.get_all_zombie_ids():
		var scene_path := "res://scenes/zombies/%s.tscn" % zombie_id
		if ResourceLoader.exists(scene_path):
			zombie_scenes[zombie_id] = load(scene_path)


func start_brotato_wave(wave: int, theme: ThemeData, wave_mod: Dictionary) -> void:
	var d_cfg := DifficultyConfig.get_tier(RunData.difficulty_id)
	var budget := int(round((105.0 + float(wave - 1) * 75.0) * (theme.difficulty_scale if theme else 1.0) * float(wave_mod.get("count_mult", 1.0)) * float(d_cfg["budget_mult"])))
	var max_threat := 22 if wave <= 1 else (26 if wave == 2 else 999)
	var fallback_tags: Array[String] = ["common"]
	var pool := DataRegistry.query_zombies_by_tags(theme.zombie_pool_tags if theme else fallback_tags, max_threat)
	if pool.is_empty():
		pool = DataRegistry.query_zombies_by_tags(fallback_tags, max_threat)
	var gm_p := get_parent()
	row_selector.configure_from_grid(gm_p.get("grid_manager") as GridManager if gm_p != null else null, GridManager.ROWS)
	var allow_water := row_selector.has_water_rows()
	var filtered: Array[ZombieData] = []
	for item in pool:
		var zd_chk := item as ZombieData
		if zd_chk != null and (allow_water or RowSpawnSelector.resolve_zombie_affinity(zd_chk) != "water"):
			filtered.append(zd_chk)
	if not filtered.is_empty(): pool = filtered
	var entries: Array[Dictionary] = []
	if str(wave_mod.get("id", "")) == "elite":
		var elite_id := "frost_bucket" if (theme != null and theme.theme_id == "frostbite_cave") else ("newspaper" if (theme != null and theme.theme_id == "mist_night") else "bucket")
		entries.append({"id": elite_id, "golden": false}); budget -= 35
	while budget > 0 and pool.size() > 0:
		var zd: ZombieData = pool[randi() % pool.size()]
		if wave == 1 and not (zd.zombie_id in ["basic", "cone"]):
			entries.append({"id": "basic", "golden": false}); budget -= 10
		else:
			entries.append({"id": zd.zombie_id, "golden": false}); budget -= maxi(8, zd.threat_cost)
	entries.append({"id": "flag", "golden": false, "wave_lead": true})
	var yeti_rng := RandomNumberGenerator.new(); yeti_rng.randomize()
	var yeti_n := EconomyService.should_inject_yeti(wave, MapNode.NodeType.BATTLE, str(wave_mod.get("id", "")), yeti_rng)
	for _yi in range(yeti_n):
		entries.append({"id": "yeti_treasure", "golden": true, "yeti": true})
	if wave >= RunData.max_waves and theme:
		entries.append({"id": theme.boss_zombie_id, "golden": true, "boss": true})
	start_node_wave(wave, theme, wave_mod, entries)


func start_node_wave(wave: int, theme: ThemeData, wave_mod: Dictionary, preset_entries: Array, prepare_delay: float = -1.0, hp_boost: float = 1.0, sub_wave_idx: int = 0) -> void:
	current_wave = wave; _sub_wave_idx = sub_wave_idx; clear_emitted = false; wave_active = true; spawn_queue.clear()
	if sub_wave_idx == 0 or not row_selector._initialized:
		var gm_node := get_parent()
		row_selector.configure_from_grid(gm_node.get("grid_manager") as GridManager if gm_node != null else null, GridManager.ROWS)
	var diff := theme.difficulty_scale if theme else 1.0
	var d_cfg := DifficultyConfig.get_tier(RunData.difficulty_id)
	var is_elite := str(wave_mod.get("id", "")) == "elite"
	var is_boss_mod := str(wave_mod.get("id", "")) == "boss"
	var act_hp := 1.0; var act_spd := 1.0; var g := maxi(1, wave)
	dmg_mult = 1.0; boss_hp_mult = 5.0
	if not RunData.current_map.is_empty():
		var act_cfg := TowerActConfig.get_act(RunData.current_act)
		act_hp = float(act_cfg.get("hp_mult", 1.0))
		act_spd = float(act_cfg.get("speed_mult", 1.0))
		dmg_mult = float(act_cfg.get("dmg_mult", 1.0))
		boss_hp_mult = float(act_cfg.get("boss_hp_mult", 5.0))
	var gf := float(g - 1)
	var node_hp_m := 1.20 if is_elite else (1.18 if is_boss_mod else 1.0)
	speed_mult = float(wave_mod.get("speed_mult", 1.0)) * act_spd * (0.96 + gf * 0.014) * float(d_cfg["speed_mult"])
	hp_mult = diff * act_hp * (1.0 + gf * 0.095 + gf * gf * 0.0085) * node_hp_m * float(d_cfg["hp_mult"]) * hp_boost
	spawn_interval = maxf(0.65, (2.65 - gf * 0.095) * float(d_cfg["interval_mult"]))

	var light: Array[Dictionary] = []; var heavy: Array[Dictionary] = []
	var yeti_list: Array[Dictionary] = []; var boss_list: Array[Dictionary] = []
	var flag_lead: Dictionary = {}
	for item in preset_entries:
		var d: Dictionary = (item as Dictionary).duplicate()
		if bool(d.get("boss", false)): boss_list.append(d)
		elif str(d.get("id", "")) == "yeti_treasure" or bool(d.get("yeti", false)): yeti_list.append(d)
		elif bool(d.get("wave_lead", false)) or str(d.get("id", "")) == "flag":
			if flag_lead.is_empty(): flag_lead = d
		elif str(d.get("id", "")) in ["bucket", "frost_bucket", "newspaper", "screendoor", "football", "jackinthebox", "zomboni", "dancing", "gargantuar", "catapult", "ladder"]: heavy.append(d)
		else: light.append(d)
	light.shuffle(); heavy.shuffle()
	var is_boss_wave := str(wave_mod.get("id", "")) == "boss" or not boss_list.is_empty()
	if is_boss_wave:
		spawn_interval = maxf(spawn_interval, (1.85 - float(maxi(0, RunData.current_act - 1)) * 0.25) * float(d_cfg["interval_mult"]))

	var main_pool: Array[Dictionary] = []
	var rush_delay := maxf(0.55, spawn_interval * 0.62)
	if sub_wave_idx == 0:
		var opener_target := 4 if (wave <= 3 or is_boss_wave) else 3
		var openers: Array[Dictionary] = []
		for idx in range(light.size() - 1, -1, -1):
			if openers.size() >= opener_target: break
			if str(light[idx].get("id", "")) == "basic":
				openers.append(light[idx]); light.remove_at(idx)
		while openers.size() < opener_target and light.size() > 0: openers.append(light.pop_back())
		var opener_delay := maxf(2.0, (4.4 - gf * 0.16) * float(d_cfg["interval_mult"]))
		if is_boss_wave: opener_delay = maxf(opener_delay, 3.6 * float(d_cfg["interval_mult"]))
		for op in openers: op["delay"] = opener_delay
		main_pool.append_array(light); main_pool.append_array(heavy); main_pool.shuffle()
		for mp in main_pool: mp["delay"] = spawn_interval
		var y_idx := mini(main_pool.size(), maxi(1, main_pool.size() / 2))
		for yt in yeti_list: yt["delay"] = spawn_interval; main_pool.insert(y_idx, yt)
		for i in range(boss_list.size() - 1, -1, -1): boss_list[i]["delay"] = 1.6; spawn_queue.append(boss_list[i])
		if not flag_lead.is_empty():
			flag_lead["delay"] = 5.0 if is_boss_wave else 2.5
			if not flag_lead.has("banner"): flag_lead["banner"] = "final"
			spawn_queue.append(flag_lead)
		for i in range(main_pool.size() - 1, -1, -1): spawn_queue.append(main_pool[i])
		for i in range(openers.size() - 1, -1, -1): spawn_queue.append(openers[i])
	else:
		main_pool.append_array(light); main_pool.append_array(heavy); main_pool.shuffle()
		var item_delay := rush_delay if not flag_lead.is_empty() else spawn_interval
		for mp in main_pool: mp["delay"] = item_delay
		var y_idx := mini(main_pool.size(), maxi(1, main_pool.size() / 2))
		for yt in yeti_list: yt["delay"] = item_delay; main_pool.insert(y_idx, yt)
		for i in range(boss_list.size() - 1, -1, -1): boss_list[i]["delay"] = 1.6; spawn_queue.append(boss_list[i])
		for i in range(main_pool.size() - 1, -1, -1): spawn_queue.append(main_pool[i])
		if not flag_lead.is_empty():
			flag_lead["delay"] = 1.2 if is_boss_wave else 0.9
			if str(flag_lead.get("banner", "")) != "final": flag_lead.erase("banner")
			spawn_queue.append(flag_lead)

	if spawn_queue.is_empty(): spawn_queue.append({"id": "basic", "golden": false, "delay": 1.2})
	total_spawn_count = maxi(1, spawn_queue.size()); spawned_count = 0; defeated_count = 0
	flag_ratios.clear()
	for idx in range(spawn_queue.size() - 1, -1, -1):
		var q_entry: Dictionary = spawn_queue[idx]
		if q_entry.has("banner"):
			flag_ratios.append(clampf(float(spawn_queue.size() - 1 - idx) / float(total_spawn_count), 0.14, 0.96) * 0.94)
	if flag_ratios.is_empty() and not flag_lead.is_empty(): flag_ratios.append(0.94)
	flag_version += 1
	if wave == 1: wave_delay_timer = 7.0
	elif is_boss_wave: wave_delay_timer = clampf(5.5 * float(d_cfg["interval_mult"]), 3.5, 7.5)
	else: wave_delay_timer = clampf((5.8 if wave <= 2 else (4.6 if wave <= 4 else 3.5)) * float(d_cfg["interval_mult"]), 3.0, 8.0)
	if prepare_delay >= 0.0: wave_delay_timer = prepare_delay
	spawn_timer = 0.0; is_waiting_for_wave = true; is_spawning = true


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
				if _sub_wave_idx == 0:
					Sfx.play("wave_horn", 0.02, -1.0)
			return

		spawn_timer -= delta
		if spawn_timer <= 0.0:
			if spawn_queue.size() > 0:
				var entry: Dictionary = spawn_queue.pop_back()
				if entry.has("banner"):
					var b_val := str(entry["banner"])
					var is_final_banner := (b_val == "final" or ("最后" in b_val))
					Sfx.set_bgm_intensity(2 if is_final_banner else 1)
					var gm := get_parent()
					var hud_n := gm.get("hud") as Node if gm else null
					if hud_n != null and hud_n.has_method("show_wave_banner"):
						hud_n.call("show_wave_banner", "final" if is_final_banner else "huge")
					elif hud_n != null and hud_n.has_method("show_toast"):
						hud_n.call("show_toast", str(entry["banner"]), Color(1.0, 0.36, 0.32))
				_spawn_from_entry(entry)
				spawn_timer = float(entry.get("delay", spawn_interval))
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
	var affinity := RowSpawnSelector.resolve_zombie_affinity(z_data)
	if affinity == "water" and not row_selector.has_water_rows():
		type_id = "polevault" if zombie_scenes.has("polevault") else "basic"
		scene = zombie_scenes.get(type_id, zombie_scenes.get("basic"))
		if scene == null:
			zombie.queue_free(); return
		zombie.queue_free()
		zombie = scene.instantiate() as ZombieBase
		z_data = DataRegistry.get_zombie(type_id)
		affinity = "land"
	zombie.is_golden = bool(entry.get("golden", false))
	zombie.is_boss = bool(entry.get("boss", false))
	zombie.custom_hp_mult = hp_mult * (boss_hp_mult if zombie.is_boss else 1.0)
	zombie.custom_speed_mult = speed_mult
	zombie.custom_dmg_mult = dmg_mult
	var local_w := maxi(1, ((current_wave - 1) % TowerActConfig.LAYERS_PER_ACT) + 1)
	var is_el := str(RunData.next_wave_mod.get("id", "")) == "elite"
	if type_id != "yeti_treasure":
		zombie.affix_id = str(entry.get("affix", ZombieAffix.roll_affix(RunData.current_act, local_w, is_el, zombie.is_boss, _sub_wave_idx)))
	if z_data: zombie.setup(z_data)
	var chosen_row := int(entry.get("row", -1))
	if affinity == "water" and chosen_row >= 0 and not row_selector.is_water_row(chosen_row):
		chosen_row = -1
	if chosen_row >= 0 and chosen_row < GridManager.ROWS:
		row_selector.record_spawn(chosen_row)
	else:
		chosen_row = row_selector.select_row(affinity, entry.get("row_weights", []))
		if chosen_row < 0: chosen_row = randi() % GridManager.ROWS
	zombie.row = chosen_row
	var def_pos := Vector2(1320.0, GridManager.GRID_START_Y + zombie.row * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
	zombie.position = (entry["spawn_pos"] as Vector2) if (entry.has("spawn_pos") and entry["spawn_pos"] is Vector2) else def_pos
	get_parent().add_child(zombie)
	if bool(entry.get("from_grave", false)) and zombie.anim_sprite != null:
		BodyShaderHelper.play_ground_rise(zombie, zombie.anim_sprite, zombie.position.y + 34.0, 0.55)
		Sfx.play("dirt_rise", 0.06, -4.0)
	if zombie.is_boss: BossFsmController.attach_to_boss(zombie, DataRegistry.get_theme(RunData.selected_theme_id))
	spawned_count = mini(spawned_count + 1, maxi(1, total_spawn_count))
	EventBus.zombie_spawned.emit(zombie)


func _on_zombie_removed(_zombie: Node) -> void:
	defeated_count = mini(defeated_count + 1, maxi(1, total_spawn_count))
	_check_wave_cleared()


func _check_wave_cleared() -> void:
	if not wave_active or clear_emitted:
		return
	if is_spawning or is_waiting_for_wave or not spawn_queue.is_empty():
		return
	if _count_alive_zombies() > 0: return
	clear_emitted = true; wave_active = false; EventBus.all_zombies_defeated.emit()

func _count_alive_zombies() -> int:
	var count := 0; var parent := get_parent()
	if parent:
		for child in parent.get_children():
			if child is ZombieBase and child.is_active: count += 1
	return count


func get_wave_progress() -> float:
	if clear_emitted:
		return 1.0
	var denom := float(maxi(1, total_spawn_count))
	return clampf((float(spawned_count) / denom) * 0.94 + (float(defeated_count) / denom) * 0.06, 0.0, 1.0)


func get_flag_ratios() -> Array[float]:
	return flag_ratios
