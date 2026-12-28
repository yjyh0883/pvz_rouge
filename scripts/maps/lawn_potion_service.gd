extends RefCounted
class_name LawnPotionService

## 主线草坪邪恶药水系统（PvZ2 黑暗时代风味；复用 IZombiePotionCatalog & IZombiePotionCombat）
## 规则：
## - 仅黑夜/墓阵/2-3幕困难&精英/A3+常规战刷新；右 5..8 列空草坪/瓦片格，同屏上限 4 瓶
## - 地面僵尸踩喝触发完整药效（残余药渍 65% 弱化版 0.7x 时长）；飞行单位不触发
## - 植物基础阳光 <=50 种上药水格：炮灰枯萎不返阳，震碎留下 11s 残余药渍
## - 植物基础阳光 >=75 种上药水格：彻底吸收销毁药水，但挂载短益长弊负面（铲除强制0%返阳+5s格冷却）
## - 灰烬爆破可直接炸毁药水格

const MAX_ACTIVE_POTIONS: int = 4
const MIN_SPAWN_COL: int = 5
const MAX_SPAWN_COL: int = 8
const PUDDLE_DURATION: float = 11.0
const ABSORB_CELL_COOLDOWN: float = 5.0
const LOW_COST_THRESHOLD: int = 50
const HIGH_COST_THRESHOLD: int = 75
const POTION_IDS: Array[String] = [
	IZombiePotionCatalog.RAGE,
	IZombiePotionCatalog.GEL,
	IZombiePotionCatalog.CLOAK,
	IZombiePotionCatalog.CATALYST,
]
const META_POISONED: StringName = &"lawn_potion_debuff"
const META_NO_REFUND: StringName = &"lawn_potion_no_refund"
const META_LOCK_GLOVE: StringName = &"lawn_potion_lock_glove"
const META_CELL_LOCK_MS: StringName = &"lawn_potion_lock_until_ms"

static var _active: Dictionary = {}  # Vector2i -> {id, is_puddle, timer, node}


static func reset_battle() -> void:
	for k: Variant in _active.keys():
		var e: Dictionary = _active[k] as Dictionary
		var nv: Variant = e.get("node", null)
		if is_instance_valid(nv):
			(nv as Node).queue_free()
	_active.clear()


static func should_spawn_for_node(node: MapNode, asc: int = 0) -> bool:
	if node == null or not node.is_combat_node() or IZombieMode.is_active():
		return false
	if node.act_index == 1 and node.col <= 3 and node.node_type == MapNode.NodeType.BATTLE:
		return asc >= 11 and node.col >= 2
	if node.terrain_preset in ["graves", "cursed_crypt", "baiguling_ridge"]:
		return true
	if node.time_of_day == "night" and (node.act_index >= 2 or node.node_type == MapNode.NodeType.ELITE):
		return true
	if node.act_index >= 2 and (node.node_type == MapNode.NodeType.ELITE or node.is_hard_battle()):
		return true
	return (asc >= 3 and node.act_index >= 2) or (asc >= 11 and node.act_index >= 1)


static func count_active() -> int:
	_prune()
	return _active.size()


static func get_entry(gp: Vector2i) -> Dictionary:
	_prune()
	return (_active.get(gp, {}) as Dictionary)


static func is_cell_locked(cell: Node) -> bool:
	return cell != null and is_instance_valid(cell) and BattleClock.now_ms() < int(cell.get_meta(META_CELL_LOCK_MS, 0))


static func _prune() -> void:
	var dead: Array[Vector2i] = []
	for gp: Vector2i in _active.keys():
		var e: Dictionary = _active[gp] as Dictionary
		if e.is_empty():
			dead.append(gp)
	for gp: Vector2i in dead:
		_active.erase(gp)


static func spawn_random_potion(grid: GridManager, rng: RandomNumberGenerator = null, forced_id: String = "") -> bool:
	_prune()
	if grid == null or _active.size() >= MAX_ACTIVE_POTIONS:
		return false
	var cands: Array[Vector2i] = []
	for r: int in range(GridManager.ROWS):
		for c: int in range(MIN_SPAWN_COL, mini(MAX_SPAWN_COL + 1, GridManager.COLS)):
			var gp: Vector2i = Vector2i(c, r)
			if _active.has(gp):
				continue
			var cell: Cell = grid.get_cell(r, c)
			if cell == null or not cell.is_available or cell.is_occupied or cell.has_shell() or is_cell_locked(cell):
				continue
			if cell.terrain_type in [TerrainRule.TerrainType.WATER, TerrainRule.TerrainType.GRAVE, TerrainRule.TerrainType.LAVA_TILE]:
				continue
			cands.append(gp)
	if cands.is_empty():
		return false
	var use_r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		use_r.randomize()
	var picked_gp: Vector2i = cands[use_r.randi() % cands.size()]
	var pid: String = forced_id if (forced_id in POTION_IDS) else POTION_IDS[use_r.randi() % POTION_IDS.size()]
	return _place_entry(grid, picked_gp, pid, false, 0.0)


static func _place_entry(grid: GridManager, gp: Vector2i, pid: String, is_puddle: bool, dur: float) -> bool:
	var cell: Cell = grid.get_cell(gp.y, gp.x)
	if cell == null or cell.terrain_type == TerrainRule.TerrainType.WATER:
		return false
	remove_at(gp)
	var vis: Node2D = LawnPotionVisual.create(pid, is_puddle)
	if vis != null:
		vis.position = Vector2(0.0, 12.0)
		cell.add_child(vis)
	_active[gp] = {"id": pid, "is_puddle": is_puddle, "timer": dur, "node": vis}
	return true


static func remove_at(gp: Vector2i) -> void:
	if not _active.has(gp):
		return
	var e: Dictionary = _active[gp] as Dictionary
	var nv: Variant = e.get("node", null)
	if is_instance_valid(nv):
		if nv is CanvasItem: (nv as CanvasItem).hide()
		(nv as Node).queue_free()
	_active.erase(gp)


# Terrain transitions are authoritative: a bottle or puddle cannot exist on open water.
static func on_cell_flooded(cell: Cell) -> void:
	if cell == null or cell.terrain_type != TerrainRule.TerrainType.WATER:
		return
	var gp: Vector2i = cell.grid_pos
	var entry: Dictionary = _active.get(gp, {}) as Dictionary
	var vis: Variant = entry.get("node", null)
	# Do not clear another grid's entry in sandbox/editor initialization.
	if is_instance_valid(vis) and (vis as Node).get_parent() == cell:
		remove_at(gp)

static func destroy_by_ash(grid: GridManager, center: Vector2, radius: float) -> int:
	if grid == null or _active.is_empty():
		return 0
	var hits: Array[Vector2i] = []
	for gp: Vector2i in _active.keys():
		if grid.grid_to_world(gp.y, gp.x).distance_to(center) <= radius:
			hits.append(gp)
	for gp: Vector2i in hits:
		remove_at(gp)
	return hits.size()


static func destroy_in_row(grid: GridManager, row: int) -> int:
	if grid == null or _active.is_empty():
		return 0
	var hits: Array[Vector2i] = []
	for gp: Vector2i in _active.keys():
		if gp.y == row:
			hits.append(gp)
	for gp: Vector2i in hits:
		remove_at(gp)
	return hits.size()


static func tick(grid: GridManager, delta: float) -> void:
	LawnPotionPlantFx.tick_poisoned_plants(grid, delta)
	if grid == null or _active.is_empty():
		return
	var expired: Array[Vector2i] = []
	for gp: Vector2i in _active.keys():
		var e: Dictionary = _active[gp] as Dictionary
		var cell: Cell = grid.get_cell(gp.y, gp.x)
		if cell == null or cell.terrain_type == TerrainRule.TerrainType.WATER:
			expired.append(gp)
			continue
		if bool(e.get("is_puddle", false)):
			var rem: float = float(e.get("timer", 0.0)) - delta
			if rem <= 0.0:
				expired.append(gp)
			else:
				e["timer"] = rem
	for gp: Vector2i in expired:
		remove_at(gp)
	var tree: SceneTree = grid.get_tree() if grid.is_inside_tree() else null
	if tree == null:
		return
	for zv: Variant in tree.get_nodes_in_group("zombies"):
		var zb: Node2D = zv as Node2D
		if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")):
			continue
		if ZombieExtendedTraits.is_flying(zb):
			continue
		var zgp: Vector2i = grid.world_to_grid(zb.position)
		if _active.has(zgp):
			_zombie_drink(zb, zgp)


static func _zombie_drink(zb: Node2D, gp: Vector2i) -> void:
	var e: Dictionary = _active[gp] as Dictionary
	var pid: String = str(e.get("id", ""))
	var is_puddle: bool = bool(e.get("is_puddle", false))
	remove_at(gp)
	IZombiePotionCombat.apply_to_zombie(zb, pid)
	if is_puddle:
		_weaken_zombie_buff(zb, pid)
	if zb.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.76, 0.44, 1.0, 0.85), 44.0, 0.28)
		Sfx.play("armor_break", 0.12, -5.0)


static func _weaken_zombie_buff(zb: Node, pid: String) -> void:
	match pid:
		IZombiePotionCatalog.RAGE:
			zb.set_meta(IZombiePotionCombat.RAGE, IZombiePotionCombat.RAGE_TIME * 0.7)
			(zb.get("speed_factors") as FactorComposer).set_factor(IZombiePotionCombat.RAGE, 1.26)
		IZombiePotionCatalog.GEL:
			zb.set_meta(IZombiePotionCombat.SHIELD, minf(145.0, float(zb.get_meta(IZombiePotionCombat.SHIELD, 0.0))))
		IZombiePotionCatalog.CLOAK:
			zb.set_meta(IZombiePotionCombat.CLOAK, IZombiePotionCombat.CLOAK_TIME * 0.65)
		IZombiePotionCatalog.CATALYST:
			zb.set_meta(IZombiePotionCombat.CATALYST, IZombiePotionCombat.CATALYST_TIME * 0.7)
			(zb.get("speed_factors") as FactorComposer).set_factor(IZombiePotionCombat.CATALYST, 1.20)


static func on_plant_placed(grid: GridManager, plant: Node, pd: PlantData, gp: Vector2i) -> String:
	if grid == null or plant == null or pd == null or not _active.has(gp):
		return ""
	var e: Dictionary = _active[gp] as Dictionary
	var pid: String = str(e.get("id", ""))
	if bool(e.get("is_puddle", false)):
		return "puddle_persists"
	if pd.sun_cost <= LOW_COST_THRESHOLD:
		_place_entry(grid, gp, pid, true, PUDDLE_DURATION)
		plant.set("_suppress_combat_death", true)
		plant.call("die")
		return "withered_to_puddle"
	if pd.sun_cost >= HIGH_COST_THRESHOLD and pd.plant_id != "grave_buster":
		remove_at(gp)
		var cell: Cell = grid.get_cell(gp.y, gp.x)
		if cell != null:
			cell.set_meta(META_CELL_LOCK_MS, BattleClock.now_ms() + int(ABSORB_CELL_COOLDOWN * 1000.0))
		plant.set_meta(META_POISONED, pid)
		plant.set_meta(META_NO_REFUND, true)
		if pid == IZombiePotionCatalog.GEL:
			plant.set_meta(META_LOCK_GLOVE, true)
		LawnPotionPlantFx.apply_absorbed_effect(plant, pid)
		return "absorbed_debuff"
	return ""


static func is_plant_no_refund(plant: Node) -> bool:
	return plant != null and is_instance_valid(plant) and bool(plant.get_meta(META_NO_REFUND, false))


static func is_plant_glove_locked(plant: Node) -> bool:
	return plant != null and is_instance_valid(plant) and bool(plant.get_meta(META_LOCK_GLOVE, false))
