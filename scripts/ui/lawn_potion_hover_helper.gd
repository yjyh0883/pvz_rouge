extends RefCounted
class_name LawnPotionHoverHelper

## World-space compact danger highlights and short warning bars for lawn potions (zero Autoload static refs).

const HOVER_WARN_TEXT: Dictionary = {
	IZombiePotionCatalog.RAGE: "⚠ 持续掉血",
	IZombiePotionCatalog.GEL: "⚠ 降速·禁移",
	IZombiePotionCatalog.CLOAK: "⚠ 射程减半",
	IZombiePotionCatalog.CATALYST: "⚠ 5秒自爆·伤邻格",
}


static func find_footprint_potion_hits(grid: GridManager, anchor: Vector2i, pd: PlantData = null) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	if grid == null:
		return hits
	var coords: Array[Vector2i] = [anchor]
	if pd != null and MultiCellHelper.is_multi_cell(pd):
		coords = MultiCellHelper.get_occupied_coords(anchor, pd)
	for gp: Vector2i in coords:
		var entry: Dictionary = LawnPotionService.get_entry(gp)
		if entry.is_empty():
			continue
		var pid: String = str(entry.get("id", ""))
		if pid == "":
			continue
		hits.append({
			"gp": gp,
			"id": pid,
			"is_puddle": bool(entry.get("is_puddle", false)),
		})
	return hits


static func draw_mobile_potion_pre_highlights(canvas: CanvasItem, grid: GridManager, pulse_t: float, exclude_coords: Array[Vector2i] = []) -> void:
	if not PlatformProfile.is_mobile() or canvas == null or grid == null:
		return
	var coords: Array[Vector2i] = LawnPotionService.get_active_coords()
	if coords.is_empty():
		return
	var pulse: float = 0.5 + 0.5 * sin(pulse_t * 1.4)
	var fill_col := Color(0.30, 0.08, 0.36, 0.14 + 0.06 * pulse)
	var border_col := Color(0.76, 0.30, 0.96, 0.72 + 0.14 * pulse)
	var roof: bool = RoofLayoutHelper.is_roof_active(grid)
	var cell_sz: Vector2 = RoofLayoutHelper.get_cell_size(grid)
	for gp: Vector2i in coords:
		if gp in exclude_coords:
			continue
		var wpos: Vector2 = grid.grid_to_world(gp.y, gp.x)
		_draw_cell_frame(canvas, roof, gp, wpos, cell_sz, 3.0, fill_col, border_col, 2.2)


static func draw_potion_hover_warning(
	canvas: CanvasItem,
	grid: GridManager,
	hover_grid: Vector2i,
	hover_world: Vector2,
	pulse_t: float,
	pd: PlantData = null
) -> Array[Vector2i]:
	var hit_coords: Array[Vector2i] = []
	if canvas == null or grid == null:
		return hit_coords
	var hits: Array[Dictionary] = find_footprint_potion_hits(grid, hover_grid, pd)
	if hits.is_empty():
		return hit_coords

	var pulse: float = 0.5 + 0.5 * sin(pulse_t * 1.9)
	var border_col: Color = Color(0.71, 0.24, 0.94, 0.96).lerp(Color(1.0, 0.48, 0.13, 0.98), pulse)
	var fill_col := Color(0.32, 0.08, 0.36, 0.28 + 0.14 * pulse)
	var roof: bool = RoofLayoutHelper.is_roof_active(grid)
	var cell_sz: Vector2 = RoofLayoutHelper.get_cell_size(grid)
	for h: Dictionary in hits:
		var gp: Vector2i = h["gp"] as Vector2i
		hit_coords.append(gp)
		var cell_wpos: Vector2 = grid.grid_to_world(gp.y, gp.x)
		_draw_cell_frame(canvas, roof, gp, cell_wpos, cell_sz, 2.0, fill_col, border_col, 3.5)

	var primary_pid: String = str(hits[0].get("id", ""))
	var txt: String = str(HOVER_WARN_TEXT.get(primary_pid, "⚠ 毒药格"))
	var font: Font = FontStyles.get_body_font()
	if font == null:
		font = ThemeDB.fallback_font
	if font == null:
		return hit_coords
	var mobile: bool = PlatformProfile.is_mobile()
	var fsz: int = 14 if mobile else 12
	var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var pw: float = clampf(tw + 22.0, 100.0, 190.0)
	var ph: float = 26.0 if mobile else 24.0
	var px: float = clampf(hover_world.x - pw * 0.5, 16.0, 1264.0 - pw)
	var py: float = (hover_world.y + 44.0) if hover_grid.y == 0 else (hover_world.y - 74.0)
	py = clampf(py, 18.0, 690.0 - ph)
	var bar_rect := Rect2(px, py, pw, ph)
	var is_cat: bool = primary_pid == IZombiePotionCatalog.CATALYST
	var bar_border: Color = Color(1.0, 0.44, 0.24, 0.98) if is_cat else Color(1.0, 0.62, 0.24, 0.96)
	var text_col: Color = Color(1.0, 0.46, 0.30) if is_cat else Color(1.0, 0.90, 0.56)
	canvas.draw_rect(bar_rect, Color(0.14, 0.04, 0.18, 0.92))
	canvas.draw_rect(bar_rect, bar_border, false, 2.0)
	var ty: float = py + ph * 0.5 + (font.get_ascent(fsz) - font.get_descent(fsz)) * 0.5
	canvas.draw_string(font, Vector2(px, ty), txt, HORIZONTAL_ALIGNMENT_CENTER, pw, fsz, text_col)
	return hit_coords


static func _draw_cell_frame(
	canvas: CanvasItem,
	roof: bool,
	gp: Vector2i,
	cell_world: Vector2,
	cell_sz: Vector2,
	inset: float,
	fill_col: Color,
	border_col: Color,
	width: float
) -> void:
	if roof:
		var quad: PackedVector2Array = RoofLayoutHelper.get_cell_quad(gp.y, gp.x, inset)
		if quad.size() >= 4:
			canvas.draw_colored_polygon(quad, fill_col)
			var closed := PackedVector2Array([quad[0], quad[1], quad[2], quad[3], quad[0]])
			canvas.draw_polyline(closed, border_col, width)
	else:
		var rect := Rect2(cell_world - cell_sz * 0.5 + Vector2(inset, inset), cell_sz - Vector2(inset * 2.0, inset * 2.0))
		canvas.draw_rect(rect, fill_col)
		canvas.draw_rect(rect, border_col, false, width)
