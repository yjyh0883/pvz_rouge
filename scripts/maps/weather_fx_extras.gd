extends RefCounted
class_name WeatherFxExtras

## 天气颗粒/冰雹/云层/雪花/热尘/闪电增强绘制辅助（纹理统一由 WeatherFxHelper 持有，禁止在 _draw 内无缓存 load()）


static func _pick_tex(cache: Dictionary, key: String) -> Texture2D:
	return cache.get(key, null) as Texture2D


static func ensure_pools(raindrops: Array[Dictionary], clouds: Array[Dictionary], cloud_texs: Array[Texture2D], snowflakes: Array[Dictionary], hailstones: Array[Dictionary], heat_motes: Array[Dictionary]) -> void:
	while raindrops.size() < 210:
		raindrops.append({"pos": Vector2(randf_range(-460.0, 1920.0), randf_range(-100.0, 860.0)), "spd": randf_range(640.0, 920.0), "frame": randi() % 7, "scale": randf_range(0.75, 1.24)})
	if clouds.size() < 9 and not cloud_texs.is_empty():
		clouds.clear()
		for ci in range(6):
			clouds.append({"tex": cloud_texs[ci % cloud_texs.size()], "pos": Vector2(-360.0 + float(ci) * 390.0 + randf_range(-40.0, 40.0), randf_range(-16.0, 38.0)), "spd": randf_range(14.0, 26.0), "scale": randf_range(0.84, 1.16), "upper": true})
		for ci in range(3):
			clouds.append({"tex": cloud_texs[(ci + 1) % cloud_texs.size()], "pos": Vector2(-180.0 + float(ci) * 720.0 + randf_range(-50.0, 50.0), randf_range(44.0, 72.0)), "spd": randf_range(22.0, 34.0), "scale": randf_range(0.62, 0.86), "upper": false})
	while snowflakes.size() < 190:
		var is_fg := (snowflakes.size() % 4 == 0)
		snowflakes.append({"pos": Vector2(randf_range(-460.0, 1920.0), randf_range(-100.0, 880.0)), "spd": randf_range(50.0, 96.0) if is_fg else randf_range(30.0, 62.0), "drift": randf_range(16.0, 34.0), "phase": randf_range(0.0, TAU), "frame": randi() % 3, "scale": randf_range(0.95, 1.48) if is_fg else randf_range(0.60, 1.05), "fg": is_fg})
	while hailstones.size() < 68:
		hailstones.append({"pos": Vector2(randf_range(-440.0, 1920.0), randf_range(-100.0, 860.0)), "spd": randf_range(660.0, 940.0), "size": randf_range(4.5, 8.2)})
	while heat_motes.size() < 64:
		heat_motes.append({"pos": Vector2(randf_range(-360.0, 1860.0), randf_range(40.0, 840.0)), "spd": randf_range(24.0, 48.0), "phase": randf_range(0.0, TAU), "r": randf_range(2.6, 5.0)})


static func draw_splashes(canvas: CanvasItem, splashes: Array[Dictionary], splash_texs: Array[Texture2D], circle_tex: Texture2D) -> void:
	for sp in splashes:
		var prog := clampf(float(sp["age"]) / maxf(0.01, float(sp["dur"])), 0.0, 0.999)
		var pos := sp["pos"] as Vector2
		if not splash_texs.is_empty():
			var stx := splash_texs[mini(splash_texs.size() - 1, int(prog * float(splash_texs.size())))]
			var ssz := stx.get_size() * 1.12
			canvas.draw_texture_rect(stx, Rect2(pos - ssz * 0.5, ssz), false, Color(0.88, 0.96, 1.0, (1.0 - prog) * 0.72))
		if circle_tex != null:
			var rsz := circle_tex.get_size() * (0.58 + prog * 1.15)
			canvas.draw_texture_rect(circle_tex, Rect2(pos - rsz * 0.5, rsz), false, Color(0.86, 0.96, 1.0, (1.0 - prog) * 0.48))


static func draw_rain(canvas: CanvasItem, raindrops: Array[Dictionary], rain_tex: Texture2D, primary: String, rain_w: float) -> void:
	var eff_rw := maxf(rain_w, 0.90 if primary == "thunderstorm" else rain_w)
	var max_drops := mini(raindrops.size(), int(round(190.0 * eff_rw)))
	var rain_a := clampf(0.92 * eff_rw, 0.0, 0.96)
	for i in range(max_drops):
		var drop := raindrops[i]; var dp := drop["pos"] as Vector2
		canvas.draw_line(dp + Vector2(10.0, -34.0), dp + Vector2(-4.0, 18.0), Color(0.82, 0.94, 1.0, rain_a * 0.36), 1.4)
	for i in range(max_drops):
		var drop := raindrops[i]; var sc := float(drop["scale"]) * 1.28; var fr := int(drop["frame"])
		canvas.draw_set_transform(drop["pos"] as Vector2, 0.28, Vector2(sc, sc))
		canvas.draw_texture_rect_region(rain_tex, Rect2(-7.0, -24.0, 14.0, 48.0), Rect2(float(fr * 14), 0.0, 14.0, 48.0), Color(0.90, 0.97, 1.0, rain_a))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_hailstones(canvas: CanvasItem, hailstones: Array[Dictionary], hail_w: float, tex_cache: Dictionary = {}) -> void:
	var htex := _pick_tex(tex_cache, "hailstone.png")
	for hs in hailstones:
		var hp := hs["pos"] as Vector2
		var sz := float(hs["size"])
		canvas.draw_line(hp, hp + Vector2(9.0, -28.0), Color(0.68, 0.90, 1.0, 0.46 * hail_w), 4.0)
		canvas.draw_line(hp, hp + Vector2(7.5, -24.0), Color(0.95, 0.99, 1.0, 0.82 * hail_w), 2.0)
		if htex != null:
			var side := maxf(16.0, sz * 3.8)
			canvas.draw_texture_rect(htex, Rect2(hp - Vector2(side * 0.5, side * 0.5), Vector2(side, side)), false, Color(1.0, 1.0, 1.0, 0.96 * hail_w))
		else:
			canvas.draw_circle(hp, sz * 1.15, Color(0.92, 0.98, 1.0, 0.94 * hail_w))


static func draw_hail_impacts(canvas: CanvasItem, hail_impacts: Array[Dictionary], tex_cache: Dictionary = {}) -> void:
	var itex := _pick_tex(tex_cache, "hail_impact.png")
	for hi in hail_impacts:
		var pr := clampf(float(hi["age"]) / maxf(0.01, float(hi["dur"])), 0.0, 1.0)
		var pos := hi["pos"] as Vector2
		canvas.draw_arc(pos, 10.0 + pr * 28.0, 0.0, TAU, 18, Color(0.86, 0.96, 1.0, (1.0 - pr) * 0.72), 2.4)
		if itex != null:
			var sc := lerpf(0.72, 1.38, pr)
			var sz := itex.get_size() * sc
			canvas.draw_texture_rect(itex, Rect2(pos - Vector2(sz.x * 0.5, sz.y * 0.78), sz), false, Color(1.0, 1.0, 1.0, (1.0 - pr) * 0.94))


static func draw_clouds(canvas: CanvasItem, clouds: Array[Dictionary], primary: String, cloud_w: float, tex_cache: Dictionary = {}, sheet_flash: float = 0.0) -> void:
	var c_storm := _pick_tex(tex_cache, "cloud_storm.png") if primary in ["thunderstorm", "hail", "rain"] else null
	var c_over := _pick_tex(tex_cache, "cloud_overcast.png") if primary in ["overcast", "rain", "snow", "blizzard"] else null
	for i in range(clouds.size()):
		var cl := clouds[i]
		var ctex: Texture2D = cl["tex"] as Texture2D
		var is_upper := bool(cl.get("upper", true))
		var col := Color(0.54, 0.60, 0.70, (0.58 if is_upper else 0.30) * cloud_w)
		if primary in ["thunderstorm", "hail"] and c_storm != null:
			ctex = c_storm
			var lit := 1.0 + sheet_flash * 0.45 if primary == "thunderstorm" else 1.0
			col = Color(minf(1.25, lit), minf(1.30, lit * 1.04), minf(1.40, lit * 1.12), (0.86 if is_upper else 0.42) * cloud_w)
		elif primary == "rain":
			if c_storm != null and (i % 2 == 0):
				ctex = c_storm
				col = Color(0.92, 0.96, 1.0, (0.82 if is_upper else 0.38) * cloud_w)
			elif c_over != null:
				ctex = c_over
				col = Color(0.82, 0.88, 0.96, (0.78 if is_upper else 0.36) * cloud_w)
		elif primary == "overcast" and c_over != null:
			if i % 3 != 2 or ctex == null:
				ctex = c_over
				col = Color(0.88, 0.92, 0.98, (0.76 if is_upper else 0.34) * cloud_w)
			else:
				col = Color(0.52, 0.58, 0.68, (0.56 if is_upper else 0.28) * cloud_w)
		elif c_over != null and (i % 2 == 0 or ctex == null):
			ctex = c_over
			col = Color(0.88, 0.94, 1.0, (0.64 if is_upper else 0.28) * cloud_w)
		if ctex == null:
			continue
		var csz := ctex.get_size() * float(cl["scale"])
		canvas.draw_texture_rect(ctex, Rect2((cl["pos"] as Vector2) - csz * 0.5, csz), false, col)


static func draw_heat_motes(canvas: CanvasItem, heat_motes: Array[Dictionary], heat_w: float) -> void:
	for hm in heat_motes:
		var pos := hm["pos"] as Vector2
		var r := float(hm["r"])
		canvas.draw_circle(pos, r * 2.25, Color(1.0, 0.58, 0.14, 0.28 * heat_w))
		canvas.draw_circle(pos, r * 0.95, Color(1.0, 0.92, 0.52, 0.72 * heat_w))


static func draw_snow_flakes(canvas: CanvasItem, snowflakes: Array[Dictionary], snow_tex: Texture2D, snow_w: float, blizzard_w: float) -> void:
	if snow_tex == null:
		return
	var max_snow := mini(snowflakes.size(), int(round(lerpf(105.0, float(snowflakes.size()), blizzard_w))))
	for i in range(max_snow):
		var sf := snowflakes[i]
		var pos := sf["pos"] as Vector2
		var sc := float(sf["scale"])
		var is_fg := bool(sf.get("fg", false))
		var side := (24.0 if is_fg else 18.0) * sc
		var ssz := Vector2(side, side)
		if is_fg:
			canvas.draw_circle(pos, side * 0.56, Color(0.88, 0.96, 1.0, 0.18 * snow_w))
		var a := (0.94 if is_fg else 0.78) * snow_w
		canvas.draw_texture_rect_region(snow_tex, Rect2(pos - ssz * 0.5, ssz), Rect2(float(int(sf["frame"]) * 20), 0.0, 20.0, 20.0), Color(0.96, 0.99, 1.0, a))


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
				canvas.draw_texture_rect(flash_tex, Rect2(end_pt - Vector2(76, 76), Vector2(152, 152)), false, Color(0.78, 0.94, 1.0, flash_alpha * 0.85))
