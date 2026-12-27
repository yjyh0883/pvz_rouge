extends RefCounted
class_name IZombieGraveDrop


const SELECTION_ID: String = "grave_drop"
const SUN_COST: int = 35
const COOLDOWN: float = 24.0
const LIFETIME: float = 6.0
const COLOR: Color = Color(0.77, 0.59, 1.0, 0.92)


static func can_target(mgr: IZombieGameManager, cell_pos: Vector2i) -> bool:
	if mgr == null or mgr.stage_state != IZombieGameManager.StageState.PLAYING:
		return false
	if IZombieRogueRuntime.grave_drop_cd_remaining > 0.0 or mgr.current_sun < SUN_COST:
		return false
	if cell_pos.x < 1 or cell_pos.x >= mgr.white_line_col or mgr.is_row_locked(cell_pos.y):
		return false
	var cell: Cell = mgr.grid_manager.get_cell(cell_pos.y, cell_pos.x)
	if cell == null or cell.is_occupied or not cell.is_available:
		return false
	for col: int in range(cell_pos.x):
		var front: Cell = mgr.grid_manager.get_cell(cell_pos.y, col)
		if is_instance_valid(front.current_plant) and bool(front.current_plant.get("is_active")):
			return true
	return false


static func try_cast(mgr: IZombieGameManager, world_pos: Vector2) -> bool:
	if mgr == null:
		return false
	var board_rect: = Rect2(Vector2(GridManager.GRID_START_X, GridManager.GRID_START_Y), 
		GridManager.CELL_SIZE * Vector2(mgr.white_line_col, GridManager.ROWS))
	if not board_rect.has_point(world_pos):
		return false
	var cell_pos: Vector2i = mgr.grid_manager.world_to_grid(world_pos)
	if not can_target(mgr, cell_pos):
		return false
	var data: ZombieData = DataRegistry.get_zombie("basic")
	var scene: PackedScene = IZombieBoardHelper.load_zombie_scene(mgr._zombie_scene_cache, "basic")
	if scene == null or data == null:
		return false
	var center: Vector2 = mgr.grid_manager.grid_to_world(cell_pos.y, cell_pos.x)
	var decoy: ZombieBase = IZombieBoardHelper.create_zombie(scene, data, cell_pos.y, center)
	decoy.custom_hp_mult = 0.5
	decoy.custom_dmg_mult = 0.0
	decoy.add_to_group(IZombieBoardHelper.DECOY_GROUP)
	mgr.current_sun -= SUN_COST
	IZombieRogueRuntime.grave_drop_cd_remaining = IZombieRogueRuntime.get_grave_cooldown()
	mgr.add_child(decoy)
	decoy.tint_comp.set_factor("iz_decoy", Color(0.83, 0.7, 1.0, 0.88), decoy.anim_sprite)
	var lifetime: Tween = decoy.create_tween()
	lifetime.tween_interval(IZombieRogueRuntime.get_grave_lifetime())
	lifetime.tween_callback(decoy.queue_free)
	_show_drop(mgr, center, cell_pos)
	mgr.select_card("")
	return true


static func _show_drop(mgr: Node, center: Vector2, cell_pos: Vector2i) -> void :
	var grave: = Sprite2D.new()
	grave.texture = TerrainTileVisuals.get_grave_texture(cell_pos)
	grave.position = center - Vector2(0.0, 110.0)
	grave.scale = Vector2(0.65, 0.65)
	grave.z_index = 3
	mgr.add_child(grave)
	var drop: Tween = grave.create_tween()
	drop.tween_property(grave, "position", center, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(grave, "self_modulate:a", 0.0, 0.35)
	drop.tween_callback(grave.queue_free)
	FeedbackFX.spawn_ring_burst(mgr, center, COLOR, 52.0, 0.5)
