extends Node2D
class_name WaterLaneLayer

## 连续泳道与合并水域渲染层（对标 IceTrailLayer）
## 支持 GRASS_CANAL / FLOODED_YARD / ROOF_CASCADE / GARDEN_POND / ICE_CHANNEL / CAVE_RIVER 多场景渲染。
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const TEX_SINGLE := "res://assets/tiles/water_lane_single.png"
const TEX_SURFACE := "res://assets/tiles/water_surface_tile.png"
const TEX_RIM_TOP := "res://assets/tiles/water_rim_top.png"
const TEX_RIM_BOT := "res://assets/tiles/water_rim_bottom.png"
const TEX_CAP_LEFT := "res://assets/tiles/water_cap_left.png"
const TEX_CAP_RIGHT := "res://assets/tiles/water_cap_right.png"
const SHADER_PATH := "res://assets/shaders/water_lane_caustics.gdshader"

const SINGLE_LEFT_OVERHANG := 8.0
const SINGLE_TOP_OVERHANG := 10.0
const SINGLE_WIDTH := 920.0
const SINGLE_HEIGHT := 128.0
const RIM_TOP_H := 24.0
const RIM_BOT_H := 18.0
const ANIM_STEP := 0.083

static var _tex_cache: Dictionary = {}
static var _water_shader: Shader = null

var grid_ref: GridManager = null
var _water_mat: ShaderMaterial = null
var _dirty: bool = true
var _anim_phase: float = 0.0
var _anim_acc: float = 0.0
var _needs_anim: bool = false


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = -1
	_ensure_material()
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if not _needs_anim:
		set_process(false)
		return
	_anim_acc += delta
	if _anim_acc >= ANIM_STEP:
		_anim_phase += _anim_acc
		_anim_acc = 0.0
		queue_redraw()


func _ensure_material() -> void:
	if _water_mat != null:
		return
	if _water_shader == null and ResourceLoader.exists(SHADER_PATH):
		_water_shader = load(SHADER_PATH) as Shader
	if _water_shader != null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = _water_shader
		material = _water_mat


static func _get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


func setup(grid: GridManager) -> void:
	grid_ref = grid
	mark_dirty()


func mark_dirty() -> void:
	_dirty = true
	queue_redraw()


func get_water_blocks() -> Array[Dictionary]:
	var blocks: Array[Dictionary] = []
	if grid_ref == null:
		return blocks
	var row_spans: Array = []
	for r in range(GridManager.ROWS):
		var spans: Array[Vector2i] = []
		var c0 := -1
		for c in range(GridManager.COLS):
			var cell := grid_ref.get_cell(r, c)
			var is_w := cell != null and cell.terrain_type == TerrainRule.TerrainType.WATER
			if is_w and c0 < 0:
				c0 = c
			elif not is_w and c0 >= 0:
				spans.append(Vector2i(c0, c - 1))
				c0 = -1
		if c0 >= 0:
			spans.append(Vector2i(c0, GridManager.COLS - 1))
		row_spans.append(spans)

	var active: Dictionary = {}
	for r in range(GridManager.ROWS):
		var spans: Array[Vector2i] = row_spans[r] as Array[Vector2i]
		var next_active: Dictionary = {}
		for sp in spans:
			var key := "%d_%d" % [sp.x, sp.y]
			if active.has(key):
				var b: Dictionary = active[key] as Dictionary
				b["r1"] = r
				next_active[key] = b
			else:
				var nb: Dictionary = {"r0": r, "r1": r, "c0": sp.x, "c1": sp.y}
				blocks.append(nb)
				next_active[key] = nb
		active = next_active

	if _should_skip_native_center_pool(blocks):
		var empty: Array[Dictionary] = []
		return empty
	return blocks


func _should_skip_native_center_pool(blocks: Array[Dictionary]) -> bool:
	if blocks.size() != 1:
		return false
	var b := blocks[0]
	if int(b["r0"]) != 2 or int(b["r1"]) != 2:
		return false
	if int(b["c0"]) != 0 or int(b["c1"]) != GridManager.COLS - 1:
		return false
	if not is_inside_tree():
		return false
	var gm := get_tree().get_first_node_in_group("game_manager")
	if gm == null:
		return false
	var preset := str(gm.get_meta("active_terrain_preset", ""))
	if preset in ["pool", "pool_canal"]:
		return true
	var bg := gm.get("background") as TextureRect
	return bg != null and bg.texture != null and ("pool" in bg.texture.resource_path)


func _apply_shader_ctx(ctx: Dictionary) -> void:
	if _water_mat == null:
		return
	var style := int(ctx["style"])
	_water_mat.set_shader_parameter("flow_dir", ctx["flow_dir"] as Vector2)
	_water_mat.set_shader_parameter("night_moon_strength", float(ctx["moon_strength"]))
	_water_mat.set_shader_parameter("shimmer_strength", float(ctx["shimmer"]))
	_water_mat.set_shader_parameter("overlay_mode", 0.0)
	_water_mat.set_shader_parameter("row_band_strength", 0.07 if style == WaterLaneStyleHelper.RenderStyle.FLOODED_YARD else 0.0)
	_water_mat.set_shader_parameter("edge_shadow_strength", 0.06 if style == WaterLaneStyleHelper.RenderStyle.FLOODED_YARD else 0.14)


func _draw() -> void:
	_dirty = false
	_ensure_material()
	if grid_ref == null:
		_needs_anim = false
		return
	var blocks := get_water_blocks()
	if blocks.is_empty():
		_needs_anim = false
		return
	var ctx := WaterLaneStyleHelper.resolve_render_context(self, grid_ref, blocks)
	var style := int(ctx["style"])
	var is_night := bool(ctx["is_night"])
	self_modulate = ctx["tint"] as Color
	_apply_shader_ctx(ctx)

	_needs_anim = style in [WaterLaneStyleHelper.RenderStyle.FLOODED_YARD, WaterLaneStyleHelper.RenderStyle.ROOF_CASCADE]
	if is_inside_tree():
		set_process(_needs_anim)

	var surf := _get_tex(TEX_SURFACE)
	for b in blocks:
		if style == WaterLaneStyleHelper.RenderStyle.ROOF_CASCADE:
			WaterRoofCascadeHelper.draw_roof_block(self, b, surf, _anim_phase, is_night, bool(ctx["use_roof_waterpark_bg"]))
		elif style == WaterLaneStyleHelper.RenderStyle.FLOODED_YARD:
			var rect := Rect2(
				GridManager.GRID_START_X,
				GridManager.GRID_START_Y,
				float(GridManager.COLS) * GridManager.CELL_SIZE.x,
				float(GridManager.ROWS) * GridManager.CELL_SIZE.y
			)
			WaterLaneStyleHelper.draw_flooded_yard_overlay(self, surf, rect, _anim_phase, is_night, bool(ctx["use_flooded_bg"]), grid_ref)
		else:
			_draw_flat_block(b, is_night)


func _draw_flat_block(b: Dictionary, is_night: bool) -> void:
	var r0 := int(b["r0"])
	var r1 := int(b["r1"])
	var c0 := int(b["c0"])
	var c1 := int(b["c1"])
	var is_full_row := (c0 == 0 and c1 == GridManager.COLS - 1)
	var y_t := GridManager.GRID_START_Y + float(r0) * GridManager.CELL_SIZE.y
	var y_b := GridManager.GRID_START_Y + float(r1 + 1) * GridManager.CELL_SIZE.y
	var x_l := GridManager.GRID_START_X + float(c0) * GridManager.CELL_SIZE.x
	var x_r := GridManager.GRID_START_X + float(c1 + 1) * GridManager.CELL_SIZE.x
	if r0 == r1 and is_full_row:
		var single_tex := _get_tex(TEX_SINGLE)
		if single_tex != null:
			var rect := Rect2(GridManager.GRID_START_X - SINGLE_LEFT_OVERHANG, y_t - SINGLE_TOP_OVERHANG, SINGLE_WIDTH, SINGLE_HEIGHT)
			WaterLaneStyleHelper.draw_grass_canal_skirt(self, Rect2(x_l, y_t - 4.0, x_r - x_l, y_b - y_t + 6.0), is_night)
			draw_texture_rect(single_tex, rect, false)
			return
	var w := x_r - x_l
	var h := y_b - y_t
	WaterLaneStyleHelper.draw_grass_canal_skirt(self, Rect2(x_l, y_t - 4.0, w, h + 6.0), is_night)
	var surf := _get_tex(TEX_SURFACE)
	if surf != null:
		draw_texture_rect_region(surf, Rect2(x_l, y_t, w, h), Rect2(0.0, 0.0, w, h))
	var rim_t := _get_tex(TEX_RIM_TOP)
	if rim_t != null:
		draw_texture_rect_region(rim_t, Rect2(x_l, y_t - 10.0, w, RIM_TOP_H), Rect2(0.0, 0.0, w, float(rim_t.get_height())))
	var rim_b := _get_tex(TEX_RIM_BOT)
	if rim_b != null:
		draw_texture_rect_region(rim_b, Rect2(x_l, y_b - 10.0, w, RIM_BOT_H), Rect2(0.0, 0.0, w, float(rim_b.get_height())))
	var cap_l := _get_tex(TEX_CAP_LEFT)
	if cap_l != null:
		var lw := 44.0 if c0 == 0 else 22.0
		var lx := x_l - (12.0 if c0 == 0 else 6.0)
		draw_texture_rect_region(cap_l, Rect2(lx, y_t - 2.0, lw, h + 4.0), Rect2(0.0, 0.0, float(cap_l.get_width()), h + 4.0))
	var cap_r := _get_tex(TEX_CAP_RIGHT)
	if cap_r != null:
		draw_texture_rect_region(cap_r, Rect2(x_r - 8.0, y_t - 2.0, 20.0, h + 4.0), Rect2(0.0, 0.0, float(cap_r.get_width()), h + 4.0))


static func notify_from_cell(cell: Node, was_water: bool, now_water: bool) -> void:
	if cell == null or (not was_water and not now_water) or not cell.is_inside_tree():
		return
	var gm := cell.get_tree().get_first_node_in_group("grid_manager")
	if gm != null and gm.has_method("notify_water_changed"):
		gm.call("notify_water_changed")
