extends RefCounted
class_name WeatherFxHelper

## 原生 PvZ 天气贴图与地面生态层视觉助手（暴雨雨丝/水花/水洼、冰雹、酷暑热浪、雪暴、阵风、闪电，严守 <=295 行无 Autoload）

const FX_DIR := "res://assets/weather/"

var _textures_loaded: bool = false
var _rain_tex: Texture2D = null
var _splash_texs: Array[Texture2D] = []
var _circle_tex: Texture2D = null
var _leaf_tex: Texture2D = null
var _grass_tex: Texture2D = null
var _cloud_texs: Array[Texture2D] = []
var _light_glow_tex: Texture2D = null
var _flash_tex: Texture2D = null
var _snow_tex: Texture2D = null

var raindrops: Array[Dictionary] = []
var splashes: Array[Dictionary] = []
var gust_debris: Array[Dictionary] = []
var clouds: Array[Dictionary] = []
var snowflakes: Array[Dictionary] = []
var hailstones: Array[Dictionary] = []
var hail_impacts: Array[Dictionary] = []
var heat_motes: Array[Dictionary] = []

var rain_w: float = 0.0
var snow_w: float = 0.0
var blizzard_w: float = 0.0
var hail_w: float = 0.0
var heat_w: float = 0.0
var cloud_w: float = 0.0

var gust_cycle_timer: float = 6.5
var gust_active_timer: float = 0.0
var _splash_timer: float = 0.0
var _ground_node: _GroundEcoLayer = null


class _GroundEcoLayer extends Node2D:
	var puddle_items: Array[Dictionary] = []
	var warm_cells: Array[Vector2] = []
	var scorch_cells: Array[Vector2] = []
	var phase: float = 0.0

	func _draw() -> void:
		for wc in warm_cells:
			var pulse := 0.85 + 0.15 * sin(phase * 2.2 + wc.x * 0.01)
			draw_rect(Rect2(wc - Vector2(46.0, 52.0), Vector2(92.0, 104.0)), Color(1.0, 0.56, 0.16, 0.12 * pulse))
			draw_rect(Rect2(wc - Vector2(46.0, 52.0), Vector2(92.0, 104.0)), Color(1.0, 0.68, 0.25, 0.28 * pulse), false, 1.5)
		for sc in scorch_cells:
			draw_rect(Rect2(sc - Vector2(44.0, 50.0), Vector2(88.0, 100.0)), Color(1.0, 0.32, 0.10, 0.14))
		for item in puddle_items:
			var tx: Texture2D = item.get("tex") as Texture2D
			if tx == null:
				continue
			var pos: Vector2 = item.get("pos", Vector2.ZERO) as Vector2
			var sz: Vector2 = item.get("size", Vector2(96, 52)) as Vector2
			var col: Color = item.get("col", Color(0.85, 0.95, 1.0, 0.46)) as Color
			draw_texture_rect(tx, Rect2(pos - sz * 0.5, sz), false, col)
			if int(item.get("level", 1)) >= 2:
				var ring_r := 18.0 + 4.0 * sin(phase * 3.0 + pos.x * 0.05)
				draw_arc(pos, ring_r, 0.0, TAU, 16, Color(0.72, 0.92, 1.0, 0.34), 1.5)


func _ensure_textures() -> void:
	if _textures_loaded:
		return
	_textures_loaded = true
	_rain_tex = _load_tex("rain_sheet.png")
	for i in range(1, 5):
		var sp := _load_tex("rain_splash_%d.png" % i)
		if sp != null:
			_splash_texs.append(sp)
	_circle_tex = _load_tex("rain_circle.png")
	_leaf_tex = _load_tex("wind_leaf_sheet.png")
	_grass_tex = _load_tex("fly_grass_sheet.png")
	for i in range(1, 4):
		var cl := _load_tex("cloud_%d.png" % i)
		if cl != null:
			_cloud_texs.append(cl)
	_light_glow_tex = _load_tex("light_glow.png")
	_flash_tex = _load_tex("lightning_flash.png")
	_snow_tex = _load_tex("snowflakes.png")


func _load_tex(fname: String) -> Texture2D:
	var p := FX_DIR + fname
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func configure(primary: String, _intensity: float, is_frost_theme: bool, grid_node: Node, instant: bool = true) -> void:
	_ensure_textures()
	if _ground_node == null and grid_node != null:
		_ground_node = _GroundEcoLayer.new()
		_ground_node.z_index = 0
		grid_node.add_child(_ground_node)
	_ensure_pools(is_frost_theme)
	if instant:
		rain_w = 1.0 if primary == "rain" else (0.55 if primary == "thunderstorm" else 0.0)
		snow_w = 1.0 if (primary in ["snow", "blizzard"] or is_frost_theme) else 0.0
		blizzard_w = 1.0 if primary == "blizzard" else 0.0
		hail_w = 1.0 if primary == "hail" else 0.0
		heat_w = 1.0 if primary == "heatwave" else 0.0
		cloud_w = 1.0 if primary in ["overcast", "rain", "thunderstorm", "snow", "blizzard", "hail"] else 0.0
		gust_cycle_timer = 6.5; gust_active_timer = 0.0; _splash_timer = 0.0
		splashes.clear(); gust_debris.clear(); hail_impacts.clear()


func _ensure_pools(is_frost_theme: bool) -> void:
	if raindrops.is_empty():
		for _i in range(110):
			raindrops.append({"pos": Vector2(randf_range(0.0, 1360.0), randf_range(0.0, 720.0)), "spd": randf_range(580.0, 820.0), "frame": randi() % 7, "scale": randf_range(0.65, 1.08)})
	if clouds.is_empty() and not _cloud_texs.is_empty():
		for ci in range(4):
			clouds.append({"tex": _cloud_texs[ci % _cloud_texs.size()], "pos": Vector2(180.0 + float(ci) * 320.0 + randf_range(-40.0, 40.0), randf_range(22.0, 78.0)), "spd": randf_range(12.0, 22.0), "scale": randf_range(0.75, 1.05)})
	if snowflakes.is_empty() or (is_frost_theme and snowflakes.size() < 24):
		while snowflakes.size() < 78:
			snowflakes.append({"pos": Vector2(randf_range(0.0, 1380.0), randf_range(0.0, 720.0)), "spd": randf_range(34.0, 64.0), "drift": randf_range(14.0, 28.0), "phase": randf_range(0.0, TAU), "frame": randi() % 3, "scale": randf_range(0.68, 1.25)})
	if hailstones.is_empty():
		for _h in range(28):
			hailstones.append({"pos": Vector2(randf_range(80.0, 1360.0), randf_range(0.0, 720.0)), "spd": randf_range(640.0, 880.0), "size": randf_range(4.0, 7.5)})
	if heat_motes.is_empty():
		for _m in range(26):
			heat_motes.append({"pos": Vector2(randf_range(140.0, 1120.0), randf_range(110.0, 680.0)), "spd": randf_range(22.0, 42.0), "phase": randf_range(0.0, TAU), "r": randf_range(2.2, 4.4)})


func trigger_gust_burst() -> void:
	gust_active_timer = 2.6
	for _i in range(12):
		var use_leaf := randf() < 0.55
		gust_debris.append({"pos": Vector2(randf_range(860.0, 1360.0), randf_range(115.0, 650.0)), "vx": randf_range(560.0, 820.0), "vy": randf_range(-40.0, 55.0), "rot": randf_range(0.0, TAU), "spin": randf_range(-7.5, 7.5), "frame": randi() % 8, "is_leaf": use_leaf, "scale": randf_range(0.48, 0.72) if use_leaf else randf_range(0.80, 1.15)})


func spawn_hail_impact(world_pos: Vector2) -> void:
	hail_impacts.append({"pos": world_pos, "age": 0.0, "dur": 0.36})


func update_ground_snapshot(snap: Dictionary, delta: float) -> void:
	if _ground_node == null or not is_instance_valid(_ground_node):
		return
	_ground_node.phase += delta
	_ground_node.puddle_items = (snap.get("puddles", []) as Array).duplicate()
	_ground_node.warm_cells = (snap.get("warm_cells", []) as Array).duplicate()
	_ground_node.scorch_cells = (snap.get("scorch_cells", []) as Array).duplicate()
	_ground_node.queue_redraw()


func _setup_rain_and_snow(delta: float, primary: String, intensity: float, is_frost_theme: bool) -> void:
	var rate := delta / 4.2
	rain_w = move_toward(rain_w, 1.0 if primary == "rain" else (0.55 if primary == "thunderstorm" else 0.0), rate)
	snow_w = move_toward(snow_w, 1.0 if (primary in ["snow", "blizzard"] or is_frost_theme) else 0.0, rate)
	blizzard_w = move_toward(blizzard_w, 1.0 if primary == "blizzard" else 0.0, rate)
	hail_w = move_toward(hail_w, 1.0 if primary == "hail" else 0.0, rate)
	heat_w = move_toward(heat_w, 1.0 if primary == "heatwave" else 0.0, rate)
	cloud_w = move_toward(cloud_w, 1.0 if primary in ["overcast", "rain", "thunderstorm", "snow", "blizzard", "hail"] else 0.0, rate)

func tick(delta: float, primary: String, intensity: float, is_frost_theme: bool) -> void:
	_setup_rain_and_snow(delta, primary, intensity, is_frost_theme)

	if rain_w > 0.02:
		for drop in raindrops:
			var p := (drop["pos"] as Vector2) + Vector2(-190.0 * delta, float(drop["spd"]) * delta)
			if p.y > 740.0 or p.x < -60.0:
				p = Vector2(randf_range(80.0, 1440.0), randf_range(-80.0, -10.0))
			drop["pos"] = p
	if cloud_w > 0.02:
		for cl in clouds:
			var cp := cl["pos"] as Vector2
			cp.x -= float(cl["spd"]) * delta
			if cp.x < -220.0:
				cp.x = 1480.0
			cl["pos"] = cp
	if snow_w > 0.02:
		var wind_vx := lerpf(0.0, -240.0, blizzard_w)
		var fall_mult := lerpf(1.0, 2.3, blizzard_w)
		for sf in snowflakes:
			var ph := float(sf["phase"]) + delta * 1.8
			sf["phase"] = ph
			var sp := (sf["pos"] as Vector2) + Vector2((wind_vx + sin(ph) * float(sf["drift"])) * delta, float(sf["spd"]) * fall_mult * delta)
			if sp.y > 735.0 or sp.x < -40.0:
				sp = Vector2(randf_range(0.0, 1380.0), -18.0)
			sf["pos"] = sp
	if hail_w > 0.02:
		for hs in hailstones:
			var hp := (hs["pos"] as Vector2) + Vector2(-240.0 * delta, float(hs["spd"]) * delta)
			if hp.y > 735.0 or hp.x < -40.0:
				hp = Vector2(randf_range(120.0, 1420.0), randf_range(-90.0, -10.0))
			hs["pos"] = hp
	if heat_w > 0.02:
		for hm in heat_motes:
			var mp := (hm["pos"] as Vector2) + Vector2(sin(float(hm["phase"]) + delta) * 10.0 * delta, -float(hm["spd"]) * delta)
			hm["phase"] = float(hm["phase"]) + delta * 2.4
			if mp.y < 88.0:
				mp = Vector2(randf_range(140.0, 1120.0), randf_range(640.0, 690.0))
			hm["pos"] = mp

	_tick_gust_and_splashes(delta, primary, intensity)


func _tick_gust_and_splashes(delta: float, primary: String, intensity: float) -> void:
	if primary in ["rain", "blizzard"]:
		gust_cycle_timer -= delta
		if gust_cycle_timer <= 0.0:
			gust_cycle_timer = 7.5 if primary == "blizzard" else 8.8
			trigger_gust_burst()
	if gust_active_timer > 0.0:
		gust_active_timer -= delta
		for g in gust_debris:
			g["pos"] = (g["pos"] as Vector2) + Vector2(-float(g["vx"]) * delta, float(g["vy"]) * delta)
			g["rot"] = float(g["rot"]) + float(g["spin"]) * delta
	else:
		gust_debris.clear()

	if rain_w > 0.35:
		_splash_timer -= delta
		if _splash_timer <= 0.0:
			_splash_timer = 0.08 / maxf(0.5, rain_w * intensity)
			splashes.append({"pos": Vector2(randf_range(160.0, 1060.0), randf_range(130.0, 665.0)), "age": 0.0, "dur": 0.28})
	for i in range(splashes.size() - 1, -1, -1):
		splashes[i]["age"] = float(splashes[i]["age"]) + delta
		if float(splashes[i]["age"]) >= float(splashes[i]["dur"]):
			splashes.remove_at(i)
	for i in range(hail_impacts.size() - 1, -1, -1):
		hail_impacts[i]["age"] = float(hail_impacts[i]["age"]) + delta
		if float(hail_impacts[i]["age"]) >= float(hail_impacts[i]["dur"]):
			hail_impacts.remove_at(i)


func is_gust_active() -> bool:
	return gust_active_timer > 0.0


func draw_weather(canvas: CanvasItem, primary: String, flash_alpha: float, bolt_segments: Array, light_points: Array[Vector3]) -> void:
	for sp in splashes:
		var prog := clampf(float(sp["age"]) / maxf(0.01, float(sp["dur"])), 0.0, 0.999)
		var pos := sp["pos"] as Vector2
		if not _splash_texs.is_empty():
			var stx := _splash_texs[mini(_splash_texs.size() - 1, int(prog * float(_splash_texs.size())))]
			var ssz := stx.get_size() * 0.90
			canvas.draw_texture_rect(stx, Rect2(pos - ssz * 0.5, ssz), false, Color(0.85, 0.95, 1.0, (1.0 - prog) * 0.68))
		if _circle_tex != null:
			var rsz := _circle_tex.get_size() * (0.45 + prog * 0.85)
			canvas.draw_texture_rect(_circle_tex, Rect2(pos - rsz * 0.5, rsz), false, Color(0.82, 0.94, 1.0, (1.0 - prog) * 0.46))

	if rain_w > 0.02 and _rain_tex != null:
		var max_drops := mini(raindrops.size(), int(round(108.0 * rain_w)))
		for i in range(max_drops):
			var drop := raindrops[i]
			var sc := float(drop["scale"])
			var fr := int(drop["frame"])
			canvas.draw_set_transform(drop["pos"] as Vector2, 0.28, Vector2(sc, sc))
			canvas.draw_texture_rect_region(_rain_tex, Rect2(-7.0, -24.0, 14.0, 48.0), Rect2(float(fr * 14), 0.0, 14.0, 48.0), Color(0.86, 0.94, 1.0, 0.66 * rain_w))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if hail_w > 0.02:
		for hs in hailstones:
			var hp := hs["pos"] as Vector2
			var sz := float(hs["size"])
			canvas.draw_line(hp, hp + Vector2(6.0, -18.0), Color(0.75, 0.92, 1.0, 0.55 * hail_w), 2.2)
			canvas.draw_circle(hp, sz, Color(0.90, 0.97, 1.0, 0.90 * hail_w))
	for hi in hail_impacts:
		var pr := clampf(float(hi["age"]) / float(hi["dur"]), 0.0, 1.0)
		canvas.draw_arc(hi["pos"] as Vector2, 10.0 + pr * 24.0, 0.0, TAU, 18, Color(0.82, 0.96, 1.0, (1.0 - pr) * 0.78), 2.2)
	if heat_w > 0.02:
		for hm in heat_motes: canvas.draw_circle(hm["pos"] as Vector2, float(hm["r"]), Color(1.0, 0.78, 0.28, 0.36 * heat_w))
	for g in gust_debris:
		var use_leaf := bool(g["is_leaf"]); var gtex := _leaf_tex if use_leaf else _grass_tex
		if gtex == null: continue
		var fw := 64.0 if use_leaf else 24.0; var fh := 60.0 if use_leaf else 44.0; var gsc := float(g["scale"])
		canvas.draw_set_transform(g["pos"] as Vector2, float(g["rot"]), Vector2(gsc, gsc))
		canvas.draw_texture_rect_region(gtex, Rect2(-fw * 0.5, -fh * 0.5, fw, fh), Rect2(float(int(g["frame"])) * fw, 0.0, fw, fh), Color(1.0, 1.0, 1.0, 0.85))
	if not gust_debris.is_empty(): canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if cloud_w > 0.02:
		for cl in clouds:
			var ctex := cl["tex"] as Texture2D; var csz := ctex.get_size() * float(cl["scale"])
			canvas.draw_texture_rect(ctex, Rect2((cl["pos"] as Vector2) - csz * 0.5, csz), false, Color(0.32, 0.40, 0.52, 0.34 * cloud_w))
	if _light_glow_tex != null and primary in ["thunderstorm", "overcast"]:
		for lp in light_points:
			var rad := lp.z * 1.15
			canvas.draw_texture_rect(_light_glow_tex, Rect2(lp.x - rad, lp.y - rad, rad * 2.0, rad * 2.0), false, Color(1.0, 0.90, 0.65, 0.16))
	if snow_w > 0.02 and _snow_tex != null:
		var max_snow := mini(snowflakes.size(), int(round(lerpf(24.0, 78.0, blizzard_w))))
		for i in range(max_snow):
			var sf := snowflakes[i]; var ssz := Vector2(20.0, 20.0) * float(sf["scale"])
			canvas.draw_texture_rect_region(_snow_tex, Rect2((sf["pos"] as Vector2) - ssz * 0.5, ssz), Rect2(float(int(sf["frame"]) * 20), 0.0, 20.0, 20.0), Color(0.92, 0.98, 1.0, 0.72 * snow_w))
	if bolt_segments.size() > 0 and flash_alpha > 0.05 and _flash_tex != null:
		for seg in bolt_segments:
			var arr: Array = seg
			if not arr.is_empty(): canvas.draw_texture_rect(_flash_tex, Rect2((arr[0] as Vector2) - Vector2(64, 64), Vector2(128, 128)), false, Color(0.75, 0.92, 1.0, flash_alpha * 0.72))


func cleanup() -> void:
	if _ground_node != null and is_instance_valid(_ground_node):
		_ground_node.queue_free()
	_ground_node = null
