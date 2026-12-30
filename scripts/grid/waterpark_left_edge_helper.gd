extends RefCounted
class_name WaterparkLeftEdgeHelper

## 屋顶水上乐园左缘三层结构绘制器：
## 左缘暗色砖墙收框 + 下层暗渠天沟排水 + 贯穿5行镂空铁格栅检修栈道 + 合页矮齿滤水闸 + 坚果锚定标识。
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const WATER_ROWS: Array[int] = [1, 3]
const LAND_ROWS: Array[int] = [0, 2, 4]
const BUMPER_X := 160.0
const GATE_OPEN_SEC := 0.15
const GATE_HOLD_SEC := 0.25
const GATE_CLOSE_SEC := 0.35

const DECK_TOP_Y := 212.0
const DECK_BOT_Y := 696.0


static func init_gate_state() -> Dictionary:
	return {"open": {1: 0.0, 3: 0.0}, "timer": {1: 0.0, 3: 0.0}}


static func reset_gate_state(state: Dictionary) -> void:
	if state.is_empty(): return
	var open_d: Dictionary = state.get("open", {}) as Dictionary
	var timer_d: Dictionary = state.get("timer", {}) as Dictionary
	for r: int in WATER_ROWS:
		open_d[r] = 0.0; timer_d[r] = 0.0
	state["open"] = open_d; state["timer"] = timer_d


static func trigger_gate(state: Dictionary, row: int) -> bool:
	if not (row in WATER_ROWS) or state.is_empty(): return false
	var timer_d: Dictionary = state.get("timer", {}) as Dictionary
	var open_d: Dictionary = state.get("open", {}) as Dictionary
	timer_d[row] = GATE_OPEN_SEC + GATE_HOLD_SEC + GATE_CLOSE_SEC
	open_d[row] = 0.05
	state["timer"] = timer_d; state["open"] = open_d
	return true


static func tick_gates(state: Dictionary, delta: float) -> bool:
	if state.is_empty():
		return false
	var timer_d: Dictionary = state.get("timer", {}) as Dictionary
	var open_d: Dictionary = state.get("open", {}) as Dictionary
	var total := GATE_OPEN_SEC + GATE_HOLD_SEC + GATE_CLOSE_SEC
	var any_active := false
	for r: int in WATER_ROWS:
		var prev_rem := float(timer_d.get(r, 0.0))
		if prev_rem <= 0.0:
			open_d[r] = 0.0
			continue
		any_active = true
		var rem := maxf(0.0, prev_rem - delta)
		timer_d[r] = rem
		if rem <= 0.0:
			open_d[r] = 0.0
			continue
		var elapsed := total - rem
		if elapsed < GATE_OPEN_SEC:
			var u := clampf(elapsed / GATE_OPEN_SEC, 0.0, 1.0)
			open_d[r] = 1.0 - pow(1.0 - u, 3.0)
		elif elapsed < GATE_OPEN_SEC + GATE_HOLD_SEC:
			open_d[r] = 1.0
		else:
			var u := clampf((elapsed - GATE_OPEN_SEC - GATE_HOLD_SEC) / GATE_CLOSE_SEC, 0.0, 1.0)
			open_d[r] = clampf((1.0 - u) * (1.0 + 0.18 * sin(u * PI * 2.0)), 0.0, 1.0)
	state["timer"] = timer_d
	state["open"] = open_d
	return any_active


static func _walkway_x_range(y: float) -> Vector2:
	var t := clampf((y - DECK_TOP_Y) / (DECK_BOT_Y - DECK_TOP_Y), 0.0, 1.0)
	return Vector2(lerpf(104.0, 96.0, t), lerpf(152.0, 146.0, t))


static func draw_left_margin_structure(canvas: CanvasItem, phase: float, is_night: bool) -> void:
	if canvas == null:
		return
	var top_xr := _walkway_x_range(DECK_TOP_Y)
	var bot_xr := _walkway_x_range(DECK_BOT_Y)
	var ext_xr := _walkway_x_range(752.0)

	# 1. 紧贴栈道左侧的参差砖墙护边（不拉成大面积悬空矩形，保留左侧烟囱与天空背景）
	var wall_col := Color(0.11, 0.10, 0.17, 0.86) if is_night else Color(0.26, 0.13, 0.10, 0.82)
	var mortar_col := Color(0.06, 0.06, 0.10, 0.42) if is_night else Color(0.14, 0.06, 0.04, 0.38)
	var step_pts := PackedVector2Array([Vector2(top_xr.x + 2.0, 198.0), Vector2(ext_xr.x + 2.0, 752.0)])
	var y_edge := 752.0
	var b_idx := 0
	while y_edge >= 198.0:
		var rx := _walkway_x_range(y_edge).x
		var w_off := 20.0 + float((b_idx * 7) % 3) * 6.0
		if y_edge < 226.0: w_off *= 0.65
		step_pts.append(Vector2(rx - w_off, y_edge))
		var y_top := maxf(198.0, y_edge - 26.0)
		step_pts.append(Vector2(_walkway_x_range(y_top).x - w_off, y_top))
		y_edge = y_top - 2.0
		b_idx += 1
	canvas.draw_colored_polygon(step_pts, wall_col)
	var brick_y := 222.0
	var row_i := 0
	while brick_y < 746.0:
		var rx := _walkway_x_range(brick_y).x
		var lx := rx - (20.0 + float((row_i * 3) % 3) * 5.0)
		canvas.draw_line(Vector2(lx, brick_y + 4.0), Vector2(rx + 1.0, brick_y), mortar_col, 1.4, true)
		brick_y += 28.0; row_i += 1
	# 柔和过渡暗边，将砖墙融于背景烟囱
	for f_i in range(2):
		var f_off := 28.0 + float(f_i) * 10.0
		var f_a := 0.24 if f_i == 0 else 0.11
		var f_col := Color(0.06, 0.05, 0.10, f_a) if is_night else Color(0.14, 0.07, 0.05, f_a)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(top_xr.x - f_off, 206.0), Vector2(top_xr.x - 16.0, 206.0), Vector2(ext_xr.x - 16.0, 752.0), Vector2(ext_xr.x - f_off, 752.0)]), f_col)
	var shade_poly := PackedVector2Array([Vector2(top_xr.x - 16.0, 198.0), Vector2(top_xr.x + 2.0, 198.0), Vector2(ext_xr.x + 2.0, 752.0), Vector2(ext_xr.x - 16.0, 752.0)])
	canvas.draw_colored_polygon(shade_poly, Color(0.03, 0.02, 0.06, 0.36 if is_night else 0.28))

	# 2. 下层暗渠金属天沟（横跨水道出口下方，透出水下排泄泡沫）
	var gutter_col := Color(0.14, 0.14, 0.22, 0.94) if is_night else Color(0.24, 0.20, 0.28, 0.92)
	var gutter_edge := Color(0.28, 0.30, 0.42, 0.90) if is_night else Color(0.46, 0.40, 0.50, 0.90)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(top_xr.x - 14.0, DECK_TOP_Y), Vector2(top_xr.y - 10.0, DECK_TOP_Y), Vector2(ext_xr.y - 10.0, 720.0), Vector2(ext_xr.x - 14.0, 720.0)]), gutter_col)
	canvas.draw_line(Vector2(top_xr.x - 14.0, DECK_TOP_Y), Vector2(ext_xr.x - 14.0, 720.0), gutter_edge, 3.0, true)

	var foam_c := Color(0.68, 0.85, 1.0, 0.42) if is_night else Color(0.86, 0.97, 1.0, 0.54)
	var water_c := Color(0.32, 0.62, 0.86, 0.38) if is_night else Color(0.36, 0.78, 0.92, 0.44)
	for sp: Vector2 in [Vector2(324.0, 382.0), Vector2(566.0, 626.0)]:
		var y0 := sp.x; var y1 := sp.y
		var r0 := _walkway_x_range(y0); var r1 := _walkway_x_range(y1)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(r0.x - 6.0, y0), Vector2(r0.y - 2.0, y0), Vector2(r1.y - 2.0, y1 + 10.0), Vector2(r1.x - 6.0, y1 + 10.0)]), water_c)
		for k in range(5):
			var frac := fmod(phase * 1.1 + float(k) * 0.21, 1.0)
			var sy := y0 + frac * (y1 - y0 - 8.0)
			var xr := _walkway_x_range(sy)
			var sx := lerpf(xr.y - 6.0, xr.x - 4.0, frac * 0.75 + 0.12)
			canvas.draw_line(Vector2(sx + 8.0, sy), Vector2(sx - 6.0, sy + 14.0), foam_c, 2.8, true)

	# 3. 贯穿 5 行的镂空铁格栅检修栈道
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(top_xr.x - 4.0, DECK_TOP_Y + 6.0), Vector2(top_xr.y + 5.0, DECK_TOP_Y + 6.0), Vector2(bot_xr.y + 5.0, DECK_BOT_Y + 8.0), Vector2(bot_xr.x - 4.0, DECK_BOT_Y + 8.0)]), Color(0.03, 0.02, 0.05, 0.44))

	var rail_col := Color(0.24, 0.28, 0.36, 0.96) if is_night else Color(0.36, 0.39, 0.45, 0.96)
	var rail_hi := Color(0.46, 0.56, 0.70, 0.65) if is_night else Color(0.72, 0.76, 0.82, 0.70)
	var dark_edge := Color(0.08, 0.09, 0.14, 0.95)
	var deck_land := Color(0.18, 0.20, 0.28, 0.76) if is_night else Color(0.26, 0.28, 0.34, 0.72)
	var deck_water := Color(0.14, 0.24, 0.34, 0.34) if is_night else Color(0.20, 0.32, 0.40, 0.30)

	var y_seg := DECK_TOP_Y
	while y_seg < DECK_BOT_Y:
		var y_next := minf(DECK_BOT_Y, y_seg + 16.0)
		var over_w := (y_seg >= 322.0 and y_seg <= 382.0) or (y_seg >= 564.0 and y_seg <= 624.0)
		var a := _walkway_x_range(y_seg); var b := _walkway_x_range(y_next)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(a.x, y_seg), Vector2(a.y, y_seg), Vector2(b.y, y_next), Vector2(b.x, y_next)]), deck_water if over_w else deck_land)
		y_seg = y_next

	# 纵向 3 根承重钢纵梁
	for f: float in [0.25, 0.50, 0.75]:
		var p0 := Vector2(lerpf(top_xr.x, top_xr.y, f), DECK_TOP_Y)
		var p1 := Vector2(lerpf(bot_xr.x, bot_xr.y, f), DECK_BOT_Y)
		canvas.draw_line(p0, p1, rail_col, 2.2, true)

	# 等距倾斜横向格栅条（-0.18 贴合屋顶透视）
	var sy := DECK_TOP_Y + 4.0
	while sy < DECK_BOT_Y - 2.0:
		var xr := _walkway_x_range(sy)
		var dx := xr.y - xr.x
		var p_l := Vector2(xr.x + 2.0, sy + dx * 0.14)
		var p_r := Vector2(xr.y - 2.0, sy)
		canvas.draw_line(p_l, p_r, dark_edge, 3.6, true)
		canvas.draw_line(p_l, p_r, rail_col, 2.0, true)
		sy += 11.0

	# 左右主钢梁与铆钉
	for side_i in range(2):
		var sx0 := top_xr.x if side_i == 0 else top_xr.y
		var sx1 := bot_xr.x if side_i == 0 else bot_xr.y
		canvas.draw_line(Vector2(sx0, DECK_TOP_Y), Vector2(sx1, DECK_BOT_Y), dark_edge, 7.5, true)
		canvas.draw_line(Vector2(sx0, DECK_TOP_Y), Vector2(sx1, DECK_BOT_Y), rail_col, 4.5, true)
		canvas.draw_line(Vector2(sx0 - 1.0, DECK_TOP_Y), Vector2(sx1 - 1.0, DECK_BOT_Y), rail_hi, 1.3, true)
		for ry_i in range(10):
			var rf := float(ry_i) / 9.0
			var rpos := Vector2(lerpf(sx0, sx1, rf), lerpf(DECK_TOP_Y + 8.0, DECK_BOT_Y - 8.0, rf))
			canvas.draw_circle(rpos, 1.8, rail_hi)

	# 陆地行（0/2/4）右侧铆接搭接金属过渡唇边
	var land_ys: Array[float] = [250.0, 470.0, 654.0]
	for ly: float in land_ys:
		var xr := _walkway_x_range(ly)
		var lip_poly := PackedVector2Array([
			Vector2(xr.y - 1.0, ly - 24.0),
			Vector2(xr.y + 7.0, ly - 26.0),
			Vector2(xr.y + 7.0, ly + 22.0),
			Vector2(xr.y - 1.0, ly + 24.0),
		])
		canvas.draw_colored_polygon(lip_poly, rail_col)
		canvas.draw_polyline(PackedVector2Array([lip_poly[0], lip_poly[1], lip_poly[2], lip_poly[3]]), dark_edge, 1.8, true)


static func draw_filter_gates(canvas: CanvasItem, gate_state: Dictionary, phase: float, is_night: bool) -> void:
	if canvas == null:
		return
	var open_d: Dictionary = gate_state.get("open", {}) as Dictionary
	var dark_c := Color(0.16, 0.10, 0.08, 0.96)
	var steel_c := Color(0.42, 0.48, 0.58, 0.96) if is_night else Color(0.56, 0.62, 0.68, 0.96)
	var red_c := Color(0.76, 0.24, 0.20, 0.96) if is_night else Color(0.92, 0.32, 0.26, 0.96)
	var cream_c := Color(0.84, 0.80, 0.72, 0.96) if is_night else Color(0.98, 0.95, 0.86, 0.96)
	var foam_c := Color(0.76, 0.90, 1.0, 0.52) if is_night else Color(0.94, 1.0, 1.0, 0.66)
	var brass_c := Color(0.86, 0.70, 0.30, 0.98)

	for r: int in WATER_ROWS:
		var mid_b := WaterUnitVisualHelper.get_water_mid_y(r, BUMPER_X)
		var open_amt := float(open_d.get(r, 0.0))
		var top_pt := Vector2(BUMPER_X + 2.0, mid_b - 25.0)
		var bot_pt := Vector2(BUMPER_X - 2.0, mid_b + 25.0)

		# 穿流白沫（水流穿过格栅齿缝进入栈道下方暗渠）
		for k in range(4):
			var cyc := fmod(phase * 1.45 + float(k) * 0.26 + float(r) * 0.19, 1.0)
			var sy := mid_b - 18.0 + float(k) * 12.0
			var sx := lerpf(BUMPER_X + 12.0, BUMPER_X - 22.0, cyc)
			canvas.draw_line(Vector2(sx, sy), Vector2(sx - 11.0, sy + 2.2), Color(foam_c.r, foam_c.g, foam_c.b, foam_c.a * (1.0 - cyc * 0.55)), 2.5, true)

		if open_amt <= 0.03:
			# 闭合态：平直矮齿滤水篦 + 红白浮球拦绳
			for t_i in range(5):
				var f := (float(t_i) + 0.5) / 5.0
				var gp := top_pt.lerp(bot_pt, f)
				canvas.draw_line(gp, gp + Vector2(-8.0, 1.6), dark_c, 4.2, true)
				canvas.draw_line(gp, gp + Vector2(-8.0, 1.6), steel_c, 2.2, true)
			canvas.draw_line(top_pt + Vector2(-3.0, 2.0), bot_pt + Vector2(-3.0, -2.0), foam_c, 5.2, true)
			canvas.draw_line(top_pt, bot_pt, dark_c, 9.5, true)
			for s in range(4):
				var sa := top_pt.lerp(bot_pt, float(s) / 4.0)
				var sb := top_pt.lerp(bot_pt, float(s + 1) / 4.0)
				canvas.draw_line(sa, sb, red_c if (s % 2 == 0) else cream_c, 6.2, true)
		else:
			# 清洁船撞开态：双扇合页摆门向右弹开 + 溅水白弧
			var swing_x := open_amt * 34.0
			var tip_t := Vector2(BUMPER_X + swing_x, mid_b - 7.0)
			var tip_b := Vector2(BUMPER_X + swing_x, mid_b + 7.0)
			for leaf: Array in [[top_pt, tip_t, red_c], [bot_pt, tip_b, cream_c]]:
				var a: Vector2 = leaf[0] as Vector2
				var b: Vector2 = leaf[1] as Vector2
				var col: Color = leaf[2] as Color
				canvas.draw_line(a, b, dark_c, 8.5, true)
				canvas.draw_line(a, b, col, 5.2, true)
			canvas.draw_arc(Vector2(BUMPER_X + swing_x * 0.5, mid_b), 22.0 + open_amt * 12.0, -0.9, 0.9, 12, Color(foam_c.r, foam_c.g, foam_c.b, open_amt * 0.85), 3.0, true)

		# 上下螺栓合页桩
		for anchor_pt: Vector2 in [top_pt, bot_pt]:
			canvas.draw_circle(anchor_pt, 6.5, dark_c)
			canvas.draw_circle(anchor_pt, 4.4, steel_c)
			canvas.draw_circle(anchor_pt, 2.0, brass_c)


static func draw_anchor_markers(canvas: CanvasItem, grid: Node, phase: float, is_night: bool) -> void:
	if canvas == null or grid == null:
		return
	var ring_c := Color(0.28, 0.68, 0.88, 0.45) if is_night else Color(0.18, 0.58, 0.78, 0.50)
	var iron_c := Color(0.46, 0.54, 0.64, 0.96) if is_night else Color(0.32, 0.36, 0.44, 0.96)
	var out_c := Color(0.08, 0.10, 0.14, 0.95)
	var hi_c := Color(0.84, 0.92, 1.0, 0.82)
	for r: int in WATER_ROWS:
		for c in range(GridManager.COLS):
			var cell := grid.call("get_cell", r, c) as Node
			if cell == null:
				continue
			var main := cell.get("current_plant") as Node
			if not WaterSlideConveyorHelper.is_anchored_plant(main):
				continue
			var wx := RoofLayoutHelper.ROOF_START_X + (float(c) + 0.5) * RoofLayoutHelper.ROOF_CELL_W
			var wy := WaterUnitVisualHelper.get_water_mid_y(r, wx)
			var pulse := 1.0 + 0.08 * sin(phase * 3.0 + float(c))
			canvas.draw_set_transform(Vector2(wx, wy + 12.0), 0.0, Vector2(1.0, 0.46))
			canvas.draw_arc(Vector2.ZERO, 30.0 * pulse, 0.0, TAU, 20, ring_c, 2.8, true)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# 右下角小铁锚图标（清晰表达“吃水下锚筑坝”）
			var ap := Vector2(wx + 24.0, wy + 14.0)
			canvas.draw_line(ap + Vector2(0.0, -7.0), ap + Vector2(0.0, 7.0), out_c, 4.4, true)
			canvas.draw_line(ap + Vector2(-5.5, -2.5), ap + Vector2(5.5, -2.5), out_c, 4.0, true)
			canvas.draw_arc(ap + Vector2(0.0, 2.0), 6.2, 0.25, PI - 0.25, 10, out_c, 4.2, true)
			canvas.draw_line(ap + Vector2(0.0, -7.0), ap + Vector2(0.0, 7.0), iron_c, 2.2, true)
			canvas.draw_line(ap + Vector2(-5.5, -2.5), ap + Vector2(5.5, -2.5), iron_c, 1.9, true)
			canvas.draw_arc(ap + Vector2(0.0, 2.0), 6.2, 0.25, PI - 0.25, 10, iron_c, 2.1, true)
			canvas.draw_circle(ap + Vector2(0.0, -8.5), 3.2, out_c)
			canvas.draw_circle(ap + Vector2(0.0, -8.5), 1.8, hi_c)
