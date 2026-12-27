extends PlantBase
class_name GraveBuster

## 墓碑吞噬者：
## - 种于墓碑格：2.5s 吞噬破墓（期间免疫友方子弹提前打爆），3★+ 转永久能量砖（每战上限 2 块）
## - 种于空地：化作低频石像提供邻格光环（1阶十字+8%伤，2阶十字+10%伤/+6%速，3阶3×3+12%伤/+10%速）
## - 豁免 LawnPotionService 75☀ 强吸药水中毒

const CHOMP_DURATION: float = 2.5
const MAX_POWER_TILES_PER_BATTLE: int = 2
const META_PROTECTED: StringName = &"grave_buster_protected"

static var _battle_power_tiles_created: int = 0

var is_eating_grave: bool = false
var _eat_timer: float = 0.0
var _target_cell: Cell = null


static func reset_battle_counter() -> void:
	_battle_power_tiles_created = 0


func _setup_visuals() -> void:
	super._setup_visuals()
	if anim_sprite:
		anim_sprite.position = Vector2(0.0, 12.0)


func _ready() -> void:
	super._ready()
	var grid := _get_grid_manager()
	if grid != null:
		var cell: Cell = grid.get_cell(grid_pos.y, grid_pos.x)
		if cell != null and cell.terrain_type == TerrainRule.TerrainType.GRAVE:
			_begin_eating(cell)


func _begin_eating(cell: Cell) -> void:
	is_eating_grave = true
	_target_cell = cell
	_eat_timer = CHOMP_DURATION
	cell.set_meta(META_PROTECTED, true)
	Sfx.play("grave_buster_chomp", 0.05, -2.0)


func _attack_process(delta: float) -> void:
	if not is_eating_grave:
		return
	_eat_timer -= delta
	if _eat_timer > 0.0:
		return
	_finish_eating()


func _finish_eating() -> void:
	is_eating_grave = false
	if _target_cell != null and is_instance_valid(_target_cell):
		_target_cell.remove_meta(META_PROTECTED)
		var next_t: int = TerrainRule.TerrainType.GRASS
		if star_level >= 3 and _battle_power_tiles_created < MAX_POWER_TILES_PER_BATTLE:
			next_t = TerrainRule.TerrainType.POWER_TILE
			_battle_power_tiles_created += 1
		GraveCombatHelper.sync_cell_reset(_target_cell, next_t)
		_target_cell.set_terrain_type(next_t)
	if not IZombieMode.is_active():
		EventBus.sun_collected.emit(40 if star_level >= 4 else 25)
	var grid := _get_grid_manager()
	if grid != null:
		grid.remove_plant(grid_pos.y, grid_pos.x, self)
	is_active = false
	queue_free()


func _exit_tree() -> void:
	if _target_cell != null and is_instance_valid(_target_cell) and _target_cell.has_meta(META_PROTECTED):
		_target_cell.remove_meta(META_PROTECTED)


static func get_statue_aura(plant: Node) -> Dictionary:
	var best_dmg: float = 0.0
	var best_spd: float = 0.0
	if plant == null or not is_instance_valid(plant) or not plant.is_inside_tree():
		return {"dmg": 0.0, "spd": 0.0}
	var grid := plant.get_tree().get_first_node_in_group("grid_manager") as GridManager
	if grid == null:
		return {"dmg": 0.0, "spd": 0.0}
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	for dr: int in [-1, 0, 1]:
		for dc: int in [-1, 0, 1]:
			if dr == 0 and dc == 0:
				continue
			var c: Cell = grid.get_cell(gp.y + dr, gp.x + dc)
			if c == null or not c.is_occupied or not is_instance_valid(c.current_plant):
				continue
			var pd := c.current_plant.get("plant_data") as PlantData
			if pd == null or pd.plant_id != "grave_buster":
				continue
			var st: int = int(c.current_plant.get("star_level"))
			var is_cross: bool = (dr == 0 or dc == 0)
			if st >= 3:
				best_dmg = maxf(best_dmg, 0.12)
				best_spd = maxf(best_spd, 0.10)
			elif is_cross and st == 2:
				best_dmg = maxf(best_dmg, 0.10)
				best_spd = maxf(best_spd, 0.06)
			elif is_cross:
				best_dmg = maxf(best_dmg, 0.08)
	return {"dmg": best_dmg, "spd": best_spd}
