extends Node2D
class_name FrozenLakeLayer

## 冰封湖面 4 层遮罩渲染架构：
##   1_LiveWater (Sprite2D + 连续活水焦散 Shader)
##   2_IceSurface (Sprite2D + 动态 hole_mask 挖洞与 65° 北壁冰崖 Shader)
##   3_PondClip/DecalLayer (CLIP_CHILDREN_ONLY 裁切 1/2/3 级裂纹贴花，绝不越界雪岸)
##   4_SnowBankOverlay (置顶蓬松积雪岸 + 北壁内阴影 + 草叶咬合)
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const TEX_LIGHT: String = "res://assets/tiles/frozen_lake_crack_light.png"
const TEX_LIGHT_B: String = "res://assets/tiles/frozen_lake_crack_light_b.png"
const TEX_HEAVY: String = "res://assets/tiles/frozen_lake_crack_heavy.png"
const TEX_BREAKING: String = "res://assets/tiles/frozen_lake_crack_breaking.png"
const TEX_HOLE_RIM: String = "res://assets/tiles/frozen_lake_hole_rim.png"
const TEX_SHARD: String = "res://assets/tiles/frozen_lake_shard.png"

const TEX_LIVE_WATER: String = "res://assets/tiles/frozen_lake_live_water.png"
const TEX_ICE_SURFACE: String = "res://assets/tiles/frozen_lake_ice_surface.png"
const TEX_INNER_MASK: String = "res://assets/tiles/frozen_lake_inner_mask.png"
const TEX_SNOWBANK_OVERLAY: String = "res://assets/tiles/frozen_lake_snowbank_overlay.png"
const SH_WATER: String = "res://assets/shaders/frozen_lake_water.gdshader"
const SH_ICE_CUTOUT: String = "res://assets/shaders/frozen_lake_ice_cutout.gdshader"

const POND_POS: Vector2 = Vector2(260.0, 218.0)
const SNOWBANK_POS: Vector2 = Vector2(204.2, 163.2)
const SNOWBANK_SIZE: Vector2 = Vector2(880.7, 441.6)

static var _tex_cache: Dictionary = {}
static var _sh_cache: Dictionary = {}

var grid_ref: GridManager = null
var _gm_ref: Node = null
var _active: bool = false
var _phase: float = 0.0
var _shards: Array[Dictionary] = []

var _pond_clip: Sprite2D = null
var _live_water: Sprite2D = null
var _ice_surface: Sprite2D = null
var _decal_layer: Node2D = null
var _snowbank_overlay: Sprite2D = null
var _fx_overlay: Node2D = null

var _water_mat: ShaderMaterial = null
var _ice_mat: ShaderMaterial = null
var _hole_img: Image = null
var _hole_tex: ImageTexture = null
var _last_broken_sig: String = "__init__"


static func _get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


static func _get_shader(path: String) -> Shader:
	if _sh_cache.has(path):
		return _sh_cache[path] as Shader
	if not ResourceLoader.exists(path):
		return null
	var sh: Shader = load(path) as Shader
	if sh != null:
		_sh_cache[path] = sh
	return sh


func _ready() -> void:
	z_index = -1
	visible = false
	set_process(false)


func _ensure_layers() -> void:
	if _pond_clip != null:
		return
	_pond_clip = Sprite2D.new()
	_pond_clip.name = "PondClip"
	_pond_clip.centered = false
	_pond_clip.position = POND_POS
	_pond_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_pond_clip.texture = _get_tex(TEX_INNER_MASK)
	add_child(_pond_clip)

	_live_water = Sprite2D.new()
	_live_water.name = "LiveWater"
	_live_water.centered = false
	_live_water.texture = _get_tex(TEX_LIVE_WATER)
	var ws: Shader = _get_shader(SH_WATER)
	if ws != null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = ws
		_live_water.material = _water_mat
	_pond_clip.add_child(_live_water)

	_ice_surface = Sprite2D.new()
	_ice_surface.name = "IceSurface"
	_ice_surface.centered = false
	_ice_surface.texture = _get_tex(TEX_ICE_SURFACE)
	_hole_img = FrozenLakeMaskHelper.build_mask_image({})
	_hole_tex = ImageTexture.create_from_image(_hole_img)
	var is_sh: Shader = _get_shader(SH_ICE_CUTOUT)
	if is_sh != null:
		_ice_mat = ShaderMaterial.new()
		_ice_mat.shader = is_sh
		_ice_mat.set_shader_parameter("hole_mask", _hole_tex)
		_ice_surface.material = _ice_mat
	_pond_clip.add_child(_ice_surface)

	_decal_layer = Node2D.new()
	_decal_layer.name = "DecalLayer"
	_decal_layer.draw.connect(_on_draw_decals)
	_pond_clip.add_child(_decal_layer)

	_snowbank_overlay = Sprite2D.new()
	_snowbank_overlay.name = "SnowBankOverlay"
	_snowbank_overlay.z_index = 2
	_snowbank_overlay.centered = false
	_snowbank_overlay.position = SNOWBANK_POS
	var sb_tex: Texture2D = _get_tex(TEX_SNOWBANK_OVERLAY)
	_snowbank_overlay.texture = sb_tex
	if sb_tex != null and sb_tex.get_width() > 0 and sb_tex.get_height() > 0:
		_snowbank_overlay.scale = Vector2(SNOWBANK_SIZE.x / float(sb_tex.get_width()), SNOWBANK_SIZE.y / float(sb_tex.get_height()))
	add_child(_snowbank_overlay)

	_fx_overlay = Node2D.new()
	_fx_overlay.name = "FxOverlay"
	_fx_overlay.z_index = 2
	_fx_overlay.draw.connect(_on_draw_fx)
	add_child(_fx_overlay)


func activate(grid: GridManager) -> void:
	_ensure_layers()
	grid_ref = grid
	_gm_ref = null
	_active = true
	_phase = 0.0
	_shards.clear()
	_last_broken_sig = "__init__"
	_sync_mask_if_dirty()
	visible = true
	set_process(true)
	_redraw_all()


func deactivate() -> void:
	_active = false
	visible = false
	_shards.clear()
	_last_broken_sig = "__init__"
	set_process(false)
	_redraw_all()


func refresh_visuals() -> void:
	_sync_mask_if_dirty()
	_redraw_all()


func _redraw_all() -> void:
	if _decal_layer != null:
		_decal_layer.queue_redraw()
	if _fx_overlay != null:
		_fx_overlay.queue_redraw()


func spawn_shatter_burst(world_pos: Vector2) -> void:
	FrozenLakeMaskHelper.spawn_shatter_burst(_shards, world_pos)


func _process(delta: float) -> void:
	if not _active or grid_ref == null or not FrozenLakeService.is_active(grid_ref):
		deactivate()
		return
	_phase += delta
	if _gm_ref == null or not is_instance_valid(_gm_ref):
		_gm_ref = get_tree().get_first_node_in_group("game_manager") if is_inside_tree() else null
	_sync_env_tint()
	for i: int in range(_shards.size() - 1, -1, -1):
		var s: Dictionary = _shards[i]
		var life: float = float(s["life"]) - delta
		if life <= 0.0:
			_shards.remove_at(i)
			continue
		var vel: Vector2 = (s["vel"] as Vector2) + Vector2(0.0, 230.0 * delta)
		s["vel"] = vel
		s["pos"] = (s["pos"] as Vector2) + vel * delta
		s["rot"] = float(s["rot"]) + delta * 5.2
		s["life"] = life
	if _gm_ref == null or int(_gm_ref.get("game_state")) == GameManager.GameState.PLAYING:
		FrozenLakeService.tick(grid_ref, _gm_ref, delta)
	_sync_mask_if_dirty()
	_redraw_all()


func _sync_env_tint() -> void:
	if _gm_ref == null or not is_instance_valid(_gm_ref):
		return
	var bg := _gm_ref.get("background") as TextureRect
	if bg == null:
		return
	if _pond_clip != null:
		_pond_clip.modulate = bg.modulate
	if _snowbank_overlay != null:
		_snowbank_overlay.modulate = bg.modulate
	if _water_mat != null:
		var path: String = bg.texture.resource_path if bg.texture != null else ""
		var night_v: float = 1.0 if ("night" in path) else (0.42 if ("dusk" in path) else 0.0)
		_water_mat.set_shader_parameter("night_strength", night_v)


func _sync_mask_if_dirty() -> void:
	if grid_ref == null or _hole_tex == null:
		return
	var smap: Dictionary = FrozenLakeService.get_state_map(grid_ref)
	var sig: String = FrozenLakeMaskHelper.build_broken_sig(smap)
	if sig == _last_broken_sig:
		return
	_last_broken_sig = sig
	_hole_img = FrozenLakeMaskHelper.build_mask_image(smap, _hole_img)
	_hole_tex.update(_hole_img)


func _on_draw_decals() -> void:
	if _active and grid_ref != null and _decal_layer != null:
		FrozenLakeMaskHelper.draw_decals(
			_decal_layer, grid_ref, FrozenLakeService.get_state_map(grid_ref), POND_POS, _phase,
			_get_tex(TEX_LIGHT), _get_tex(TEX_LIGHT_B), _get_tex(TEX_HEAVY), _get_tex(TEX_BREAKING)
		)


func _on_draw_fx() -> void:
	if _active and grid_ref != null and _fx_overlay != null:
		FrozenLakeMaskHelper.draw_fx(
			_fx_overlay, grid_ref, FrozenLakeService.get_state_map(grid_ref), _shards, _get_tex(TEX_SHARD), _phase
		)


func _exit_tree() -> void:
	if _decal_layer != null and _decal_layer.draw.is_connected(_on_draw_decals):
		_decal_layer.draw.disconnect(_on_draw_decals)
	if _fx_overlay != null and _fx_overlay.draw.is_connected(_on_draw_fx):
		_fx_overlay.draw.disconnect(_on_draw_fx)
	grid_ref = null
	_gm_ref = null
	_water_mat = null
	_ice_mat = null
	_hole_img = null
	_hole_tex = null
	_shards.clear()
