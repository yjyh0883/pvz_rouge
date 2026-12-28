extends RefCounted
class_name WaterparkOutletHelper

## 屋顶水上乐园右端 U 型围栏内边界裁剪与水箱双管出水口动态水流绘制器
## 坐标基于 lawn_roof_waterpark_day/night.jpg (1400x600) 映射到 Background(-151, 0, 1703, 720) 实测。
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const CAP_START_X := 910.0
const HALF_BAND := 32.0
const MAX_X_R1 := 975.0
const MAX_X_R3 := 978.0

const CAP_TOP_R1: Array[Vector2] = [
	Vector2(936.0, 227.5),
	Vector2(954.0, 233.0),
	Vector2(966.0, 241.0),
	Vector2(973.0, 251.0),
	Vector2(975.0, 259.0),
]
const CAP_BOT_R1: Array[Vector2] = [
	Vector2(973.0, 267.0),
	Vector2(967.0, 276.0),
	Vector2(955.0, 284.0),
	Vector2(936.0, 289.4),
]

const CAP_TOP_R3: Array[Vector2] = [
	Vector2(936.0, 464.5),
	Vector2(956.0, 469.0),
	Vector2(969.0, 476.0),
	Vector2(976.0, 486.0),
	Vector2(978.0, 496.0),
]
const CAP_BOT_R3: Array[Vector2] = [
	Vector2(975.0, 506.0),
	Vector2(967.0, 516.0),
	Vector2(954.0, 524.0),
	Vector2(936.0, 528.0),
]

const STREAM_L_R1: Array[Vector2] = [
	Vector2(967.0, 233.0),
	Vector2(953.0, 243.0),
	Vector2(938.0, 257.0),
	Vector2(924.0, 274.0),
]
const STREAM_R_R1: Array[Vector2] = [
	Vector2(972.0, 248.0),
	Vector2(962.0, 258.0),
	Vector2(954.0, 269.0),
	Vector2(948.0, 281.0),
]
const SPLASH_R1 := Vector2(934.0, 278.0)

const STREAM_L_R3: Array[Vector2] = [
	Vector2(978.0, 422.0),
	Vector2(958.0, 437.0),
	Vector2(940.0, 459.0),
	Vector2(924.0, 484.0),
]
const STREAM_R_R3: Array[Vector2] = [
	Vector2(998.0, 437.0),
	Vector2(981.0, 454.0),
	Vector2(968.0, 473.0),
	Vector2(958.0, 492.0),
]
const SPLASH_R3 := Vector2(942.0, 492.0)


static func get_inner_max_x(row: int) -> float:
	if row == 1:
		return MAX_X_R1
	if row == 3:
		return MAX_X_R3
	return RoofLayoutHelper.ROOF_START_X + 9.0 * RoofLayoutHelper.ROOF_CELL_W


static func build_water_surface_poly(
	row: int,
	x0: float,
	x1: float,
	half_band: float = HALF_BAND
) -> PackedVector2Array:
	var max_x := get_inner_max_x(row)
	var use_cap := (row == 1 or row == 3) and x1 >= CAP_START_X
	var straight_end := CAP_START_X if use_cap else minf(x1, max_x)
	var pts := PackedVector2Array()
	if straight_end <= x0:
		return pts

	var xs: Array[float] = [x0]
	if x0 < RoofLayoutHelper.RIDGE_X and RoofLayoutHelper.RIDGE_X < straight_end:
		xs.append(RoofLayoutHelper.RIDGE_X)
	xs.append(straight_end)

	for x in xs:
		pts.append(Vector2(x, WaterUnitVisualHelper.get_water_mid_y(row, x) - half_band))
	if use_cap:
		var cap_t: Array[Vector2] = CAP_TOP_R1 if row == 1 else CAP_TOP_R3
		var cap_b: Array[Vector2] = CAP_BOT_R1 if row == 1 else CAP_BOT_R3
		for pt in cap_t:
			pts.append(pt)
		for pt in cap_b:
			pts.append(pt)
	for i in range(xs.size() - 1, -1, -1):
		var x := xs[i]
		pts.append(Vector2(x, WaterUnitVisualHelper.get_water_mid_y(row, x) + half_band))
	return pts


static func get_streak_y_half(row: int, wx: float) -> float:
	var max_x := get_inner_max_x(row)
	if wx <= CAP_START_X:
		return 16.0
	var t := clampf((wx - CAP_START_X) / maxf(1.0, max_x - CAP_START_X), 0.0, 1.0)
	return lerpf(16.0, 4.0, t * t)


static func _sample_chain(pts: Array[Vector2], u: float) -> Vector2:
	var segs := pts.size() - 1
	var scaled := clampf(u, 0.0, 1.0) * float(segs)
	var idx := mini(int(floor(scaled)), segs - 1)
	return pts[idx].lerp(pts[idx + 1], scaled - float(idx))


static func _build_stream_poly(left_pts: Array[Vector2], right_pts: Array[Vector2]) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for p in left_pts:
		poly.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		poly.append(right_pts[i])
	return poly


static func draw_outlets(canvas: CanvasItem, phase: float, is_night: bool) -> void:
	if canvas == null:
		return
	_draw_single_outlet(canvas, STREAM_L_R1, STREAM_R_R1, SPLASH_R1, phase, is_night, 0.0, 0.86)
	_draw_single_outlet(canvas, STREAM_L_R3, STREAM_R_R3, SPLASH_R3, phase, is_night, 0.37, 1.0)


static func _draw_single_outlet(
	canvas: CanvasItem,
	left_pts: Array[Vector2],
	right_pts: Array[Vector2],
	splash_pos: Vector2,
	phase: float,
	is_night: bool,
	seed_off: float,
	scale_w: float
) -> void:
	var veil_a := (0.14 + 0.06 * sin(phase * 6.5 + seed_off * TAU)) * (0.85 if is_night else 1.0)
	var veil_c := Color(0.72, 0.88, 1.0, veil_a) if is_night else Color(0.88, 0.99, 1.0, veil_a)
	canvas.draw_colored_polygon(_build_stream_poly(left_pts, right_pts), veil_c)

	var streak_base := Color(0.78, 0.91, 1.0) if is_night else Color(0.95, 1.0, 1.0)
	var cyan_base := Color(0.42, 0.72, 0.96) if is_night else Color(0.56, 0.92, 1.0)
	var lane_fs: Array[float] = [0.18, 0.38, 0.54, 0.72, 0.86]
	for i in range(lane_fs.size()):
		var f := lane_fs[i]
		var spd := 1.85 + float(i % 3) * 0.22
		for j in range(2):
			var u0 := fmod(phase * spd + float(i) * 0.19 + float(j) * 0.50 + seed_off, 1.0)
			var u1 := minf(1.0, u0 + 0.28)
			if u1 - u0 < 0.04:
				continue
			var eu0 := 0.22 * u0 + 0.78 * u0 * u0
			var eu1 := 0.22 * u1 + 0.78 * u1 * u1
			var em := (eu0 + eu1) * 0.5
			var pa := _sample_chain(left_pts, eu0).lerp(_sample_chain(right_pts, eu0), f)
			var pm := _sample_chain(left_pts, em).lerp(_sample_chain(right_pts, em), f)
			var pb := _sample_chain(left_pts, eu1).lerp(_sample_chain(right_pts, eu1), f)
			var fade := sin(clampf((u0 + u1) * 0.5, 0.0, 1.0) * PI)
			var col := streak_base if (i % 2 == 0) else cyan_base
			var a := fade * (0.64 if is_night else 0.80)
			canvas.draw_polyline(PackedVector2Array([pa, pm, pb]), Color(col.r, col.g, col.b, a), (2.6 if i % 2 == 0 else 2.0) * scale_w, true)

	# 管口柔和涌出高光（贴合管口暗边，不生硬切白条）
	var lip_a := 0.26 + 0.12 * cos(phase * 8.2 + seed_off * TAU)
	var lip_l := left_pts[0].lerp(right_pts[0], 0.16)
	var lip_r := left_pts[0].lerp(right_pts[0], 0.84)
	canvas.draw_line(lip_l, lip_r, Color(streak_base.r, streak_base.g, streak_base.b, lip_a * (0.80 if is_night else 1.0)), 1.6 * scale_w, true)

	# 入水处扩散椭圆涟漪（严格收在右端 U 型围栏内）
	for k in range(2):
		var cyc := fmod(phase * 1.15 + float(k) * 0.50 + seed_off, 1.0)
		var rx := (14.0 + cyc * 24.0) * scale_w
		var ry := (5.5 + cyc * 8.0) * scale_w
		var ra := (1.0 - cyc) * (0.42 if is_night else 0.54)
		var r_col := Color(streak_base.r, streak_base.g, streak_base.b, ra)
		var center := splash_pos + Vector2(-cyc * 12.0, 0.0)
		canvas.draw_set_transform(center, 0.0, Vector2(1.0, ry / maxf(1.0, rx)))
		canvas.draw_arc(Vector2.ZERO, rx, 0.15, PI * 1.85, 16, r_col, 1.9, true)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 落水点翻涌扁平白沫团与细碎水珠
	var foam_col := Color(streak_base.r, streak_base.g, streak_base.b, 0.36 if is_night else 0.48)
	for m in range(4):
		var ang := phase * 7.2 + float(m) * 1.65 + seed_off * TAU
		var fx := splash_pos.x + (float(m) - 1.5) * 9.5 * scale_w + sin(ang * 0.7) * 2.5
		var fy := splash_pos.y + sin(ang) * 2.2 - 1.0
		var fr := (5.2 + float(m % 2) * 2.0 + cos(ang) * 1.2) * scale_w
		canvas.draw_set_transform(Vector2(fx, fy), 0.0, Vector2(1.15, 0.56))
		canvas.draw_circle(Vector2.ZERO, fr, foam_col)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var drop_col := Color(streak_base.r, streak_base.g, streak_base.b, 0.62 if is_night else 0.80)
	for d_i in range(4):
		var cyc := fmod(phase * 1.9 + float(d_i) * 0.27 + seed_off, 1.0)
		var spread := -16.0 - float(d_i) * 6.5 if (d_i % 2 == 0) else -4.0 + float(d_i) * 4.5
		var dx := splash_pos.x + spread * cyc * scale_w
		var dy := splash_pos.y - (sin(cyc * PI) * (13.0 + float(d_i % 2) * 5.0)) * scale_w + cyc * 2.0
		var da := sin(cyc * PI) * drop_col.a
		canvas.draw_circle(Vector2(dx, dy), (2.1 - cyc * 0.6) * scale_w, Color(drop_col.r, drop_col.g, drop_col.b, da))
