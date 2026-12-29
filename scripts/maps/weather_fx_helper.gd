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
var _extra_texs: Dictionary = {}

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
var _hail_vis_timer: float = 0.4
var _fx_phase: float = 0.0
var _sheet_flash_timer: float = 2.2
var _sheet_flash_alpha: float = 0.0
var _ground_node: _GroundEcoLayer = null


class _GroundEcoLayer extends Node2D:
	var puddle_items: Array[Dictionary] = []
	var warm_cells: Array[Vector2] = []
	var scorch_cells: Array[Vector2] = []
	var active_primary: String = "clear"
	var cloud_w: float = 0.0
	var phase: float = 0.0

	func _draw() -> void:
		WeatherAtmosphereFx.draw_ground_atmosphere(self, active_primary, cloud_w, phase, warm_cells, scorch_cells)
		for item in puddle_items:
			var tx: Texture2D = item.get("tex") as Texture2D
			if tx == null:
				continue
			var pos: Vector2 = item.get("pos", Vector2.ZERO) as Vector2
			var sz: Vector2 = item.get("size", Vector2(96, 52)) as Vector2
			var lv := int(item.get("level", 1))
			var col: Color = item.get("col", Color(0.85, 0.95, 1.0, 0.42)) as Color
			col.a = 0.64 if lv >= 2 else 0.42
			draw_texture_rect(tx, Rect2(pos - sz * 0.5, sz), false, col)
			var ring_r := (20.0 if lv >= 2 else 14.0) + 5.0 * sin(phase * 3.4 + pos.x * 0.05)
			draw_arc(pos, ring_r, 0.0, TAU, 16, Color(0.76, 0.94, 1.0, 0.50 if lv >= 2 else 0.34), 1.8 if lv >= 2 else 1.4)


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
	for k in ["cloud_overcast.png", "cloud_storm.png", "hailstone.png", "hail_impact.png", "lightning_bolt.png", "puddle_var.png"]:
		var tx := _load_tex(k)
		if tx != null:
			_extra_texs[k] = tx


func _load_tex(fname: String) -> Texture2D:
	var p := FX_DIR + fname
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func configure(primary: String, _intensity: float, is_frost_theme: bool, grid_node: Node, instant: bool = true) -> void:
	_ensure_textures()
	if _ground_node == null and grid_node != null:
		_ground_node = _GroundEcoLayer.new()
		_ground_node.z_index = 0
		grid_node.add_child(_ground_node)
	WeatherFxExtras.ensure_pools(raindrops, clouds, _cloud_texs, snowflakes, hailstones, heat_motes)
	if instant:
		rain_w = 1.0 if primary == "rain" else (0.90 if primary == "thunderstorm" else 0.0)
		snow_w = 1.0 if (primary in ["snow", "blizzard"] or is_frost_theme) else 0.0
		blizzard_w = 1.0 if primary == "blizzard" else 0.0
		hail_w = 1.0 if primary == "hail" else 0.0
		heat_w = 1.0 if primary == "heatwave" else 0.0
		cloud_w = 1.0 if primary in ["overcast", "rain", "thunderstorm", "snow", "blizzard", "hail"] else 0.0
		gust_cycle_timer = 6.5; gust_active_timer = 0.0; _splash_timer = 0.0; _hail_vis_timer = 0.35
		_sheet_flash_timer = 2.0; _sheet_flash_alpha = 0.0
		splashes.clear(); gust_debris.clear(); hail_impacts.clear()
	if _ground_node != null and is_instance_valid(_ground_node):
		_ground_node.active_primary = primary
		_ground_node.cloud_w = cloud_w
		_ground_node.queue_redraw()


func spawn_hail_impact(world_pos: Vector2) -> void:
	hail_impacts.append({"pos": world_pos, "age": 0.0, "dur": 0.40})


func update_ground_snapshot(snap: Dictionary, delta: float) -> void:
	if _ground_node == null or not is_instance_valid(_ground_node):
		return
	_ground_node.phase += delta
	_ground_node.puddle_items = (snap.get("puddles", []) as Array).duplicate()
	_ground_node.warm_cells = (snap.get("warm_cells", []) as Array).duplicate()
	_ground_node.scorch_cells = (snap.get("scorch_cells", []) as Array).duplicate()
	_ground_node.queue_redraw()


func _setup_rain_and_snow(delta: float, primary: String, is_frost_theme: bool) -> void:
	var rate := delta / 3.6
	rain_w = move_toward(rain_w, 1.0 if primary == "rain" else (0.90 if primary == "thunderstorm" else 0.0), rate)
	snow_w = move_toward(snow_w, 1.0 if (primary in ["snow", "blizzard"] or is_frost_theme) else 0.0, rate)
	blizzard_w = move_toward(blizzard_w, 1.0 if primary == "blizzard" else 0.0, rate)
	hail_w = move_toward(hail_w, 1.0 if primary == "hail" else 0.0, rate)
	heat_w = move_toward(heat_w, 1.0 if primary == "heatwave" else 0.0, rate)
	cloud_w = move_toward(cloud_w, 1.0 if primary in ["overcast", "rain", "thunderstorm", "snow", "blizzard", "hail"] else 0.0, rate)


func tick(delta: float, primary: String, intensity: float, is_frost_theme: bool) -> void:
	_fx_phase += delta
	_setup_rain_and_snow(delta, primary, is_frost_theme)
	if _ground_node != null and is_instance_valid(_ground_node):
		_ground_node.active_primary = primary
		_ground_node.cloud_w = cloud_w
		_ground_node.phase = _fx_phase
		_ground_node.queue_redraw()
	if primary == "thunderstorm":
		_sheet_flash_timer -= delta
		if _sheet_flash_timer <= 0.0:
			_sheet_flash_timer = randf_range(2.0, 3.6)
			_sheet_flash_alpha = 0.85
		_sheet_flash_alpha = move_toward(_sheet_flash_alpha, 0.0, delta / 0.35)
	else:
		_sheet_flash_alpha = move_toward(_sheet_flash_alpha, 0.0, delta * 3.0)
	if rain_w > 0.02:
		for drop in raindrops:
			var p := (drop["pos"] as Vector2) + Vector2(-215.0 * delta, float(drop["spd"]) * delta)
			if p.y > 860.0 or p.x < -500.0:
				p = Vector2(randf_range(-340.0, 1980.0), randf_range(-100.0, -10.0))
			drop["pos"] = p
	if cloud_w > 0.02:
		for cl in clouds:
			var cp := cl["pos"] as Vector2
			cp.x -= float(cl["spd"]) * delta
			if cp.x < -500.0:
				cp.x = 1940.0
			cl["pos"] = cp
	if snow_w > 0.02:
		var wind_vx := lerpf(-18.0, -280.0, blizzard_w)
		var fall_mult := lerpf(1.0, 2.35, blizzard_w)
		for sf in snowflakes:
			var ph := float(sf["phase"]) + delta * 1.9
			sf["phase"] = ph
			var sp := (sf["pos"] as Vector2) + Vector2((wind_vx + sin(ph) * float(sf["drift"])) * delta, float(sf["spd"]) * fall_mult * delta)
			if sp.y > 860.0 or sp.x < -500.0:
				sp = Vector2(randf_range(-340.0, 1980.0), randf_range(-60.0, -12.0))
			sf["pos"] = sp
	if hail_w > 0.02:
		for hs in hailstones:
			var hp := (hs["pos"] as Vector2) + Vector2(-260.0 * delta, float(hs["spd"]) * delta)
			if hp.y > 860.0 or hp.x < -500.0:
				hp = Vector2(randf_range(-340.0, 1980.0), randf_range(-100.0, -10.0))
			hs["pos"] = hp
		_hail_vis_timer -= delta
		if _hail_vis_timer <= 0.0:
			_hail_vis_timer = 0.38
			spawn_hail_impact(Vector2(randf_range(-140.0, 1480.0), randf_range(115.0, 745.0)))
	if heat_w > 0.02:
		for hm in heat_motes:
			var mp := (hm["pos"] as Vector2) + Vector2(sin(float(hm["phase"]) + delta) * 14.0 * delta, -float(hm["spd"]) * delta)
			hm["phase"] = float(hm["phase"]) + delta * 2.4
			if mp.y < 30.0:
				mp = Vector2(randf_range(-360.0, 1860.0), randf_range(760.0, 845.0))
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
			_splash_timer = 0.032 / maxf(0.5, rain_w * intensity)
			splashes.append({"pos": Vector2(randf_range(-120.0, 1460.0), randf_range(110.0, 740.0)), "age": 0.0, "dur": 0.30})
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


func trigger_gust_burst() -> void:
	gust_active_timer = 2.6
	for _i in range(16):
		var use_leaf := randf() < 0.55
		gust_debris.append({"pos": Vector2(randf_range(960.0, 1780.0), randf_range(80.0, 760.0)), "vx": randf_range(580.0, 860.0), "vy": randf_range(-40.0, 55.0), "rot": randf_range(0.0, TAU), "spin": randf_range(-7.5, 7.5), "frame": randi() % 8, "is_leaf": use_leaf, "scale": randf_range(0.55, 0.85) if use_leaf else randf_range(0.88, 1.25)})


func draw_weather(canvas: CanvasItem, primary: String, flash_alpha: float, bolt_segments: Array, light_points: Array[Vector3], darkness: float = 0.0) -> void:
	var weights := {"cloud": cloud_w, "rain": rain_w, "snow": snow_w, "blizzard": blizzard_w, "hail": hail_w, "heat": heat_w}
	WeatherAtmosphereFx.draw_atmosphere(canvas, primary, weights, _fx_phase, _sheet_flash_alpha, _extra_texs)
	if not splashes.is_empty(): WeatherFxExtras.draw_splashes(canvas, splashes, _splash_texs, _circle_tex)
	if rain_w > 0.02 and _rain_tex != null: WeatherFxExtras.draw_rain(canvas, raindrops, _rain_tex, primary, rain_w)
	if hail_w > 0.02: WeatherFxExtras.draw_hailstones(canvas, hailstones, hail_w, _extra_texs)
	if not hail_impacts.is_empty(): WeatherFxExtras.draw_hail_impacts(canvas, hail_impacts, _extra_texs)
	if heat_w > 0.02: WeatherFxExtras.draw_heat_motes(canvas, heat_motes, heat_w)
	for g in gust_debris:
		var use_leaf := bool(g["is_leaf"]); var gtex := _leaf_tex if use_leaf else _grass_tex
		if gtex == null: continue
		var fw := 64.0 if use_leaf else 24.0; var fh := 60.0 if use_leaf else 44.0; var gsc := float(g["scale"])
		canvas.draw_set_transform(g["pos"] as Vector2, float(g["rot"]), Vector2(gsc, gsc))
		canvas.draw_texture_rect_region(gtex, Rect2(-fw * 0.5, -fh * 0.5, fw, fh), Rect2(float(int(g["frame"])) * fw, 0.0, fw, fh), Color(1.0, 1.0, 1.0, 0.90))
	if not gust_debris.is_empty(): canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if cloud_w > 0.02: WeatherFxExtras.draw_clouds(canvas, clouds, primary, cloud_w, _extra_texs, _sheet_flash_alpha)
	if _light_glow_tex != null and (primary == "thunderstorm" or darkness >= 0.30):
		for lp in light_points:
			var rad := lp.z * 1.15
			canvas.draw_texture_rect(_light_glow_tex, Rect2(lp.x - rad, lp.y - rad, rad * 2.0, rad * 2.0), false, Color(1.0, 0.90, 0.65, 0.16))
	if snow_w > 0.02 and _snow_tex != null: WeatherFxExtras.draw_snow_flakes(canvas, snowflakes, _snow_tex, snow_w, blizzard_w)
	if bolt_segments.size() > 0 and flash_alpha > 0.05: WeatherFxExtras.draw_lightning_bolts(canvas, bolt_segments, flash_alpha, _flash_tex, _extra_texs)


func cleanup() -> void:
	_extra_texs.clear()
	_splash_texs.clear()
	_cloud_texs.clear()
	if _ground_node != null and is_instance_valid(_ground_node):
		_ground_node.queue_free()
	_ground_node = null
