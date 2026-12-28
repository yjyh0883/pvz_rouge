extends RefCounted
class_name WaterLaneStyleHelper

## 水域多场景渲染风格解析与辅助绘制器（草坪水渠贴边、洪水后院动态层、主题配色）
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

enum RenderStyle {
	GRASS_CANAL,
	FLOODED_YARD,
	ROOF_CASCADE,
	GARDEN_POND,
	ICE_CHANNEL,
	CAVE_RIVER,
}

const FLOODED_BG_KEY := "lawn_flooded_yard"
const ROOF_WATERPARK_BG_KEY := "lawn_roof_waterpark"


static func resolve_render_context(layer: Node, grid: GridManager, blocks: Array[Dictionary]) -> Dictionary:
	var bg_path := ""
	var bg_mod := Color.WHITE
	if layer != null and layer.is_inside_tree():
		var gm := layer.get_tree().get_first_node_in_group("game_manager")
		if gm != null:
			var bg := gm.get("background") as TextureRect
			if bg != null:
				bg_mod = bg.modulate
				if bg.texture != null:
					bg_path = bg.texture.resource_path

	var is_night := ("night" in bg_path)
	var use_flooded_bg := (FLOODED_BG_KEY in bg_path)
	var use_roof_waterpark_bg := (ROOF_WATERPARK_BG_KEY in bg_path)
	var is_full_pool := false
	if blocks.size() == 1:
		var b := blocks[0]
		is_full_pool = int(b["r0"]) == 0 and int(b["r1"]) == GridManager.ROWS - 1 and int(b["c0"]) == 0 and int(b["c1"]) == GridManager.COLS - 1
	var meta_full := grid != null and bool(grid.get_meta("flood_full_pool", false))

	var style := RenderStyle.GRASS_CANAL
	var tint := Color(0.95, 0.98, 1.0)
	var flow_dir := Vector2(0.45, 0.14)
	var moon := 0.0
	var shimmer := 0.085

	if RoofLayoutHelper.is_roof_active(grid):
		style = RenderStyle.ROOF_CASCADE
		flow_dir = Vector2(-1.60, 0.04)
		tint = Color(0.68, 0.78, 0.96) if is_night else Color(0.97, 0.99, 1.0)
		moon = 0.20 if is_night else 0.0
		shimmer = 0.075
	elif is_full_pool and (use_flooded_bg or meta_full):
		style = RenderStyle.FLOODED_YARD
		flow_dir = Vector2(0.24, 0.10)
		tint = Color(0.64, 0.78, 1.0) if is_night else Color(0.92, 0.99, 1.0)
		moon = 0.22 if is_night else 0.0
		shimmer = 0.07
	elif "chinese_garden" in bg_path:
		style = RenderStyle.GARDEN_POND
		tint = Color(0.68, 0.86, 0.82)
		shimmer = 0.065
	elif "frostbite" in bg_path:
		style = RenderStyle.ICE_CHANNEL
		flow_dir = Vector2(0.16, 0.06)
		tint = Color(0.80, 0.92, 1.04)
		shimmer = 0.06
	elif "pansidong" in bg_path or "baiguling" in bg_path:
		style = RenderStyle.CAVE_RIVER
		tint = Color(0.68, 0.64, 0.88) if "pansidong" in bg_path else Color(0.64, 0.76, 0.86)
		moon = 0.14
		shimmer = 0.07
	elif is_night:
		tint = Color(0.52, 0.68, 0.94)
		moon = 0.24
		shimmer = 0.075
	elif "rainforest" in bg_path:
		tint = Color(0.66, 0.88, 0.78)

	return {
		"style": style,
		"is_night": is_night,
		"tint": tint * bg_mod,
		"flow_dir": flow_dir,
		"moon_strength": moon,
		"use_flooded_bg": use_flooded_bg,
		"use_roof_waterpark_bg": use_roof_waterpark_bg,
		"shimmer": shimmer,
		"bg_path": bg_path,
	}


static func draw_grass_canal_skirt(canvas: CanvasItem, rect: Rect2, is_night: bool) -> void:
	var shadow_a := 0.28 if is_night else 0.22
	var sh_col := Color(0.06, 0.16, 0.18, shadow_a)
	canvas.draw_rect(Rect2(rect.position.x + 2.0, rect.position.y - 4.0, rect.size.x - 4.0, 5.0), sh_col, true)
	canvas.draw_rect(Rect2(rect.position.x + 2.0, rect.end.y - 2.0, rect.size.x - 4.0, 6.0), sh_col, true)
	# 细碎低饱和草叶边缘遮挡，弱化硬矩形切边
	var tuft_base := Color(0.10, 0.24, 0.20, 0.52) if is_night else Color(0.18, 0.44, 0.16, 0.62)
	var tuft_hi := Color(0.16, 0.34, 0.26, 0.44) if is_night else Color(0.28, 0.58, 0.20, 0.55)
	var step := 36.0
	var count := int(floor(rect.size.x / step))
	for i in range(count):
		var tx := rect.position.x + 14.0 + float(i) * step + float((i * 17) % 11) - 5.0
		var h_top := 5.0 + float((i * 13) % 4)
		var w_top := 9.0 + float((i * 7) % 5)
		var col := tuft_hi if (i % 3 == 0) else tuft_base
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(tx - w_top * 0.5, rect.position.y - 2.0),
			Vector2(tx + w_top * 0.5, rect.position.y - 2.0),
			Vector2(tx + 1.0, rect.position.y + h_top),
		]), col)
		if i % 2 == 0:
			var h_bot := 4.0 + float((i * 11) % 4)
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2(tx - 4.5, rect.end.y + 3.0),
				Vector2(tx + 4.5, rect.end.y + 3.0),
				Vector2(tx, rect.end.y - h_bot),
			]), col)


static func draw_flooded_yard_overlay(
	canvas: CanvasItem,
	surf_tex: Texture2D,
	rect: Rect2,
	phase: float,
	is_night: bool,
	use_flooded_bg: bool,
	grid: GridManager
) -> void:
	var row_h := GridManager.CELL_SIZE.y
	if not use_flooded_bg:
		# 兜底：无洪水专属底图时用柔和降饱和蓝青分层，绝不回退成高亮塑料布
		var c_light := Color(0.18, 0.36, 0.50, 0.88) if is_night else Color(0.28, 0.72, 0.81, 0.86)
		var c_dark := Color(0.14, 0.28, 0.42, 0.90) if is_night else Color(0.21, 0.60, 0.73, 0.88)
		for r in range(GridManager.ROWS):
			var r_rect := Rect2(rect.position.x, rect.position.y + float(r) * row_h, rect.size.x, row_h)
			canvas.draw_rect(r_rect, c_light if r % 2 == 0 else c_dark, true)
		var edge_col := Color(0.08, 0.20, 0.30, 0.42)
		canvas.draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 18.0), edge_col, true)
		canvas.draw_rect(Rect2(rect.position.x, rect.end.y - 16.0, rect.size.x, 16.0), edge_col, true)
		canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 18.0, rect.size.y), edge_col, true)
		canvas.draw_rect(Rect2(rect.end.x - 18.0, rect.position.y, 18.0, rect.size.y), edge_col, true)
	else:
		# 专属洪水底图上叠加极淡 5 行深浅层次与低透明水波
		for r in range(GridManager.ROWS):
			if r % 2 == 1:
				var band_col := Color(0.05, 0.14, 0.24, 0.08) if is_night else Color(0.08, 0.30, 0.40, 0.065)
				canvas.draw_rect(Rect2(rect.position.x, rect.position.y + float(r) * row_h, rect.size.x, row_h), band_col, true)

	if surf_tex != null:
		var ox := fmod(phase * 14.0, float(surf_tex.get_width()))
		var oy := fmod(phase * 6.0, float(surf_tex.get_height()))
		var mod_col := Color(0.66, 0.80, 1.0, 0.20) if is_night else Color(0.84, 0.96, 1.0, 0.18)
		canvas.draw_texture_rect_region(surf_tex, rect, Rect2(ox, oy, rect.size.x, rect.size.y), mod_col)

	_draw_ambient_ripples(canvas, rect, phase, is_night, grid)


static func _draw_ambient_ripples(
	canvas: CanvasItem,
	rect: Rect2,
	phase: float,
	is_night: bool,
	grid: GridManager
) -> void:
	var rip_base := Color(0.72, 0.84, 1.0) if is_night else Color(0.82, 0.97, 0.95)
	# 5 个克制的低频涟漪（避免满屏闪烁）
	var anchors: Array[Vector2] = [
		Vector2(0.16, 0.22), Vector2(0.42, 0.50), Vector2(0.68, 0.16),
		Vector2(0.82, 0.68), Vector2(0.30, 0.84),
	]
	for i in range(anchors.size()):
		var cyc := fmod(phase * 0.38 + float(i) * 0.23, 1.0)
		var pos := rect.position + rect.size * anchors[i]
		var rad := 10.0 + cyc * 34.0
		var col := Color(rip_base.r, rip_base.g, rip_base.b, (1.0 - cyc) * 0.26)
		canvas.draw_arc(pos, rad, 0.0, TAU, 20, col, 1.6, true)

	# 3 颗缓慢上浮小气泡
	for i in range(3):
		var cyc := fmod(phase * 0.52 + float(i) * 0.37, 1.0)
		var bx := rect.position.x + rect.size.x * (0.22 + float(i) * 0.28) + sin(phase * 1.4 + float(i)) * 8.0
		var by := rect.position.y + rect.size.y * (0.86 - cyc * 0.55)
		var ba := sin(cyc * PI) * 0.38
		canvas.draw_circle(Vector2(bx, by), 2.4 + float(i % 2), Color(rip_base.r, rip_base.g, rip_base.b, ba))

	# 睡莲/水生植物周围轻柔水波圈（直接读取 grid.cells，零全树扫描）
	if grid == null:
		return
	for c_v: Variant in grid.cells:
		var cell := c_v as Cell
		if cell == null or cell.terrain_type != TerrainRule.TerrainType.WATER:
			continue
		if not cell.has_carrier() and not cell.is_occupied:
			continue
		var p_cyc := fmod(phase * 0.45 + float(cell.grid_pos.x * 3 + cell.grid_pos.y * 5) * 0.13, 1.0)
		var r_p := 26.0 + p_cyc * 18.0
		var a_p := (1.0 - p_cyc) * 0.20
		canvas.draw_arc(cell.position + Vector2(0.0, 12.0), r_p, 0.0, TAU, 18, Color(rip_base.r, rip_base.g, rip_base.b, a_p), 1.4, true)


static func draw_frozen_lake_water_block(canvas: CanvasItem, b: Dictionary, surf_tex: Texture2D, phase: float, is_night: bool) -> void:
	var r0 := int(b["r0"])
	var r1 := int(b["r1"])
	var c0 := int(b["c0"])
	var c1 := int(b["c1"])
	var pad_l := 4.0 if c0 == FrozenLakeService.LAKE_COL_MIN else 8.0
	var pad_r := 4.0 if c1 == FrozenLakeService.LAKE_COL_MAX else 8.0
	var pad_t := 4.0 if r0 == FrozenLakeService.LAKE_ROWS[0] else 10.0
	var pad_b := 4.0 if r1 == FrozenLakeService.LAKE_ROWS[FrozenLakeService.LAKE_ROWS.size() - 1] else 7.0
	var rect := Rect2(
		GridManager.GRID_START_X + float(c0) * GridManager.CELL_SIZE.x + pad_l,
		GridManager.GRID_START_Y + float(r0) * GridManager.CELL_SIZE.y + pad_t,
		float(c1 - c0 + 1) * GridManager.CELL_SIZE.x - pad_l - pad_r,
		float(r1 - r0 + 1) * GridManager.CELL_SIZE.y - pad_t - pad_b
	)
	var base_col := Color(0.070, 0.235, 0.455, 0.97) if is_night else Color(0.106, 0.424, 0.659, 0.97)
	var inner_col := Color(0.118, 0.360, 0.620, 0.48) if is_night else Color(0.180, 0.659, 0.863, 0.56)
	canvas.draw_rect(rect, base_col, true)
	var inset := Rect2(rect.position + Vector2(6.0, 10.0), Vector2(maxf(4.0, rect.size.x - 12.0), maxf(4.0, rect.size.y - 14.0)))
	canvas.draw_rect(inset, inner_col, true)
	if surf_tex != null:
		# 世界坐标连续 UV 偏移：相邻/L 型多格冰窟共享无缝流动焦散
		var ox := fposmod(rect.position.x + phase * 10.0, float(surf_tex.get_width()))
		var oy := fposmod(rect.position.y + phase * 4.5, float(surf_tex.get_height()))
		var surf_col := Color(0.55, 0.78, 1.0, 0.22) if is_night else Color(0.76, 0.95, 1.0, 0.24)
		canvas.draw_texture_rect_region(surf_tex, rect, Rect2(ox, oy, rect.size.x, rect.size.y), surf_col)
	# 65° 斜俯视落影：仅北侧厚冰崖投下深藏蓝宽影，南侧无上向暗影
	var north_sh := Color(0.025, 0.110, 0.240, 0.52) if is_night else Color(0.051, 0.231, 0.400, 0.46)
	var side_sh := Color(0.025, 0.110, 0.240, 0.22) if is_night else Color(0.051, 0.231, 0.400, 0.20)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, minf(11.0, rect.size.y * 0.24)), north_sh, true)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y, 3.5, rect.size.y), side_sh, true)
	canvas.draw_rect(Rect2(rect.end.x - 3.5, rect.position.y, 3.5, rect.size.y), side_sh, true)
	var sp_col := Color(0.82, 0.94, 1.0, 0.40) if is_night else Color(0.92, 0.99, 1.0, 0.58)
	var rip_col := Color(0.78, 0.92, 1.0, 0.20) if is_night else Color(0.88, 0.98, 1.0, 0.26)
	var cyc := fmod(phase * 0.36 + float(r0 * 3 + c0 * 5) * 0.19, 1.0)
	var center := rect.position + rect.size * Vector2(0.5, 0.56)
	canvas.draw_arc(center, 10.0 + cyc * minf(rect.size.x, rect.size.y) * 0.32, 0.2, TAU - 0.2, 20, Color(rip_col.r, rip_col.g, rip_col.b, (1.0 - cyc) * rip_col.a), 1.5, true)
	for i: int in range(3):
		var sx := rect.position.x + rect.size.x * fposmod(0.24 + float(i) * 0.29 + phase * 0.02, 0.86) + rect.size.x * 0.07
		var sy := rect.position.y + rect.size.y * (0.34 + float((i * 2) % 3) * 0.22)
		var pulse := 0.35 + 0.65 * maxf(0.0, sin(phase * 2.1 + float(i) * 2.3 + float(c0)))
		canvas.draw_circle(Vector2(sx, sy), 1.6 + pulse * 0.9, Color(sp_col.r, sp_col.g, sp_col.b, sp_col.a * pulse))
