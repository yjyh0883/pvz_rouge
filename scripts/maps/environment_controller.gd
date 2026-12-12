extends Node2D
class_name EnvironmentController

## 地图环境特效与干扰控制器（挂载于 Game 下，z_index=40，位于草坪之上、HUD 之下）
## 渲染随波次递增的迷雾、狂风暴雨、雷暴黑屏与锯齿闪电，并与爆破驱散/僵尸阵风联动

const MAX_LIGHTS := 24
const BLACKOUT_SHADER := """
shader_type canvas_item;
uniform float darkness : hint_range(0.0, 0.95) = 0.78;
uniform float flash_alpha : hint_range(0.0, 1.0) = 0.0;
uniform vec2 cursor_pos = vec2(640.0, 360.0);
uniform int light_count = 0;
uniform vec3 lights[24];

void fragment() {
	vec2 px = UV * vec2(1280.0, 720.0);
	float vis = 0.0;
	float cd = distance(px, cursor_pos);
	vis = max(vis, smoothstep(138.0, 24.0, cd) * 0.92);
	for (int i = 0; i < 24; i++) {
		if (i >= light_count) { break; }
		float d = distance(px, lights[i].xy);
		vis = max(vis, smoothstep(lights[i].z, lights[i].z * 0.22, d) * 0.85);
	}
	float effective_dark = darkness * (1.0 - vis) * (1.0 - flash_alpha);
	vec3 dark_col = mix(vec3(0.02, 0.03, 0.08), vec3(0.75, 0.88, 1.0), flash_alpha * 0.65);
	float out_a = clamp(effective_dark + flash_alpha * 0.42, 0.0, 0.92);
	COLOR = vec4(dark_col, out_a);
}
"""

var active_hazard: Dictionary = {}
var hazard_id: String = "clear"
var intensity: float = 0.0
var game_manager: GameManager = null

var _blackout_rect: ColorRect = null
var _blackout_mat: ShaderMaterial = null
var _rain_tint_rect: ColorRect = null
var _fog_tex: Texture2D = null
var _fog_puffs: Array[Dictionary] = []
var _raindrops: Array[Dictionary] = []
var _gust_lines: Array[Dictionary] = []
var _bolt_segments: Array[Array] = []

var _fog_dispel_timer: float = 0.0
var _fog_alpha_mult: float = 1.0
var _lightning_timer: float = 3.5
var _flash_alpha: float = 0.0
var _gust_cycle_timer: float = 6.0
var _gust_active_timer: float = 0.0
var _light_sample_timer: float = 0.0


func _ready() -> void:
	z_index = 40
	add_to_group("environment_controller")
	_build_overlays()


func _build_overlays() -> void:
	_fog_tex = _create_soft_fog_texture()
	_rain_tint_rect = ColorRect.new()
	_rain_tint_rect.size = Vector2(1280, 720)
	_rain_tint_rect.color = Color(0.05, 0.11, 0.22, 0.28)
	_rain_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain_tint_rect.visible = false
	add_child(_rain_tint_rect)

	_blackout_rect = ColorRect.new()
	_blackout_rect.size = Vector2(1280, 720)
	_blackout_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = BLACKOUT_SHADER
	_blackout_mat = ShaderMaterial.new()
	_blackout_mat.shader = sh
	_blackout_rect.material = _blackout_mat
	_blackout_rect.visible = false
	add_child(_blackout_rect)


func apply_hazard(hazard: Dictionary, gm: GameManager) -> void:
	game_manager = gm
	active_hazard = hazard.duplicate(true)
	hazard_id = str(active_hazard.get("id", "clear"))
	intensity = clampf(float(active_hazard.get("intensity", 1.0)), 0.0, 1.5)
	_fog_puffs.clear()
	_raindrops.clear()
	_gust_lines.clear()
	_bolt_segments.clear()
	_fog_dispel_timer = 0.0
	_fog_alpha_mult = 1.0
	_flash_alpha = 0.0
	_gust_active_timer = 0.0
	_gust_cycle_timer = 6.5

	var has_fog := hazard_id in ["light_fog", "fog", "fog_lightning"]
	var has_blackout := hazard_id in ["lightning_blackout", "fog_lightning"]
	var has_rain := hazard_id == "rainstorm"

	_rain_tint_rect.visible = has_rain
	_rain_tint_rect.color = Color(0.05, 0.11, 0.22, minf(0.32, 0.20 * intensity))
	_blackout_rect.visible = has_blackout
	if has_blackout and _blackout_mat:
		_blackout_mat.set_shader_parameter("darkness", clampf(0.68 + intensity * 0.14, 0.65, 0.86))
		_lightning_timer = randf_range(2.6, 4.2)
		_update_blackout_lights()

	if has_fog:
		_init_fog(int(active_hazard.get("fog_cols", 4)))
	if has_rain:
		_init_rain(int(round(110.0 * maxf(0.85, intensity))))
	queue_redraw()


func _create_soft_fog_texture() -> Texture2D:
	var sz: int = 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.1)
			img.set_pixel(x, y, Color(0.92, 0.96, 0.99, a))
	return ImageTexture.create_from_image(img)


func _init_fog(cols: int) -> void:
	var c := clampi(cols, 2, 6)
	var left_x: float = GridManager.GRID_START_X + float(GridManager.COLS - c) * GridManager.CELL_SIZE.x
	var puff_count: int = c * 11
	for i in range(puff_count):
		_fog_puffs.append({
			"base_pos": Vector2(randf_range(left_x + 30.0, 1265.0), randf_range(110.0, 665.0)),
			"radius": randf_range(88.0, 148.0),
			"phase": randf_range(0.0, TAU),
			"speed": randf_range(0.8, 1.5),
			"alpha": randf_range(0.36, 0.56) * clampf(intensity, 0.65, 1.18),
		})


func _init_rain(count: int) -> void:
	for i in range(count):
		_raindrops.append({
			"pos": Vector2(randf_range(0.0, 1360.0), randf_range(0.0, 720.0)),
			"len": randf_range(16.0, 30.0),
			"spd": randf_range(580.0, 820.0),
		})


func dispel_fog(duration: float = 3.5) -> void:
	if _fog_puffs.is_empty():
		return
	_fog_dispel_timer = maxf(_fog_dispel_timer, duration)
	if game_manager:
		FeedbackFX.spawn_floating_text(game_manager, Vector2(820, 150), "迷雾已驱散！", Color(0.55, 0.95, 1.0), 19, 60)


func trigger_lightning_now() -> void:
	_bolt_segments.clear()
	var x0: float = randf_range(340.0, 1080.0)
	var main_pts: PackedVector2Array = PackedVector2Array([Vector2(x0, 0.0)])
	var cur := Vector2(x0, 0.0)
	for i in range(7):
		cur = Vector2(cur.x + randf_range(-44.0, 44.0), float(i + 1) * 76.0 + randf_range(-10.0, 12.0))
		main_pts.append(cur)
		if i in [2, 4] and randf() < 0.8:
			var b1 := cur + Vector2(randf_range(-65.0, 65.0), 55.0)
			var b2 := b1 + Vector2(randf_range(-40.0, 40.0), 52.0)
			_bolt_segments.append([cur, b1, b2])
	var main_arr: Array = []
	for pt in main_pts:
		main_arr.append(pt)
	_bolt_segments.insert(0, main_arr)

	_flash_alpha = 0.85
	var tw := create_tween()
	tw.tween_property(self, "_flash_alpha", 0.18, 0.10)
	tw.tween_property(self, "_flash_alpha", 0.65, 0.07)
	tw.tween_property(self, "_flash_alpha", 0.0, 0.34)
	tw.tween_callback(func() -> void: _bolt_segments.clear())

	if game_manager:
		FeedbackFX.shake_node(game_manager, 5.5, 0.22)


func get_zombie_speed_mult() -> float:
	if hazard_id == "rainstorm" and _gust_active_timer > 0.0:
		return 1.15
	return 1.0


func get_active_hazard() -> Dictionary:
	return active_hazard


func _process(delta: float) -> void:
	if hazard_id == "clear":
		return

	if not _fog_puffs.is_empty():
		if _fog_dispel_timer > 0.0:
			_fog_dispel_timer -= delta
			_fog_alpha_mult = lerpf(_fog_alpha_mult, 0.12, minf(1.0, delta * 9.0))
		else:
			_fog_alpha_mult = lerpf(_fog_alpha_mult, 1.0, minf(1.0, delta * 2.2))
		for puff in _fog_puffs:
			puff["phase"] = float(puff["phase"]) + delta * float(puff["speed"])

	if _blackout_rect.visible:
		_light_sample_timer -= delta
		if _light_sample_timer <= 0.0:
			_light_sample_timer = 0.08
			_update_blackout_lights()
		if _blackout_mat:
			_blackout_mat.set_shader_parameter("cursor_pos", get_viewport().get_mouse_position())
			_blackout_mat.set_shader_parameter("flash_alpha", _flash_alpha)
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(3.2, 5.2) / maxf(0.85, intensity * 0.9)
			trigger_lightning_now()

	if hazard_id == "rainstorm":
		_process_rain(delta)

	queue_redraw()


func _process_rain(delta: float) -> void:
	_gust_cycle_timer -= delta
	if _gust_cycle_timer <= 0.0:
		_gust_cycle_timer = 8.5
		_gust_active_timer = 2.6
		for i in range(8):
			_gust_lines.append({"pos": Vector2(randf_range(900.0, 1340.0), randf_range(120.0, 640.0)), "w": randf_range(90.0, 170.0), "a": 0.55})
	if _gust_active_timer > 0.0:
		_gust_active_timer -= delta
		for g in _gust_lines:
			g["pos"] = Vector2(float(g["pos"].x) - 720.0 * delta, float(g["pos"].y))
	else:
		_gust_lines.clear()

	for drop in _raindrops:
		var spd: float = float(drop["spd"])
		var p: Vector2 = drop["pos"]
		p += Vector2(-190.0 * delta, spd * delta)
		if p.y > 740.0 or p.x < -60.0:
			p = Vector2(randf_range(80.0, 1440.0), randf_range(-80.0, -10.0))
		drop["pos"] = p


func _update_blackout_lights() -> void:
	if _blackout_mat == null or game_manager == null:
		return
	var packed: Array[Vector3] = []
	var grid := game_manager.grid_manager
	if grid:
		for plant in grid.get_all_plants():
			if packed.size() >= MAX_LIGHTS:
				break
			if is_instance_valid(plant):
				var rad: float = 115.0 if (plant is Sunflower) else 86.0
				packed.append(Vector3(plant.position.x, plant.position.y, rad))
	for child in game_manager.get_children():
		if packed.size() >= MAX_LIGHTS:
			break
		if child is Sun and is_instance_valid(child):
			packed.append(Vector3(child.position.x, child.position.y, 82.0))
	var cnt: int = packed.size()
	while packed.size() < MAX_LIGHTS:
		packed.append(Vector3.ZERO)
	_blackout_mat.set_shader_parameter("light_count", cnt)
	_blackout_mat.set_shader_parameter("lights", packed)


func _draw() -> void:
	for puff in _fog_puffs:
		if _fog_tex == null:
			break
		var ph: float = float(puff["phase"])
		var pos: Vector2 = puff["base_pos"] + Vector2(sin(ph) * 18.0, cos(ph * 0.7) * 9.0)
		var r: float = float(puff["radius"])
		draw_texture_rect(_fog_tex, Rect2(pos - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(1, 1, 1, clampf(float(puff["alpha"]) * _fog_alpha_mult, 0.0, 0.92)))

	if hazard_id == "rainstorm":
		for drop in _raindrops:
			var p: Vector2 = drop["pos"]
			var l: float = float(drop["len"])
			draw_line(p, p + Vector2(-l * 0.30, l), Color(0.78, 0.90, 1.0, 0.56), 1.9)
		for g in _gust_lines:
			draw_line(g["pos"], g["pos"] + Vector2(float(g["w"]), 0.0), Color(0.80, 0.96, 1.0, 0.45), 2.8)

	if _bolt_segments.size() > 0 and _flash_alpha > 0.05:
		for seg in _bolt_segments:
			var arr: Array = seg
			for i in range(arr.size() - 1):
				draw_line(arr[i], arr[i + 1], Color(0.55, 0.85, 1.0, _flash_alpha * 0.55), 8.0)
				draw_line(arr[i], arr[i + 1], Color(0.96, 0.98, 1.0, _flash_alpha), 2.8)
