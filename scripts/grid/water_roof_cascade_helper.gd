extends RefCounted
class_name WaterRoofCascadeHelper

## 屋顶水上乐园（双排充气滑水道）轻量动态水流、兜底绘制与迷你橡皮鸭漂流彩蛋
## 保持类名兼容；严格对齐 RoofLayoutHelper 屋脊折点与斜坡几何，零 Autoload 静态引用。

const TEX_RUBBER_DUCK := "res://assets/tiles/waterpark_rubber_duck.png"
const SLIDE_WALL_H := 12.0
const WATER_INSET_TOP := 22.0
const WATER_INSET_BOT := 18.0
const WATER_FALLBACK_INSET_Y := 12.0

const DUCK_INTERVAL_MIN := 30.0
const DUCK_INTERVAL_MAX := 60.0
const DUCK_SPEED := 108.0
const DUCK_SPAWN_X := 935.0
const DUCK_EXIT_X := 118.0
const DUCK_DRAW_SIZE := 34.0


static func init_duck_state() -> Dictionary:
	return {
		"active": false,
		"row": 1,
		"x": DUCK_SPAWN_X,
		"cooldown": randf_range(DUCK_INTERVAL_MIN, DUCK_INTERVAL_MAX),
		"phase": 0.0,
	}


static func force_duck_for_preview(state: Dictionary, row: int, x: float) -> void:
	state["active"] = true
	state["row"] = 1 if row == 1 else 3
	state["x"] = x
	state["phase"] = 0.0


static func tick_duck(state: Dictionary, delta: float, allow_spawn: bool) -> bool:
	if state.is_empty():
		return false
	if not allow_spawn:
		state["active"] = false
		return false
	state["phase"] = float(state.get("phase", 0.0)) + delta
	if bool(state.get("active", false)):
		var nx := float(state.get("x", DUCK_SPAWN_X)) - DUCK_SPEED * delta
		state["x"] = nx
		if nx < DUCK_EXIT_X:
			state["active"] = false
			state["cooldown"] = randf_range(DUCK_INTERVAL_MIN, DUCK_INTERVAL_MAX)
			return false
		return true
	var cd := float(state.get("cooldown", DUCK_INTERVAL_MIN)) - delta
	state["cooldown"] = cd
	if cd <= 0.0:
		state["active"] = true
		state["row"] = 1 if (randi() % 2 == 0) else 3
		state["x"] = DUCK_SPAWN_X
		return true
	return false


static func draw_duck(canvas: CanvasItem, state: Dictionary, duck_tex: Texture2D, is_night: bool) -> void:
	if canvas == null or duck_tex == null or not bool(state.get("active", false)):
		return
	var row := int(state.get("row", 1))
	var dx := float(state.get("x", DUCK_SPAWN_X))
	var phase := float(state.get("phase", 0.0))
	var dy := WaterUnitVisualHelper.get_water_mid_y(row, dx) - 6.0 + sin(phase * 4.5) * 1.8

	var fade_in := clampf((DUCK_SPAWN_X - dx) / 48.0, 0.0, 1.0)
	var fade_out := clampf((dx - DUCK_EXIT_X) / 48.0, 0.0, 1.0)
	var alpha := minf(fade_in, fade_out)
	if alpha <= 0.02:
		return

	var rip_col := Color(0.76, 0.88, 1.0, alpha * 0.44) if is_night else Color(0.90, 0.99, 1.0, alpha * 0.56)
	var ripple_y := dy + 11.0
	canvas.draw_polyline(PackedVector2Array([
		Vector2(dx + 10.0, ripple_y - 2.0),
		Vector2(dx + 22.0, ripple_y - 5.0),
		Vector2(dx + 34.0, ripple_y - 8.0),
	]), rip_col, 1.6, true)
	canvas.draw_polyline(PackedVector2Array([
		Vector2(dx + 10.0, ripple_y + 2.0),
		Vector2(dx + 22.0, ripple_y + 5.0),
		Vector2(dx + 34.0, ripple_y + 7.0),
	]), Color(rip_col.r, rip_col.g, rip_col.b, rip_col.a * 0.72), 1.4, true)

	var tilt := -0.20 if dx < RoofLayoutHelper.RIDGE_X else 0.0
	var wobble := sin(phase * 3.8) * 0.05
	var tint := Color(0.84, 0.90, 1.0, alpha) if is_night else Color(1.0, 1.0, 1.0, alpha)
	var half := DUCK_DRAW_SIZE * 0.5
	canvas.draw_set_transform(Vector2(dx, dy), tilt + wobble, Vector2.ONE)
	canvas.draw_texture_rect(duck_tex, Rect2(-half, -half, DUCK_DRAW_SIZE, DUCK_DRAW_SIZE), false, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
	_xs: Array[float],
	x0: float,
	x1: float,
	_y_row_top: float,
	_y_row_bot: float,
	surf_tex: Texture2D,
	phase: float,
	is_night: bool,
	has_left_drain: bool,
	_has_right_source: bool,
	row_idx: int
) -> void:
	var half_band := WaterparkOutletHelper.HALF_BAND
	var calibrated_pts := WaterparkOutletHelper.build_water_surface_poly(row_idx, x0, x1, half_band)
	if surf_tex != null and calibrated_pts.size() >= 3:
		var uvs := PackedVector2Array()
		var sw := maxf(1.0, float(surf_tex.get_width()))
		var sh := maxf(1.0, float(surf_tex.get_height()))
		var scroll_u := fmod(phase * 0.16 + float(row_idx) * 0.21, 1.0)
		for pt in calibrated_pts:
			var mid_p := WaterUnitVisualHelper.get_water_mid_y(row_idx, pt.x)
			uvs.append(Vector2((pt.x - x0) / sw + scroll_u, (pt.y - (mid_p - half_band)) / sh))
		var ov_col := Color(0.72, 0.84, 1.0, 0.18) if is_night else Color(0.86, 0.98, 1.0, 0.17)
		canvas.draw_polygon(calibrated_pts, PackedColorArray([ov_col]), uvs, surf_tex)

	var streak_col := Color(0.76, 0.88, 1.0, 0.26) if is_night else Color(0.92, 0.99, 1.0, 0.30)
	var eff_x1 := minf(x1, WaterparkOutletHelper.get_inner_max_x(row_idx) - 10.0)
	var span_w := maxf(100.0, eff_x1 - x0)
	for i in range(4):
		var cyc := fmod(phase * 0.42 + float(i) * 0.27 + float(row_idx) * 0.17, 1.0)
		var sx := eff_x1 - cyc * span_w
		var seg_l := 44.0 + float((i * 13) % 24)
		var max_off := WaterparkOutletHelper.get_streak_y_half(row_idx, sx)
		var sy_off := clampf((float(i % 3) - 1.0) * 14.0, -max_off, max_off)
		var p_a := Vector2(sx, WaterUnitVisualHelper.get_water_mid_y(row_idx, sx) + sy_off)
		var ex := maxf(x0, sx - seg_l)
		var p_b := Vector2(ex, WaterUnitVisualHelper.get_water_mid_y(row_idx, ex) + sy_off)
		if p_a.x - p_b.x > 6.0:
			canvas.draw_line(p_a, p_b, streak_col, 2.4, true)

	var foam_base := Color(0.76, 0.88, 1.0) if is_night else Color(0.92, 0.99, 0.98)
	if has_left_drain:
		var sy := WaterUnitVisualHelper.get_water_mid_y(row_idx, x0)
		var pr := 9.0 + sin(phase * 5.4 + float(row_idx)) * 2.5
		canvas.draw_circle(Vector2(x0 + 4.0, sy + 4.0), pr, Color(foam_base.r, foam_base.g, foam_base.b, 0.34))
		canvas.draw_circle(Vector2(x0 + 16.0, sy - 5.0), pr * 0.72, Color(foam_base.r, foam_base.g, foam_base.b, 0.26))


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
	var sh_poly := _build_slope_poly(xs, y_row_bot - 4.0, y_row_bot + 8.0)
	canvas.draw_colored_polygon(sh_poly, Color(0.10, 0.04, 0.04, 0.32 if is_night else 0.26))
	var bumper_col := Color(0.62, 0.52, 0.26) if is_night else Color(0.91, 0.67, 0.28)
	var line_col := Color(0.28, 0.16, 0.08, 0.90)
	var top_b := _build_slope_poly(xs, y_row_top + 1.0, y_row_top + SLIDE_WALL_H + 2.0)
	var bot_b := _build_slope_poly(xs, y_row_bot - SLIDE_WALL_H - 2.0, y_row_bot - 1.0)
	canvas.draw_colored_polygon(top_b, bumper_col)
	canvas.draw_colored_polygon(bot_b, bumper_col)
	var wt := y_row_top + WATER_FALLBACK_INSET_Y
	var wb := y_row_bot - WATER_FALLBACK_INSET_Y
	var w_poly := _build_slope_poly(xs, wt, wb)
	if surf_tex != null:
		var uvs := _build_slope_uvs(w_poly, x0, wt, float(surf_tex.get_width()), float(surf_tex.get_height()), fmod(phase * 0.15, 1.0))
		canvas.draw_polygon(w_poly, PackedColorArray([Color.WHITE]), uvs, surf_tex)
	else:
		canvas.draw_colored_polygon(w_poly, Color(0.20, 0.44, 0.58) if is_night else Color(0.26, 0.71, 0.82))
	for edge_y in [y_row_top + 1.0, y_row_bot - 1.0]:
		var pts := PackedVector2Array()
		for x in xs:
			pts.append(Vector2(x, edge_y + RoofLayoutHelper.get_slope_y(x)))
		canvas.draw_polyline(pts, line_col, 3.0, true)
