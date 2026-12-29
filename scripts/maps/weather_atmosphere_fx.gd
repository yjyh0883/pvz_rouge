extends RefCounted
class_name WeatherAtmosphereFx

## 全天候天空天幕、阳光光束、热浪折射纹、暴雪风线与草坪柔边云影绘制助手（零 Autoload 静态引用）


static func get_visible_world_rect(canvas: CanvasItem) -> Rect2:
	var fallback := Rect2(-320.0, -40.0, 1920.0, 860.0)
	if canvas == null or not canvas.is_inside_tree():
		return fallback
	var vp := canvas.get_viewport()
	if vp == null:
		return fallback
	var vrect := vp.get_visible_rect()
	if vrect.size.x <= 10.0 or vrect.size.y <= 10.0:
		return fallback
	var inv := canvas.get_canvas_transform().affine_inverse()
	var p0 := inv * vrect.position
	var p1 := inv * Vector2(vrect.end.x, vrect.position.y)
	var p2 := inv * Vector2(vrect.position.x, vrect.end.y)
	var p3 := inv * vrect.end
	var min_x := minf(minf(p0.x, p1.x), minf(p2.x, p3.x))
	var max_x := maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x))
	var min_y := minf(minf(p0.y, p1.y), minf(p2.y, p3.y))
	var max_y := maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y))
	return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)


static func draw_atmosphere(canvas: CanvasItem, primary: String, weights: Dictionary, phase: float, sheet_flash: float, _tex_cache: Dictionary = {}) -> void:
	var vr := get_visible_world_rect(canvas)
	var x0 := vr.position.x - 40.0
	var w := vr.size.x + 80.0
	var y0 := vr.position.y - 24.0
	var h := vr.size.y + 48.0
	var cloud_w := float(weights.get("cloud", 0.0))
	var rain_w := float(weights.get("rain", 0.0))
	var snow_w := float(weights.get("snow", 0.0))
	var bliz_w := float(weights.get("blizzard", 0.0))
	var hail_w := float(weights.get("hail", 0.0))
	var heat_w := float(weights.get("heat", 0.0))

	if primary == "overcast" and cloud_w > 0.02:
		_draw_top_band_gradient(canvas, x0, y0, w, 195.0, Color(0.18, 0.24, 0.34, 0.42 * cloud_w))
		_draw_wind_wisps(canvas, vr, phase, Color(0.84, 0.89, 0.96, 0.14 * cloud_w), 6, 36.0, 180.0)
	elif primary == "rain" and maxf(rain_w, cloud_w) > 0.02:
		var rw := maxf(rain_w, cloud_w)
		_draw_top_band_gradient(canvas, x0, y0, w, 210.0, Color(0.08, 0.14, 0.26, 0.52 * rw))
		_draw_edge_vignette(canvas, x0, y0, w, h, Color(0.10, 0.22, 0.40, 0.24 * rw))
	elif primary == "thunderstorm" and maxf(rain_w, cloud_w) > 0.02:
		var tw := maxf(rain_w, cloud_w)
		_draw_top_band_gradient(canvas, x0, y0, w, 215.0, Color(0.06, 0.07, 0.20, 0.60 * tw))
		_draw_edge_vignette(canvas, x0, y0, w, h, Color(0.06, 0.08, 0.22, 0.30 * tw))
		if sheet_flash > 0.02:
			_draw_sheet_flash(canvas, vr, sheet_flash)
	elif primary == "hail" and maxf(hail_w, cloud_w) > 0.02:
		var hw := maxf(hail_w, cloud_w)
		_draw_top_band_gradient(canvas, x0, y0, w, 205.0, Color(0.14, 0.24, 0.38, 0.48 * hw))
		_draw_edge_vignette(canvas, x0, y0, w, h, Color(0.56, 0.82, 0.98, 0.26 * hw))
	elif snow_w > 0.02 and (primary in ["snow", "blizzard"] or bliz_w > 0.05):
		var sw := clampf(lerpf(0.26, 0.46, bliz_w) * snow_w, 0.0, 0.55)
		_draw_top_band_gradient(canvas, x0, y0, w, 230.0, Color(0.76, 0.90, 1.0, sw))
		_draw_edge_vignette(canvas, x0, y0, w, h, Color(0.78, 0.92, 1.0, sw * 0.92))
		if bliz_w > 0.08:
			_draw_blizzard_streaks(canvas, vr, phase, bliz_w)
	elif heat_w > 0.02:
		_draw_heatwave_atmosphere(canvas, vr, phase, heat_w)


static func _draw_top_band_gradient(canvas: CanvasItem, x0: float, y0: float, w: float, depth: float, top_col: Color) -> void:
	var bands := 6
	var step_h := depth / float(bands)
	for i in range(bands):
		var t := float(i) / float(bands)
		var alpha := top_col.a * pow(1.0 - t, 1.35)
		if alpha > 0.008:
			canvas.draw_rect(Rect2(x0, y0 + float(i) * step_h, w, step_h + 1.5), Color(top_col.r, top_col.g, top_col.b, alpha))


static func _draw_edge_vignette(canvas: CanvasItem, x0: float, y0: float, w: float, h: float, col: Color) -> void:
	var steps := 4
	var side_w := minf(180.0, w * 0.14)
	var bot_h := minf(110.0, h * 0.16)
	for i in range(steps):
		var t := float(i) / float(steps)
		var a := col.a * (1.0 - t) * (1.0 - t)
		if a <= 0.008:
			continue
		var c := Color(col.r, col.g, col.b, a)
		var sw := side_w / float(steps)
		var bh := bot_h / float(steps)
		canvas.draw_rect(Rect2(x0 + float(i) * sw, y0, sw + 1.0, h), c)
		canvas.draw_rect(Rect2(x0 + w - float(i + 1) * sw, y0, sw + 1.0, h), c)
		canvas.draw_rect(Rect2(x0, y0 + h - float(i + 1) * bh, w, bh + 1.0), c)


static func _draw_wind_wisps(canvas: CanvasItem, vr: Rect2, phase: float, col: Color, count: int, speed: float, band_h: float) -> void:
	var span := vr.size.x + 420.0
	for i in range(count):
		var seed_f := float(i) * 1.73
		var px := vr.position.x + vr.size.x + 210.0 - fposmod(phase * speed + float(i) * 310.0, span)
		var py := vr.position.y + 32.0 + fposmod(float(i) * 43.0, band_h) + sin(phase * 0.8 + seed_f) * 8.0
		var half_l := 95.0 + float((i * 37) % 85)
		canvas.draw_line(Vector2(px - half_l, py), Vector2(px + half_l, py + 4.0), Color(col.r, col.g, col.b, col.a * 0.55), 14.0)
		canvas.draw_line(Vector2(px - half_l * 0.65, py), Vector2(px + half_l * 0.65, py + 2.0), col, 5.0)


static func _draw_sheet_flash(canvas: CanvasItem, vr: Rect2, sheet_flash: float) -> void:
	var cx := lerpf(vr.position.x + vr.size.x * 0.22, vr.position.x + vr.size.x * 0.78, 0.5 + 0.5 * sin(sheet_flash * 19.0))
	var cy := vr.position.y + 72.0
	var rx := 340.0
	var ry := 115.0
	for k in range(3):
		var sc := 1.0 - float(k) * 0.28
		var a := sheet_flash * (0.14 + float(k) * 0.08)
		canvas.draw_set_transform(Vector2(cx, cy), 0.0, Vector2(sc, sc * (ry / rx)))
		canvas.draw_circle(Vector2.ZERO, rx, Color(0.76, 0.90, 1.0, a))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_blizzard_streaks(canvas: CanvasItem, vr: Rect2, phase: float, bliz_w: float) -> void:
	var span_x := vr.size.x + 360.0
	var span_y := vr.size.y + 120.0
	for i in range(28):
		var spd := 520.0 + float((i * 67) % 340)
		var sx := vr.position.x + vr.size.x + 180.0 - fposmod(phase * spd + float(i) * 193.0, span_x)
		var sy := vr.position.y - 30.0 + fposmod(phase * 140.0 + float(i) * 97.0, span_y)
		var ln := 58.0 + float((i * 29) % 72)
		var a := (0.20 + float(i % 4) * 0.08) * bliz_w
		canvas.draw_line(Vector2(sx, sy), Vector2(sx + ln, sy - ln * 0.24), Color(0.92, 0.98, 1.0, a), 1.8 if (i % 3 == 0) else 1.2)


static func _draw_heatwave_atmosphere(canvas: CanvasItem, vr: Rect2, phase: float, heat_w: float) -> void:
	var x0 := vr.position.x - 40.0
	var w := vr.size.x + 80.0
	var y0 := vr.position.y - 24.0
	var h := vr.size.y + 48.0
	_draw_top_band_gradient(canvas, x0, y0, w, 200.0, Color(1.0, 0.64, 0.14, 0.25 * heat_w))
	_draw_bottom_band_gradient(canvas, x0, y0 + h - 150.0, w, 150.0, Color(1.0, 0.44, 0.08, 0.22 * heat_w))
	# 5 sunbeams slanting from top-right across the lawn
	for i in range(5):
		var base_x := vr.position.x + vr.size.x * (0.18 + float(i) * 0.19) + sin(phase * 0.55 + float(i) * 1.4) * 26.0
		var beam_w := 88.0 + float((i * 23) % 44)
		var pulse := 0.5 + 0.5 * sin(phase * 1.15 + float(i) * 1.7)
		var a_top := lerpf(0.13, 0.21, pulse) * heat_w
		var c_top := Color(1.0, 0.88, 0.40, a_top)
		var c_bot := Color(1.0, 0.68, 0.20, 0.015 * heat_w)
		var pts := PackedVector2Array([
			Vector2(base_x + 190.0, y0),
			Vector2(base_x + 190.0 + beam_w, y0),
			Vector2(base_x - 160.0 + beam_w * 1.65, y0 + h),
			Vector2(base_x - 160.0, y0 + h),
		])
		var cols := PackedColorArray([c_top, c_top, c_bot, c_bot])
		canvas.draw_polygon(pts, cols)
	# 14 gentle wavy rising heat-shimmer lines
	for i in range(14):
		var sx := vr.position.x + fposmod(float(i) * 147.0 + 60.0, maxf(200.0, vr.size.x - 40.0))
		var sy := vr.position.y + vr.size.y - fposmod(phase * (34.0 + float(i % 4) * 9.0) + float(i) * 89.0, maxf(240.0, vr.size.y * 0.86))
		var segs := PackedVector2Array()
		for k in range(6):
			var t := float(k) / 5.0
			segs.append(Vector2(sx + t * 92.0, sy + sin(phase * 3.8 + float(i) * 1.3 + t * 5.2) * 5.5))
		canvas.draw_polyline(segs, Color(1.0, 0.90, 0.56, 0.16 * heat_w), 2.0)


static func _draw_bottom_band_gradient(canvas: CanvasItem, x0: float, y_top: float, w: float, depth: float, bot_col: Color) -> void:
	var bands := 5
	var step_h := depth / float(bands)
	for i in range(bands):
		var t := float(i + 1) / float(bands)
		var alpha := bot_col.a * pow(t, 1.45)
		if alpha > 0.008:
			canvas.draw_rect(Rect2(x0, y_top + float(i) * step_h, w, step_h + 1.5), Color(bot_col.r, bot_col.g, bot_col.b, alpha))


static func draw_ground_atmosphere(canvas: CanvasItem, primary: String, cloud_w: float, phase: float, warm_cells: Array[Vector2], scorch_cells: Array[Vector2]) -> void:
	if cloud_w > 0.05 and primary in ["overcast", "rain", "thunderstorm", "hail"]:
		var base_a := 0.22 if primary == "overcast" else 0.16
		var span := 2400.0
		for i in range(4):
			var spd := 22.0 + float(i % 2) * 8.0
			var cx := 1820.0 - fposmod(phase * spd + float(i) * 580.0, span)
			var cy := 210.0 + float(i) * 140.0 + sin(phase * 0.35 + float(i)) * 18.0
			var rx := 280.0 + float((i * 47) % 90)
			var ry := 96.0 + float((i * 19) % 28)
			var steps := 8
			for ring in range(steps):
				var t := float(ring) / float(steps)
				var sc := 1.0 - t * 0.72
				var ring_a := (base_a * cloud_w) * 0.19
				canvas.draw_set_transform(Vector2(cx, cy), -0.12, Vector2(sc, sc * (ry / rx)))
				canvas.draw_circle(Vector2.ZERO, rx, Color(0.05, 0.09, 0.16, ring_a))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if primary == "heatwave":
		# Soft full-lawn shimmer instead of per-cell circular outlines
		for i in range(4):
			var pulse := 0.5 + 0.5 * sin(phase * 1.9 + float(i) * 1.6)
			var hx := 310.0 + float(i) * 240.0 + sin(phase * 0.6 + float(i)) * 28.0
			var hy := 290.0 + float(i % 2) * 170.0
			canvas.draw_set_transform(Vector2(hx, hy), 0.0, Vector2(1.0, 0.42))
			for r_i in range(4):
				var sc := 1.0 - float(r_i) * 0.22
				canvas.draw_circle(Vector2.ZERO, 175.0 * sc, Color(1.0, 0.52, 0.10, lerpf(0.025, 0.055, pulse)))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		for sc_pos in scorch_cells:
			var pulse := 0.5 + 0.5 * sin(phase * 3.2 + sc_pos.x * 0.04 + sc_pos.y * 0.03)
			canvas.draw_circle(sc_pos + Vector2(0.0, 12.0), 40.0, Color(1.0, 0.42, 0.10, lerpf(0.04, 0.09, pulse)))

	if primary in ["snow", "blizzard", "hail"]:
		for w_pos in warm_cells:
			var wpulse := 0.5 + 0.5 * sin(phase * 2.4 + w_pos.x * 0.03)
			for r_i in range(3):
				var sc := 1.0 - float(r_i) * 0.28
				canvas.draw_circle(w_pos + Vector2(0.0, 10.0), 46.0 * sc, Color(1.0, 0.72, 0.24, lerpf(0.035, 0.075, wpulse)))
