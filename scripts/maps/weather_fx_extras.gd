extends RefCounted
class_name WeatherFxExtras

## 天气颗粒/冰雹/云层/闪电增强绘制辅助（纹理统一由 WeatherFxHelper 持有，禁止在 _draw 内无缓存 load()）


static func _pick_tex(cache: Dictionary, key: String) -> Texture2D:
	return cache.get(key, null) as Texture2D


static func draw_hailstones(canvas: CanvasItem, hailstones: Array[Dictionary], hail_w: float, tex_cache: Dictionary = {}) -> void:
	var htex := _pick_tex(tex_cache, "hailstone.png")
	for hs in hailstones:
		var hp := hs["pos"] as Vector2
		var sz := float(hs["size"])
		canvas.draw_line(hp, hp + Vector2(6.0, -18.0), Color(0.75, 0.92, 1.0, 0.55 * hail_w), 2.2)
		if htex != null:
			var side := maxf(12.0, sz * 3.4)
			canvas.draw_texture_rect(htex, Rect2(hp - Vector2(side * 0.5, side * 0.5), Vector2(side, side)), false, Color(1.0, 1.0, 1.0, 0.92 * hail_w))
		else:
			canvas.draw_circle(hp, sz, Color(0.90, 0.97, 1.0, 0.90 * hail_w))


static func draw_hail_impacts(canvas: CanvasItem, hail_impacts: Array[Dictionary], tex_cache: Dictionary = {}) -> void:
	var itex := _pick_tex(tex_cache, "hail_impact.png")
	for hi in hail_impacts:
		var pr := clampf(float(hi["age"]) / maxf(0.01, float(hi["dur"])), 0.0, 1.0)
		var pos := hi["pos"] as Vector2
		if itex != null:
			var sc := lerpf(0.55, 1.15, pr)
			var sz := itex.get_size() * sc
			canvas.draw_texture_rect(itex, Rect2(pos - Vector2(sz.x * 0.5, sz.y * 0.78), sz), false, Color(1.0, 1.0, 1.0, (1.0 - pr) * 0.88))
		else:
			canvas.draw_arc(pos, 10.0 + pr * 24.0, 0.0, TAU, 18, Color(0.82, 0.96, 1.0, (1.0 - pr) * 0.78), 2.2)


static func draw_clouds(canvas: CanvasItem, clouds: Array[Dictionary], primary: String, cloud_w: float, tex_cache: Dictionary = {}) -> void:
	var c_storm := _pick_tex(tex_cache, "cloud_storm.png") if primary in ["thunderstorm", "hail"] else null
	var c_over := _pick_tex(tex_cache, "cloud_overcast.png") if primary in ["overcast", "rain"] else null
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


static func draw_lightning_bolts(canvas: CanvasItem, bolt_segments: Array, flash_alpha: float, flash_tex: Texture2D, tex_cache: Dictionary = {}) -> void:
	var bolt_tex := _pick_tex(tex_cache, "lightning_bolt.png")
	if bolt_tex != null and not bolt_segments.is_empty():
		var main_pts: Array = bolt_segments[0]
		if main_pts.size() >= 2:
			var p0 := main_pts[0] as Vector2
			var p1 := main_pts[main_pts.size() - 1] as Vector2
			var diff := p1 - p0
			var dist := maxf(80.0, diff.length())
			var mid := (p0 + p1) * 0.5
			var ang := diff.angle() - PI * 0.5
			var bw := 112.0
			canvas.draw_set_transform(mid, ang, Vector2.ONE)
			canvas.draw_texture_rect(bolt_tex, Rect2(-bw * 0.5, -dist * 0.5, bw, dist), false, Color(0.82, 0.94, 1.0, clampf(flash_alpha * 1.1, 0.0, 0.95)))
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if flash_tex != null:
		for seg in bolt_segments:
			var arr: Array = seg
			if not arr.is_empty():
				var end_pt := arr[arr.size() - 1] as Vector2
				canvas.draw_texture_rect(flash_tex, Rect2(end_pt - Vector2(68, 68), Vector2(136, 136)), false, Color(0.75, 0.92, 1.0, flash_alpha * 0.78))
