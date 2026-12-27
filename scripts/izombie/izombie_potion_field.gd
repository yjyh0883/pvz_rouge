extends RefCounted
class_name IZombiePotionField

const ACID_DEFENDERS: Array[String] = ["wallnut", "tall_nut", "pumpkin", "giant_wallnut"]


static func cast(mgr: IZombieGameManager, slot: int, point: Vector2, horizontal: bool) -> bool:
	if not IZombiePotionRuntime.can_cast(slot):
		return false
	var id: String = IZombiePotionRuntime.slot_id(slot)
	var targets: Array[Node2D] = find_targets(mgr, id, point, horizontal)
	if targets.is_empty():
		return false
	IZombiePotionRuntime.consume(slot)
	for target: Node2D in targets:
		if id == IZombiePotionCatalog.ACID:
			_apply_acid(target as PlantBase)
		else:
			IZombiePotionCombat.apply_to_zombie(target, id)
	var color: Color = IZombiePotionCatalog.get_offer(id)["color"]
	FeedbackFX.spawn_ring_burst(mgr, point, color, 54.0, 0.3)
	Sfx.play("card_ready", 0.06)
	return true


static func find_targets(mgr: IZombieGameManager, id: String, point: Vector2, horizontal: bool) -> Array[Node2D]:
	var targets: Array[Node2D] = []
	if not is_instance_valid(mgr) or mgr.stage_state != IZombieGameManager.StageState.PLAYING or not board_rect(id).has_point(point):
		return targets
	var grid: GridManager = mgr.grid_manager
	var cell: Vector2i = grid.world_to_grid(point)
	if id == IZombiePotionCatalog.ACID:
		for area_cell: Vector2i in area_cells(cell, id, horizontal):
			if not mgr.is_row_locked(cell.y) and not mgr.is_row_locked(area_cell.y):
				_add_plants(grid, area_cell, targets)
		return targets
	var rage: bool = id == IZombiePotionCatalog.RAGE
	for candidate: Node in ZombieSpatialCache.get_all(mgr.get_tree()):
		var zombie: ZombieBase = candidate as ZombieBase
		if not is_instance_valid(zombie) or not zombie.is_active or zombie.is_queued_for_deletion() or zombie.is_in_group(IZombieBoardHelper.DECOY_GROUP):
			continue
		if ZombieExtendedTraits.is_underground(zombie) or (id == IZombiePotionCatalog.CLOAK and (mgr.is_row_locked(zombie.row) or zombie.is_eating)):
			continue
		if rage:
			var offset: Vector2i = (grid.world_to_grid(zombie.position) - cell).abs()
			if offset.x > 1 or offset.y > 1 or ZombieExtendedTraits.is_flying(zombie) or not board_rect(id).has_point(zombie.position):
				continue
		elif zombie.row != cell.y or absf(zombie.position.x - point.x) > 52.0:
			continue
		targets.append(zombie)
	targets.sort_custom( func(a: Node2D, b: Node2D) -> bool:
		return a.position.distance_squared_to(point) < b.position.distance_squared_to(point))
	targets.resize(mini(targets.size(), 3 if rage else 1))
	return targets


static func area_cells(cell: Vector2i, id: String, horizontal: bool) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if id == IZombiePotionCatalog.RAGE:
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				cells.append(cell + Vector2i(dx, dy))
	elif id == IZombiePotionCatalog.ACID or id == IZombiePotionCatalog.CATALYST:
		var axis: Vector2i = Vector2i.RIGHT if horizontal else Vector2i.DOWN
		cells.assign([cell - axis, cell, cell + axis])
	else:
		cells.append(cell)
	return cells


static func board_rect(id: String) -> Rect2:
	var right_margin: float = 0.0 if id == IZombiePotionCatalog.ACID else 80.0
	return Rect2(Vector2(GridManager.GRID_START_X, GridManager.GRID_START_Y), 
		GridManager.CELL_SIZE * Vector2(GridManager.COLS, GridManager.ROWS) + Vector2(right_margin, 0.0))


static func detonate_catalyst(mgr: IZombieGameManager, source: Node) -> void :
	if not IZombiePotionCombat.consume_mark(source, IZombiePotionCombat.CATALYST):
		return
	var center: Vector2 = (source as Node2D).position
	var grid_cell: Vector2i = mgr.grid_manager.world_to_grid(center)
	var targets: Array[Node2D] = []
	for cell: Vector2i in area_cells(grid_cell, IZombiePotionCatalog.CATALYST, false):
		_add_plants(mgr.grid_manager, cell, targets)
	for plant: Node2D in targets:
		if is_instance_valid(plant) and bool(plant.get("is_active")):
			plant.call("take_damage", IZombieRogueRuntime.get_catalyst_damage())
	FeedbackFX.spawn_ring_burst(mgr, center, Color("ffd773"), 120.0, 0.4)


static func _add_plants(grid: GridManager, area_cell: Vector2i, targets: Array[Node2D]) -> void :
	var cell: Cell = grid.get_cell(area_cell.y, area_cell.x)
	if cell == null:
		return
	for entity: Node in [cell.current_plant, cell.shell_plant, cell.carrier_plant]:
		var plant: PlantBase = entity as PlantBase
		if is_instance_valid(plant) and plant.is_active and not plant in targets:
			targets.append(plant)


static func _apply_acid(plant: PlantBase) -> void :
	var share: float = (0.4 if plant.plant_data.plant_id in ACID_DEFENDERS else 0.25) + IZombieRogueRuntime.get_acid_bonus_share()
	var old_hp: float = plant.current_health
	plant.current_health = maxf(minf(old_hp, 1.0), old_hp - plant.max_effective_health * share)
	plant.refresh_damage_visuals(true)
	plant._hit_flash()
	plant._update_health_bar()
	IZombieCombatHooks.on_plant_damaged(plant, old_hp - plant.current_health, null)
