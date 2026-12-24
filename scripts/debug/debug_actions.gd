extends RefCounted
class_name DebugActions

## 调试面板核心操作（直接过关 / 任意种植 / 橡皮擦 / 任意放置僵尸 / 自定义跳关 / 资源与气象）


static func _rd(tree: SceneTree) -> Node:
	return tree.root.get_node_or_null("RunData") if tree != null else null


static func _dr(tree: SceneTree) -> Node:
	return tree.root.get_node_or_null("DataRegistry") if tree != null else null


static func _eb(tree: SceneTree) -> Node:
	return tree.root.get_node_or_null("EventBus") if tree != null else null


static func get_game_manager(tree: SceneTree) -> GameManager:
	return tree.get_first_node_in_group("game_manager") as GameManager if tree != null else null


static func add_sun(tree: SceneTree, amount: int) -> bool:
	var gm := get_game_manager(tree)
	if gm == null:
		return false
	gm.current_sun = clampi(gm.current_sun + amount, 0, gm.max_sun)
	var eb := _eb(tree)
	if eb != null:
		eb.emit_signal("sun_changed", gm.current_sun, amount)
	return true


static func add_gold(tree: SceneTree, amount: int) -> bool:
	var rd := _rd(tree)
	if rd == null:
		return false
	rd.call("add_gold", amount)
	return true


static func heal_full(tree: SceneTree) -> bool:
	var rd := _rd(tree)
	if rd == null:
		return false
	var max_hp := RunModifierHelper.get_max_lives(rd)
	rd.set("run_lives", max_hp)
	rd.call("repair_all_mowers")
	var gm := get_game_manager(tree)
	if gm != null:
		gm.lives = max_hp
		if gm.hud != null and gm.hud.has_method("update_lives"):
			gm.hud.update_lives(gm.lives)
	return true


static func unlock_all_plants_to_deck(tree: SceneTree) -> int:
	var rd := _rd(tree)
	var dr := _dr(tree)
	if rd == null or dr == null:
		return 0
	rd.set("card_slots", 12)
	var ids: Array = dr.call("get_all_plant_ids") as Array
	var added := 0
	var deck: Array = rd.get("deck") as Array
	for raw_id in ids:
		var pid := str(raw_id)
		var exists := false
		for slot in deck:
			if str((slot as Dictionary).get("plant_id", "")) == pid:
				exists = true
				break
		if not exists:
			deck.append({"plant_id": pid, "star": 1, "exp": 0, "lvl": 1})
			added += 1
	rd.call("_sync_unlocked_plants")
	var gm := get_game_manager(tree)
	if gm != null and gm.hud != null and gm.hud.has_method("_create_plant_cards"):
		gm.hud.call("_create_plant_cards")
	return deck.size()


static func kill_all_zombies(tree: SceneTree) -> int:
	if tree == null:
		return 0
	var count := 0
	for z_v in tree.get_nodes_in_group("zombies").duplicate():
		var z := z_v as Node
		if z == null or not is_instance_valid(z):
			continue
		if z.has_method("die"):
			z.call("die")
		else:
			z.queue_free()
		count += 1
	ZombieSpatialCache.invalidate()
	return count


static func skip_sub_wave(tree: SceneTree) -> bool:
	var gm := get_game_manager(tree)
	if gm == null or gm.game_state != GameManager.GameState.PLAYING:
		return false
	var sp := gm.zombie_spawner
	if sp != null:
		sp.debug_pause_progress = false
		sp.spawn_queue.clear()
		sp.is_spawning = false
		sp.is_waiting_for_wave = false
		sp.wave_delay_timer = 0.0
	kill_all_zombies(tree)
	var eb := _eb(tree)
	if eb != null:
		eb.emit_signal("all_zombies_defeated")
	return true


static func instant_win(tree: SceneTree) -> bool:
	var gm := get_game_manager(tree)
	if gm == null or gm.game_state != GameManager.GameState.PLAYING:
		return false
	var sp := gm.zombie_spawner
	if sp != null:
		sp.debug_pause_progress = false
		sp.clear_emitted = true
		sp.wave_active = false
		sp.is_spawning = false
		sp.is_waiting_for_wave = false
		sp.wave_delay_timer = 0.0
		sp.spawn_queue.clear()
	var wd := gm.wave_director
	if wd != null:
		wd.debug_pause_progress = false
		wd.batches.clear()
		wd.sub_index = wd.total_waves
		wd.set("_pending", false)
		wd.set("_timer", 0.0)
		wd.set_process(false)
	for z_v in tree.get_nodes_in_group("zombies").duplicate():
		var z := z_v as Node
		if z == null or not is_instance_valid(z):
			continue
		z.set("is_active", false)
		z.remove_from_group("zombies")
		z.queue_free()
	ZombieSpatialCache.invalidate()
	var eb := _eb(tree)
	if eb != null:
		eb.emit_signal("all_zombies_defeated")
	return true


static func clear_cell_plants(gm: GameManager, grid_pos: Vector2i) -> int:
	if gm == null or gm.grid_manager == null:
		return 0
	var cell := gm.grid_manager.get_cell(grid_pos.y, grid_pos.x)
	if cell == null:
		return 0
	var removed := 0
	for pair in [
		[cell.current_plant, "remove_plant"],
		[cell.shell_plant, "remove_shell"],
		[cell.carrier_plant, "remove_carrier"],
	]:
		var p := pair[0] as Node
		if p != null and is_instance_valid(p):
			p.queue_free()
			removed += 1
		if cell.has_method(str(pair[1])):
			cell.call(str(pair[1]))
	if removed > 0 and gm.hud != null:
		HudWidgetHelper.refresh_minimalist_counter(gm.hud)
	return removed


static func clear_all_plants(gm: GameManager) -> int:
	if gm == null or gm.grid_manager == null:
		return 0
	var n := gm.grid_manager.get_all_plants().size()
	gm.grid_manager.clear_all()
	if gm.hud != null:
		HudWidgetHelper.refresh_minimalist_counter(gm.hud)
	return n


static func place_plant_at(gm: GameManager, grid_pos: Vector2i, plant_id: String, star: int = 1, ignore_rules: bool = true) -> PlantBase:
	if gm == null or gm.grid_manager == null or not gm.is_inside_tree():
		return null
	var dr := _dr(gm.get_tree())
	var pd := dr.call("get_plant", plant_id) as PlantData if dr != null else null
	var cell := gm.grid_manager.get_cell(grid_pos.y, grid_pos.x)
	if pd == null or cell == null:
		return null
	var scene_path := "res://scenes/plants/%s.tscn" % plant_id
	if not ResourceLoader.exists(scene_path):
		return null
	var ps := load(scene_path) as PackedScene
	if ps == null:
		return null
	var is_carrier := plant_id in ["lily_pad", "flower_pot"]
	var is_shell := (plant_id == "pumpkin")
	if ignore_rules:
		if is_carrier and cell.carrier_plant != null and is_instance_valid(cell.carrier_plant):
			cell.carrier_plant.queue_free(); cell.remove_carrier()
		elif is_shell and cell.shell_plant != null and is_instance_valid(cell.shell_plant):
			cell.shell_plant.queue_free(); cell.remove_shell()
		elif (not is_carrier) and (not is_shell) and cell.current_plant != null and is_instance_valid(cell.current_plant):
			var old_plant: Node = cell.current_plant
			gm.grid_manager.remove_plant(grid_pos.y, grid_pos.x, old_plant)
			if is_instance_valid(old_plant):
				old_plant.queue_free()
	var plant := ps.instantiate() as PlantBase
	plant.setup(pd, clampi(star, 1, 4), cell.terrain_type, 0)
	var placed := gm.grid_manager.place_plant(plant, grid_pos.y, grid_pos.x)
	if not placed and ignore_rules:
		plant.grid_pos = grid_pos
		plant.position = gm.grid_manager.grid_to_world(grid_pos.y, grid_pos.x)
		if is_carrier:
			cell.set_carrier(plant)
		elif is_shell:
			cell.place_shell(plant)
		else:
			cell.current_plant = plant
			cell.is_occupied = true
		placed = true
	if not placed:
		plant.queue_free()
		return null
	gm.add_child(plant)
	var wpos := MultiCellHelper.compute_world_center(gm.grid_manager, grid_pos, pd)
	FeedbackFX.spawn_ring_burst(gm, wpos, Color(0.45, 1.0, 0.55, 0.85), 44.0, 0.24)
	if gm.hud != null:
		HudWidgetHelper.refresh_minimalist_counter(gm.hud)
	return plant


static func spawn_zombie_at(gm: GameManager, world_pos: Vector2, row: int, zombie_id: String, count: int = 1, affix_id: String = "", is_boss: bool = false) -> Array[ZombieBase]:
	var out: Array[ZombieBase] = []
	if gm == null or not gm.is_inside_tree():
		return out
	var dr := _dr(gm.get_tree())
	var zd := dr.call("get_zombie", zombie_id) as ZombieData if dr != null else null
	var scene_path := "res://scenes/zombies/%s.tscn" % zombie_id
	if not ResourceLoader.exists(scene_path):
		scene_path = "res://scenes/zombies/basic.tscn"
	var ps := load(scene_path) as PackedScene
	if ps == null:
		return out
	var safe_row := clampi(row, 0, GridManager.ROWS - 1)
	var duck_pos: Variant = ZombieDuckTube.pool_spawn_position(gm.grid_manager,safe_row,world_pos.x) if zombie_id in ZombieDuckTube.IDS else null
	if zombie_id in ZombieDuckTube.IDS and duck_pos == null: return out
	var eb := _eb(gm.get_tree())
	var rd := _rd(gm.get_tree())
	var act := int(rd.get("current_act")) if rd != null else 1
	var theme := dr.call("get_theme", str(rd.get("selected_theme_id"))) as ThemeData if (dr != null and rd != null) else null
	var eff_boss := is_boss or zombie_id == "dr_zomboss" or EarlyBossCatalog.is_sample(zombie_id)
	for i in range(maxi(1, count)):
		var zb := ps.instantiate() as ZombieBase
		zb.is_boss = eff_boss
		zb.custom_hp_mult = 4.2 if eff_boss else 1.0
		zb.affix_id = affix_id
		if zd != null:
			zb.setup(zd)
		zb.row = safe_row
		var off_x := float(i) * 18.0
		var off_y := float((i % 2) * 8 - (4 if count > 1 else 0))
		zb.position = ZombieDuckTube.pool_spawn_position(gm.grid_manager,safe_row,(duck_pos as Vector2).x-off_x) if duck_pos != null else Vector2(world_pos.x + off_x, world_pos.y + off_y)
		gm.add_child(zb)
		if eff_boss:
			BossFsmController.attach_to_boss(zb, null, BossSkillConfig.resolve_for_spawn(rd != null and not (rd.get("current_map") as Dictionary).is_empty(), act, zombie_id, theme))
		if eb != null:
			eb.emit_signal("zombie_spawned", zb)
		out.append(zb)
	if zombie_id == "dr_zomboss" and gm.get_tree() != null:
		var am := gm.get_tree().root.get_node_or_null("AudioManager")
		if am != null and str(am.get("current_bgm_id")) != "boss":
			am.call("play_bgm", "boss")
	ZombieSpatialCache.invalidate()
	return out


static func build_custom_battle_node(tree: SceneTree, opts: Dictionary) -> MapNode:
	return DebugLevelActions.build_custom_battle_node(tree, opts)


static func jump_to_custom_battle(tree: SceneTree, opts: Dictionary) -> bool:
	return DebugLevelActions.jump_to_custom_battle(tree, opts)


static func jump_to_act_map(tree: SceneTree, act_index: int) -> bool:
	return DebugLevelActions.jump_to_act_map(tree, act_index)


static func open_shop(tree: SceneTree) -> bool:
	return DebugLevelActions.open_shop(tree)
