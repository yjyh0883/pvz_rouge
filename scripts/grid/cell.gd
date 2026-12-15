extends Area2D
class_name Cell

## 网格中的单个格子：渲染 PvZ2 特殊砖块、阳光砖块周期产阳与种植状态管理

const SUN_TILE_INTERVAL := 18.0
const TILE_BLEND_SHADER_PATH := "res://assets/shaders/terrain_tile_blend.gdshader"
const TILE_BLEND_PROFILES := {
	TerrainRule.TerrainType.POWER_TILE: [0.94, 0.02, 1.02, 1.06, 1.02, 0.00, 0.20],
	TerrainRule.TerrainType.SUN_TILE: [0.94, 0.05, 0.94, 0.96, 0.96, 0.05, 0.14],
	TerrainRule.TerrainType.LAVA_TILE: [0.94, 0.03, 0.95, 0.98, 0.96, 0.04, 0.22],
	TerrainRule.TerrainType.ICE: [0.86, 0.03, 0.96, 0.98, 0.96, 0.03, 0.08],
	TerrainRule.TerrainType.WATER: [0.92, 0.04, 0.95, 0.98, 0.96, 0.03, 0.08],
	TerrainRule.TerrainType.GRAVE: [0.84, 0.05, 0.94, 0.94, 0.96, 0.06, 0.0],
}
static var _tile_blend_shader: Shader = null

var grid_pos: Vector2i = Vector2i.ZERO
var is_occupied: bool = false
var current_plant: Node = null
var carrier_plant: Node = null
var is_available: bool = true
var terrain_type: int = TerrainRule.TerrainType.GRASS

@onready var highlight: ColorRect = $Highlight
@onready var background: ColorRect = $Background
@onready var terrain_icon: TextureRect = $TerrainIcon

var _tile_sprite: Sprite2D = null
var _tile_mat: ShaderMaterial = null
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
	if _tile_blend_shader == null and ResourceLoader.exists(TILE_BLEND_SHADER_PATH):
		_tile_blend_shader = load(TILE_BLEND_SHADER_PATH) as Shader
	if _tile_blend_shader != null:
		_tile_mat = ShaderMaterial.new()
		_tile_mat.shader = _tile_blend_shader
		_tile_sprite.material = _tile_mat
	add_child(_tile_sprite)
	if terrain_icon:
		move_child(_tile_sprite, terrain_icon.get_index())


func _refresh_terrain_visual() -> void:
	if background:
		background.color = TerrainRule.get_terrain_tint(terrain_type)
		background.visible = terrain_type == TerrainRule.TerrainType.GRASS
	if terrain_icon:
		if terrain_type == TerrainRule.TerrainType.GRAVE:
			terrain_icon.texture = TerrainTileVisuals.get_grave_texture(grid_pos)
			terrain_icon.visible = true
		else:
			terrain_icon.visible = false
	_ensure_tile_sprite()
	var brick_tex := TerrainTileVisuals.get_tile_texture(terrain_type)
	if brick_tex != null:
		_tile_sprite.texture = brick_tex
		_tile_sprite.modulate = Color.WHITE
		_apply_tile_blend_profile(terrain_type)
		_tile_sprite.visible = true
	else:
		_tile_sprite.visible = false
	set_process(terrain_type in [
		TerrainRule.TerrainType.POWER_TILE,
		TerrainRule.TerrainType.SUN_TILE,
		TerrainRule.TerrainType.LAVA_TILE,
		TerrainRule.TerrainType.ICE,
		TerrainRule.TerrainType.WATER,
	])


func _apply_tile_blend_profile(t: int) -> void:
	if _tile_mat == null or not TILE_BLEND_PROFILES.has(t):
		return
	var p: Array = TILE_BLEND_PROFILES[t]
	_tile_mat.set_shader_parameter("tile_alpha", float(p[0]))
	_tile_mat.set_shader_parameter("edge_feather", float(p[1]))
	_tile_mat.set_shader_parameter("contrast_mult", float(p[2]))
	_tile_mat.set_shader_parameter("sat_mult", float(p[3]))
	_tile_mat.set_shader_parameter("luma_mult", float(p[4]))
	_tile_mat.set_shader_parameter("lawn_mix", float(p[5]))
	_tile_mat.set_shader_parameter("emissive_boost", float(p[6]))


func _process(delta: float) -> void:
	_pulse_phase += delta * 2.6
	if _tile_sprite and _tile_sprite.visible:
		if _tile_mat != null:
			_tile_mat.set_shader_parameter("pulse_val", 0.5 + 0.5 * sin(_pulse_phase))
		else:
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


func has_carrier() -> bool:
	return carrier_plant != null and is_instance_valid(carrier_plant) and bool(carrier_plant.get("is_active"))


func get_carrier_id() -> String:
	if not has_carrier():
		return ""
	var pd := carrier_plant.get("plant_data") as PlantData
	return pd.plant_id if pd != null else ""


func can_place_plant(plant_data: PlantData = null) -> bool:
	return CarrierHelper.can_place_in_cell(self, plant_data)


func place_plant(plant: Node) -> void:
	current_plant = plant
	is_occupied = true
	var on_car := has_carrier()
	plant.position = position + (Vector2(0.0, -10.0) if on_car else Vector2.ZERO)
	plant.z_index = 1 if on_car else 0
	plant.grid_pos = grid_pos
	plant.set("carrier_id", get_carrier_id())


func place_carrier(plant: Node) -> void:
	carrier_plant = plant
	plant.position = position + Vector2(0.0, 10.0)
	plant.z_index = -1
	plant.grid_pos = grid_pos
	plant.set("carrier_id", "")
	if is_occupied and is_instance_valid(current_plant):
		current_plant.position = position + Vector2(0.0, -10.0)
		current_plant.z_index = 1
		current_plant.set("carrier_id", get_carrier_id())


func remove_plant() -> void:
	current_plant = null
	is_occupied = false


func remove_carrier() -> void:
	carrier_plant = null
	if is_occupied and is_instance_valid(current_plant):
		var pd := current_plant.get("plant_data") as PlantData
		if terrain_type == TerrainRule.TerrainType.WATER and (pd == null or not ("aquatic" in pd.tags)):
			if current_plant.has_method("die"):
				current_plant.call("die")
			return
		current_plant.position = position
		current_plant.z_index = 0
		current_plant.set("carrier_id", "")


func set_available(available: bool) -> void:
	is_available = available
	if background:
		background.color = TerrainRule.get_terrain_tint(terrain_type) if is_available else Color(0.25, 0.12, 0.08, 0.45)


func _on_mouse_entered() -> void:
	var gm := get_tree().get_first_node_in_group("game_manager")
	var shoveling: bool = (gm != null and gm.get("is_shovel_mode") == true)
	if shoveling and (is_occupied or has_carrier()):
		highlight.color = Color(1.0, 0.35, 0.25, 0.32)
		highlight.visible = true
	elif can_place_plant():
		highlight.color = Color(0.55, 1.0, 0.35, 0.20)
		highlight.visible = true


func _on_mouse_exited() -> void:
	highlight.visible = false
