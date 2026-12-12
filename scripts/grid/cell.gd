extends Area2D
class_name Cell

## 网格中的单个格子：渲染 PvZ2 特殊砖块、阳光砖块周期产阳与种植状态管理

const SUN_TILE_INTERVAL := 18.0

var grid_pos: Vector2i = Vector2i.ZERO
var is_occupied: bool = false
var current_plant: Node = null
var is_available: bool = true
var terrain_type: int = TerrainRule.TerrainType.GRASS

@onready var highlight: ColorRect = $Highlight
@onready var background: ColorRect = $Background
@onready var terrain_icon: TextureRect = $TerrainIcon

var _tile_sprite: Sprite2D = null
var _pulse_phase: float = 0.0
var _sun_tile_timer: float = 14.0
var _sun_scene: PackedScene = null


func _ready() -> void:
	highlight.visible = false
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	_pulse_phase = float(grid_pos.x * 2 + grid_pos.y) * 0.7
	_refresh_terrain_visual()


func set_grid_position(pos: Vector2i) -> void:
	grid_pos = pos
	_pulse_phase = float(pos.x * 2 + pos.y) * 0.7


func set_terrain_type(t: int) -> void:
	terrain_type = t
	is_available = (t != TerrainRule.TerrainType.GRAVE)
	_sun_tile_timer = 14.0
	if is_inside_tree():
		_refresh_terrain_visual()


func _ensure_tile_sprite() -> void:
	if _tile_sprite != null:
		return
	_tile_sprite = Sprite2D.new()
	_tile_sprite.name = "TileBrickSprite"
	_tile_sprite.visible = false
	add_child(_tile_sprite)
	if terrain_icon:
		move_child(_tile_sprite, terrain_icon.get_index())


func _refresh_terrain_visual() -> void:
	if background:
		background.color = TerrainRule.get_terrain_tint(terrain_type)
		background.visible = terrain_type == TerrainRule.TerrainType.GRASS
	if terrain_icon:
		if terrain_type == TerrainRule.TerrainType.GRAVE:
			terrain_icon.texture = VisualAssets.get_texture("res://assets/ui/grave.png")
			terrain_icon.visible = true
		else:
			terrain_icon.visible = false
	_ensure_tile_sprite()
	var brick_tex := TerrainTileVisuals.get_tile_texture(terrain_type)
	if brick_tex != null:
		_tile_sprite.texture = brick_tex
		_tile_sprite.modulate = Color.WHITE
		_tile_sprite.visible = true
	else:
		_tile_sprite.visible = false
	set_process(terrain_type in [
		TerrainRule.TerrainType.POWER_TILE,
		TerrainRule.TerrainType.SUN_TILE,
		TerrainRule.TerrainType.LAVA_TILE,
		TerrainRule.TerrainType.ICE,
	])


func _process(delta: float) -> void:
	_pulse_phase += delta * 2.6
	if _tile_sprite and _tile_sprite.visible:
		var amp := 0.08 if terrain_type in [TerrainRule.TerrainType.SUN_TILE, TerrainRule.TerrainType.LAVA_TILE, TerrainRule.TerrainType.POWER_TILE] else 0.04
		var b := 1.0 + sin(_pulse_phase) * amp
		_tile_sprite.modulate = Color(b, b, b, 1.0)
	if terrain_type == TerrainRule.TerrainType.SUN_TILE and is_occupied and is_instance_valid(current_plant):
		var gm := get_tree().get_first_node_in_group("game_manager")
		if gm != null and int(gm.get("game_state")) == GameManager.GameState.PLAYING:
			_sun_tile_timer -= delta
			if _sun_tile_timer <= 0.0:
				_sun_tile_timer = SUN_TILE_INTERVAL
				_spawn_sun_tile_orb(gm)


func _spawn_sun_tile_orb(gm: Node) -> void:
	if _sun_scene == null:
		_sun_scene = load("res://scenes/effects/sun.tscn")
	if _sun_scene == null:
		return
	var orb := _sun_scene.instantiate() as Sun
	orb.position = position + Vector2(randf_range(-16.0, 16.0), -26.0)
	orb.sun_amount = 25
	gm.add_child(orb)
	FeedbackFX.spawn_ring_burst(gm, position, Color(1.0, 0.88, 0.28, 0.72), 38.0, 0.24)


func on_plant_freshly_placed(gm: Node) -> void:
	var refund := TerrainRule.get_plant_sun_refund(terrain_type)
	if refund <= 0 or gm == null:
		return
	if gm.has_method("_on_sun_collected"):
		gm.call("_on_sun_collected", refund)
	FeedbackFX.spawn_ring_burst(gm, position, Color(1.0, 0.88, 0.28, 0.85), 48.0, 0.28)
	FeedbackFX.spawn_floating_text(gm, position + Vector2(0, -42), "+%d☀ 阳光砖" % refund, Color(1.0, 0.92, 0.35), 14)


func can_place_plant(plant_data: PlantData = null) -> bool:
	if not is_available or is_occupied:
		return false
	if plant_data != null:
		return TerrainRule.can_place_plant(terrain_type, plant_data)
	return true


func place_plant(plant: Node) -> void:
	current_plant = plant
	is_occupied = true
	plant.position = position
	plant.grid_pos = grid_pos


func remove_plant() -> void:
	current_plant = null
	is_occupied = false


func set_available(available: bool) -> void:
	is_available = available
	if background:
		background.color = TerrainRule.get_terrain_tint(terrain_type) if is_available else Color(0.25, 0.12, 0.08, 0.45)


func _on_mouse_entered() -> void:
	var gm := get_tree().get_first_node_in_group("game_manager")
	var shoveling: bool = (gm != null and gm.get("is_shovel_mode") == true)
	if shoveling and is_occupied:
		highlight.color = Color(1.0, 0.35, 0.25, 0.32)
		highlight.visible = true
	elif can_place_plant():
		highlight.color = Color(0.55, 1.0, 0.35, 0.20)
		highlight.visible = true


func _on_mouse_exited() -> void:
	highlight.visible = false
