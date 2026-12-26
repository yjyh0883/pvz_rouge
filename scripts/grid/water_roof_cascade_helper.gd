extends RefCounted
class_name WaterRoofCascadeHelper

## 屋顶水上乐园（双排充气滑水道）轻量动态水流与兜底绘制辅助器
## 保持类名兼容；严格对齐 RoofLayoutHelper 屋脊折点与斜坡几何，零 Autoload 静态引用。

const SLIDE_WALL_H := 12.0
const WATER_INSET_TOP := 22.0
const WATER_INSET_BOT := 18.0
const WATER_FALLBACK_INSET_Y := 12.0


static func draw_roof_block(
	canvas: CanvasItem,
	b: Dictionary,
	surf_tex: Texture2D,
	phase: float,
	is_night: bool,
	use_waterpark_bg: bool
) -> void:
	var r0 := int(b["r0"])
	var r1 := int(b["r1"])
	var c0 := int(b["c0"])
	var c1 := int(b["c1"])
	var x0 := RoofLayoutHelper.ROOF_START_X + float(c0) * RoofLayoutHelper.ROOF_CELL_W
	var x1 := RoofLayoutHelper.ROOF_START_X + float(c1 + 1) * RoofLayoutHelper.ROOF_CELL_W
	var xs := _build_ridge_xs(x0, x1)

	for r in range(r0, r1 + 1):
		var y_row_top := RoofLayoutHelper.ROOF_START_Y + float(r) * RoofLayoutHelper.ROOF_CELL_H
		var y_row_bot := y_row_top + RoofLayoutHelper.ROOF_CELL_H
		if use_waterpark_bg:
			_draw_waterpark_overlay(canvas, xs, x0, x1, y_row_top, y_row_bot, surf_tex, phase, is_night, c0 == 0, c1 == GridManager.COLS - 1, r)
		else:
			_draw_inflatable_fallback(canvas, xs, x0, x1, y_row_top, y_row_bot, surf_tex, phase, is_night)


static func _build_ridge_xs(x0: float, x1: float) -> Array[float]:
	var xs: Array[float] = [x0]
	if x0 < RoofLayoutHelper.RIDGE_X and RoofLayoutHelper.RIDGE_X < x1:
		xs.append(RoofLayoutHelper.RIDGE_X)
	if x0 < RoofLayoutHelper.RIGHT_RIDGE_X and RoofLayoutHelper.RIGHT_RIDGE_X < x1:
		xs.append(RoofLayoutHelper.RIGHT_RIDGE_X)
	xs.append(x1)
	return xs


static func _build_slope_poly(xs: Array[float], y_top: float, y_bot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for x in xs:
		pts.append(Vector2(x, y_top + RoofLayoutHelper.get_slope_y(x)))
	for i in range(xs.size() - 1, -1, -1):
		var x := xs[i]
		pts.append(Vector2(x, y_bot + RoofLayoutHelper.get_slope_y(x)))
	return pts


static func _build_slope_uvs(poly: PackedVector2Array, x0: float, y_top: float, tw: float, th: float, scroll_u: float) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	var sw := maxf(1.0, tw)
	var sh := maxf(1.0, th)
	for pt in poly:
		var u := (pt.x - x0) / sw + scroll_u
		var v := (pt.y - (y_top + RoofLayoutHelper.get_slope_y(pt.x))) / sh
		uvs.append(Vector2(u, v))
	return uvs


static func _draw_waterpark_overlay(
	canvas: CanvasItem,
	xs: Array[float],
	x0: float,
	x1: float,
	y_row_top: float,
	y_row_bot: float,
	surf_tex: Texture2D,
	phase: float,
	is_night: bool,
	has_left_drain: bool,
	has_right_source: bool,
	row_idx: int
) -> void:
	var wt := y_row_top + WATER_INSET_TOP
	var wb := y_row_bot - WATER_INSET_BOT
	var calibrated_pts := PackedVector2Array()
	for x in xs:
		calibrated_pts.append(Vector2(x, WaterUnitVisualHelper.get_water_mid_y(row_idx, x) - 26.0))
	for i in range(xs.size() - 1, -1, -1):
		var x := xs[i]
		calibrated_pts.append(Vector2(x, WaterUnitVisualHelper.get_water_mid_y(row_idx, x) + 26.0))
	if surf_tex != null:
		var uvs := PackedVector2Array()
		var sw := maxf(1.0, float(surf_tex.get_width()))
		var sh := maxf(1.0, float(surf_tex.get_height()))
		var scroll_u := fmod(phase * 0.16 + float(row_idx) * 0.21, 1.0)
		for pt in calibrated_pts:
			var mid_p := WaterUnitVisualHelper.get_water_mid_y(row_idx, pt.x)
			uvs.append(Vector2((pt.x - x0) / sw + scroll_u, (pt.y - (mid_p - 26.0)) / sh))
		var ov_col := Color(0.72, 0.84, 1.0, 0.18) if is_night else Color(0.86, 0.98, 1.0, 0.17)
		canvas.draw_polygon(calibrated_pts, PackedColorArray([ov_col]), uvs, surf_tex)

	# 顺坡向左滑动的柔和白色水流速度丝线（精准对齐手绘滑道蓝水面中心）
	var streak_col := Color(0.76, 0.88, 1.0, 0.26) if is_night else Color(0.92, 0.99, 1.0, 0.30)
	var span_w := maxf(100.0, x1 - x0)
	for i in range(4):
		var cyc := fmod(phase * 0.42 + float(i) * 0.27 + float(row_idx) * 0.17, 1.0)
		var sx := x1 - cyc * span_w
		var seg_l := 44.0 + float((i * 13) % 24)
		var sy_off := (float(i % 3) - 1.0) * 14.0
		var p_a := Vector2(sx, WaterUnitVisualHelper.get_water_mid_y(row_idx, sx) + sy_off)
		var ex := maxf(x0, sx - seg_l)
		var p_b := Vector2(ex, WaterUnitVisualHelper.get_water_mid_y(row_idx, ex) + sy_off)
		if p_a.x - p_b.x > 6.0:
			canvas.draw_line(p_a, p_b, streak_col, 2.4, true)

	# 左右端柔和呼吸式水花泡沫点缀
	var foam_base := Color(0.76, 0.88, 1.0) if is_night else Color(0.92, 0.99, 0.98)
	if has_left_drain:
		var sy := WaterUnitVisualHelper.get_water_mid_y(row_idx, x0)
		var pr := 9.0 + sin(phase * 5.4 + float(row_idx)) * 2.5
		canvas.draw_circle(Vector2(x0 - 8.0, sy + 6.0), pr, Color(foam_base.r, foam_base.g, foam_base.b, 0.34))
		canvas.draw_circle(Vector2(x0 + 6.0, sy - 6.0), pr * 0.72, Color(foam_base.r, foam_base.g, foam_base.b, 0.26))
	if has_right_source:
		var sy_r := WaterUnitVisualHelper.get_water_mid_y(row_idx, x1)
		var pr_r := 8.5 + cos(phase * 5.2 + float(row_idx)) * 2.2
		canvas.draw_circle(Vector2(x1 - 4.0, sy_r), pr_r, Color(foam_base.r, foam_base.g, foam_base.b, 0.32))


static func _draw_inflatable_fallback(
	canvas: CanvasItem,
	xs: Array[float],
	x0: float,
	x1: float,
	y_row_top: float,
	y_row_bot: float,
	surf_tex: Texture2D,
	phase: float,
	is_night: bool
) -> void:
	# 柔和红瓦投影
	var sh_poly := _build_slope_poly(xs, y_row_bot - 4.0, y_row_bot + 8.0)
	canvas.draw_colored_polygon(sh_poly, Color(0.10, 0.04, 0.04, 0.32 if is_night else 0.26))
	# 明黄充气侧护栏 + 深棕粗描边
	var bumper_col := Color(0.62, 0.52, 0.26) if is_night else Color(0.95, 0.76, 0.18)
	var line_col := Color(0.18, 0.10, 0.06, 0.90)
	var top_b := _build_slope_poly(xs, y_row_top + 1.0, y_row_top + SLIDE_WALL_H + 2.0)
	var bot_b := _build_slope_poly(xs, y_row_bot - SLIDE_WALL_H - 2.0, y_row_bot - 1.0)
	canvas.draw_colored_polygon(top_b, bumper_col)
	canvas.draw_colored_polygon(bot_b, bumper_col)
	# 宽大蓝青流动水面（~78px 有效高度）
	var wt := y_row_top + WATER_FALLBACK_INSET_Y
	var wb := y_row_bot - WATER_FALLBACK_INSET_Y
	var w_poly := _build_slope_poly(xs, wt, wb)
	if surf_tex != null:
		var uvs := _build_slope_uvs(w_poly, x0, wt, float(surf_tex.get_width()), float(surf_tex.get_height()), fmod(phase * 0.15, 1.0))
		canvas.draw_polygon(w_poly, PackedColorArray([Color.WHITE]), uvs, surf_tex)
	else:
		canvas.draw_colored_polygon(w_poly, Color(0.20, 0.44, 0.58) if is_night else Color(0.28, 0.72, 0.81))
	for edge_y in [y_row_top + 1.0, y_row_bot - 1.0]:
		var pts := PackedVector2Array()
		for x in xs:
			pts.append(Vector2(x, edge_y + RoofLayoutHelper.get_slope_y(x)))
		canvas.draw_polyline(pts, line_col, 3.0, true)
