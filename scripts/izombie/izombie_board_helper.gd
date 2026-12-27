extends RefCounted
class_name IZombieBoardHelper



const DECOY_GROUP: StringName = &"izombie_decoys"


static func clear_stage_entities(mgr: Node, grid_manager: GridManager, brain_nodes: Array[Node2D]) -> void :
	if grid_manager != null:
		grid_manager.clear_all()
	var tree: = mgr.get_tree() if mgr != null else null
	if tree != null:
		for zv in tree.get_nodes_in_group("zombies"):
			if is_instance_valid(zv):
				zv.queue_free()
		for pv in tree.get_nodes_in_group("projectiles"):
			if is_instance_valid(pv):
				pv.queue_free()
	for b in brain_nodes:
		if is_instance_valid(b):
			b.queue_free()
	brain_nodes.clear()
	IZombieBossDirector.reset()
	ZombieSpatialCache.invalidate()


static func populate_board(mgr: Node, grid_manager: GridManager, board: Dictionary, plant_scene_cache: Dictionary) -> void :
	if grid_manager == null:
		return
	var rows_v: Variant = board.get("rows", [])
	if not (rows_v is Array):
		return
	var rows: = rows_v as Array
	for r in range(mini(GridManager.ROWS, rows.size())):
		var mod: = rows[r] as Dictionary
		if mod == null:
			continue
		var plants_v: Variant = mod.get("plants", [])
		if not (plants_v is Array):
			continue
		for p_entry in (plants_v as Array):
			if p_entry is Dictionary:
				var d: = p_entry as Dictionary
				var col: int = int(d.get("col", 0))
				var car: String = str(d.get("carrier", ""))
				if car != "":
					spawn_board_plant(mgr, grid_manager, plant_scene_cache, car, r, col, "carrier")
				spawn_board_plant(mgr, grid_manager, plant_scene_cache, str(d.get("id", "")), r, col, "main")
				var sh: String = str(d.get("shell", ""))
				if sh != "":
					spawn_board_plant(mgr, grid_manager, plant_scene_cache, sh, r, col, "shell")


static func spawn_board_plant(mgr: Node, grid_manager: GridManager, cache: Dictionary, plant_id: String, row: int, col: int, slot_kind: String = "main") -> Node:
	var pd: = DataRegistry.get_plant(plant_id)
	var cell: = grid_manager.get_cell(row, col)
	if pd == null or cell == null:
		return null
	if not cache.has(plant_id):
		var path: = "res://scenes/plants/%s.tscn" % plant_id
		if not ResourceLoader.exists(path):
			return null
		cache[plant_id] = load(path)
	var ps: = cache[plant_id] as PackedScene
	if ps == null:
		return null
	var plant: = ps.instantiate() as Node2D
	if plant.has_method("setup"):
		plant.call("setup", pd, 1, cell.terrain_type, 0)
	plant.position = grid_manager.grid_to_world(row, col)
	mgr.add_child(plant)

	if slot_kind == "carrier":
		cell.place_carrier(plant)
	elif slot_kind == "shell":
		cell.place_shell(plant)
	else:
		cell.place_plant(plant)
	IZombieCombatHooks.setup_plant_for_izombie(plant)
	return plant


static func spawn_brains(mgr: Node, brain_prop_x: float, brain_nodes: Array[Node2D]) -> void :
	var tex: = VisualAssets.get_texture("res://assets/ui/icon_brain.png")
	for r in range(GridManager.ROWS):
		var node: = Sprite2D.new()
		node.name = "Brain_%d" % r
		node.texture = tex
		node.position = Vector2(brain_prop_x, GridManager.GRID_START_Y + float(r) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
		node.scale = Vector2(1.45, 1.45)
		node.z_index = 4
		mgr.add_child(node)
		brain_nodes.append(node)


static func is_row_locked(grid_manager: GridManager, brains_eaten: Array[bool], row: int) -> bool:
	if row < 0 or row >= GridManager.ROWS or not brains_eaten[row]:
		return false
	if grid_manager == null:
		return true
	for p_v in grid_manager.get_plants_in_row(row):
		var p: = p_v as Node
		if p != null and is_instance_valid(p) and bool(p.get("is_active")) and IZombieCombatHooks.is_sun_producer(p):
			return false
	return true


static func is_global_safe_harvest(mgr: Node, grid_manager: GridManager, brains_eaten: Array[bool]) -> bool:
	if mgr == null or grid_manager == null or IZombieBossDirector.has_pending_drops():
		return false
	for p_v in grid_manager.get_all_plants():
		var pd: = (p_v as Node).get("plant_data") as PlantData if is_instance_valid(p_v) else null
		if pd != null and pd.plant_id == "cattail":
			return false
	var tree: = mgr.get_tree()
	var zombies: = tree.get_nodes_in_group("zombies") if tree != null else []
	var uncleared: = 0
	for r in range(GridManager.ROWS):
		if brains_eaten[r]:
			continue
		uncleared += 1
		for p_v in grid_manager.get_plants_in_row(r):
			if is_instance_valid(p_v) and bool(p_v.get("is_active")) and IZombieCombatHooks.is_plant_offensive_or_trap(p_v):
				return false
		for adj in [r - 1, r + 1]:
			if adj >= 0 and adj < GridManager.ROWS:
				for p_v in grid_manager.get_plants_in_row(adj):
					if is_instance_valid(p_v) and bool(p_v.get("is_active")) and IZombieCombatHooks.is_cross_lane_threat_plant(p_v):
						return false
		var has_advancing: = false
		for zv in zombies:
			if not is_instance_valid(zv) or not bool(zv.get("is_active")) or zv.is_in_group(DECOY_GROUP):
				continue
			if int(zv.call("get_row")) == r:
				var st: Variant = zv.get("trait_state")
				var rev: = st is Dictionary and str((st as Dictionary).get("digger_phase", "")) == "reverse_walk"
				if not rev:
					has_advancing = true
					break
		if not has_advancing:
			return false
	return uncleared > 0


static func load_zombie_scene(cache: Dictionary, zombie_id: String) -> PackedScene:
	if not cache.has(zombie_id):
		var zpath: = "res://scenes/zombies/%s.tscn" % zombie_id
		if not ResourceLoader.exists(zpath):
			return null
		cache[zombie_id] = load(zpath)
	return cache[zombie_id] as PackedScene


static func create_zombie(ps: PackedScene, zd: ZombieData, row: int, wpos: Vector2) -> ZombieBase:
	var zb: = ps.instantiate() as ZombieBase
	zb.row = row
	zb.position = wpos
	zb.setup(zd)
	return zb


static func spawn_iz_zombie(mgr: Node, ps: PackedScene, zd: ZombieData, zombie_id: String, row: int, wpos: Vector2, is_clone: bool, paid_cost: int = 0) -> ZombieBase:
	var zb: ZombieBase = create_zombie(ps, zd, row, wpos)
	zb.set_meta("iz_deploy_id", zombie_id)
	if paid_cost > 0 and not is_clone: zb.set_meta("iz_paid_cost", paid_cost)
	if zombie_id == IZombieLabCatalog.FUSE_VAULT_SHIELD: zb.set_meta("iz_vault_shield", true)
	elif zombie_id == IZombieLabCatalog.FUSE_BUCKET_CATAPULT: zb.set_meta("iz_bucket_catapult", true); zb.current_armor_health += 180.0
	elif zombie_id == IZombieLabCatalog.FUSE_DIGGER_JACK: zb.set_meta("iz_digger_jack", true)
	mgr.add_child(zb)
	if zombie_id == "imp":
		zb.current_health = 70.0
		zb.speed = 52.0
		zb.set_meta("affix_max_hp", 70.0)
	IZombieRogueRuntime.apply_deploy_buffs(zb, zombie_id, row, is_clone)
	IZombieLabRuntime.apply_stage_experiment_buffs(zb)
	IZombieUpgradeService.apply_upgrade_buffs(zb, zombie_id)
	zb._update_health_bar()
	EventBus.zombie_spawned.emit(zb)
	return zb
