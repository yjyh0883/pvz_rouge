extends RefCounted
class_name WeatherFxExtras

## 天气颗粒/冰爆/云层增强绘制辅助（零 Autoload、零静态纹理缓存防泄漏）

const FX_DIR := "res://assets/weather/"


static func get_tex(fname: String) -> Texture2D:
	var p := FX_DIR + fname
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


static func draw_hailstones(canvas: CanvasItem, hailstones: Array[Dictionary], hail_w: float) -> void:
	var htex := get_tex("hailstone.png")
	for hs in hailstones:
		var hp := hs["pos"] as Vector2
		var sz := float(hs["size"])
		canvas.draw_line(hp, hp + Vector2(6.0, -18.0), Color(0.75, 0.92, 1.0, 0.55 * hail_w), 2.2)
		if htex != null:
			var side := maxf(12.0, sz * 3.4)
			canvas.draw_texture_rect(htex, Rect2(hp - Vector2(side * 0.5, side * 0.5), Vector2(side, side)), false, Color(1.0, 1.0, 1.0, 0.92 * hail_w))
		else:
			canvas.draw_circle(hp, sz, Color(0.90, 0.97, 1.0, 0.90 * hail_w))


static func draw_hail_impacts(canvas: CanvasItem, hail_impacts: Array[Dictionary]) -> void:
	var itex := get_tex("hail_impact.png")
	for hi in hail_impacts:
		var pr := clampf(float(hi["age"]) / maxf(0.01, float(hi["dur"])), 0.0, 1.0)
		var pos := hi["pos"] as Vector2
		if itex != null:
			var sc := lerpf(0.55, 1.15, pr)
			var sz := itex.get_size() * sc
			canvas.draw_texture_rect(itex, Rect2(pos - Vector2(sz.x * 0.5, sz.y * 0.78), sz), false, Color(1.0, 1.0, 1.0, (1.0 - pr) * 0.88))
		else:
			canvas.draw_arc(pos, 10.0 + pr * 24.0, 0.0, TAU, 18, Color(0.82, 0.96, 1.0, (1.0 - pr) * 0.78), 2.2)


static func draw_clouds(canvas: CanvasItem, clouds: Array[Dictionary], primary: String, cloud_w: float) -> void:
	var c_storm := get_tex("cloud_storm.png") if primary in ["thunderstorm", "hail"] else null
	var c_over := get_tex("cloud_overcast.png") if primary in ["overcast", "rain"] else null
	for i in range(clouds.size()):
		var cl := clouds[i]
		var ctex: Texture2D = cl["tex"] as Texture2D
		var col := Color(0.32, 0.40, 0.52, 0.34 * cloud_w)
		if c_storm != null:
			ctex = c_storm
			col = Color(1.0, 1.0, 1.0, 0.52 * cloud_w)
		elif c_over != null and (i % 2 == 0 or ctex == null):
			ctex = c_over
			col = Color(1.0, 1.0, 1.0, 0.52 * cloud_w)
		if ctex == null:
			continue
		var csz := ctex.get_size() * float(cl["scale"])
		canvas.draw_texture_rect(ctex, Rect2((cl["pos"] as Vector2) - csz * 0.5, csz), false, col)
