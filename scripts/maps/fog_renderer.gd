extends Node2D
class_name FogRenderer

## 距离渐变雾霾渲染器（近清远浓连续衰减 + 火炬/太阳花局部破雾光圈，严格同步僵尸信息分级）

const MAX_FOG_LIGHTS := 16
const FOG_SHADER := """
shader_type canvas_item;
uniform vec2 rect_origin = vec2(0.0, 0.0);
uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform float grid_x0 = 160.0;
uniform float grid_w = 900.0;
uniform float d_start = 0.18;
uniform float d_end = 0.94;
uniform float rho = 1.0;
uniform float decay_power = 1.15;
uniform float v_min = 0.0;
uniform float fog_alpha_mult : hint_range(0.0, 1.0) = 1.0;
uniform float overlay_blend : hint_range(0.0, 1.0) = 1.0;
uniform float time_sec = 0.0;
uniform vec3 fog_tint = vec3(0.84, 0.90, 0.95);
uniform int light_count = 0;
uniform vec3 lights[16];

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 px = rect_origin + UV * rect_size;
	float wave = sin(px.y * 0.020 + time_sec * 0.85) * 12.0;
	float d = clamp((px.x + wave - grid_x0) / grid_w, 0.0, 1.0);
	float g = pow(smoothstep(d_start, d_end, d), decay_power);
	float vis = clamp(1.0 - rho * g, v_min, 1.0);
	float light_boost = 0.0;
	for (int i = 0; i < 16; i++) {
		if (i >= light_count) { break; }
		float rad = max(10.0, lights[i].z);
		float dist = distance(px, lights[i].xy);
		float pwr = (rad >= 240.0) ? 0.90 : ((rad >= 180.0) ? 0.68 : 0.32);
		light_boost = max(light_boost, smoothstep(rad, rad * 0.25, dist) * pwr);
	}
	vis = clamp(vis + light_boost, 0.0, 1.0);
	float n1 = value_noise(px * 0.011 + vec2(-time_sec * 0.22, time_sec * 0.08));
	float n2 = value_noise(px * 0.025 + vec2(-time_sec * 0.38, -time_sec * 0.12));
	float billow = clamp(n1 * 0.65 + n2 * 0.35, 0.0, 1.0);
	vec3 col = mix(fog_tint * 0.90, fog_tint * 1.08, billow);
	float out_a = clamp((1.0 - vis) * fog_alpha_mult * overlay_blend * (0.94 + 0.06 * billow), 0.0, 0.995);
	COLOR = vec4(col, out_a);
}
"""

var _wall_rect: ColorRect = null
var _wall_mat: ShaderMaterial = null
var _wall_tex: Texture2D = null
var _puff_textures: Array[Texture2D] = []
var _fog_puffs: Array[Dictionary] = []
var _light_sources: Array[Vector3] = []

var _active: bool = false
var _overlay_id: String = "none"
var _d_start: float = 0.18
var _d_end: float = 0.94
var _rho: float = 1.0
var _power: float = 1.15
var _v_min: float = 0.0
var _alpha_mult: float = 1.0
var _overlay_blend: float = 0.0
var _target_blend: float = 0.0
var _time_sec: float = 0.0
var _scroll_y: float = 0.0


func _ready() -> void:
	if ResourceLoader.exists("res://assets/weather/fog_wall.png"):
		_wall_tex = load("res://assets/weather/fog_wall.png") as Texture2D
	for i in range(8):
		var p := "res://assets/weather/fog_puff_%d.png" % i
		if ResourceLoader.exists(p):
			var tx := load(p) as Texture2D
			if tx != null:
				_puff_textures.append(tx)
	_wall_rect = ColorRect.new()
	_wall_rect.position = Vector2(-560.0, -360.0)
	_wall_rect.size = Vector2(2400.0, 1440.0)
	_wall_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall_rect.show_behind_parent = true
	var sh := Shader.new()
	sh.code = FOG_SHADER
	_wall_mat = ShaderMaterial.new()
	_wall_mat.shader = sh
	_wall_mat.set_shader_parameter("rect_origin", _wall_rect.position)
	_wall_mat.set_shader_parameter("rect_size", _wall_rect.size)
	_wall_rect.material = _wall_mat
	_wall_rect.visible = false
	add_child(_wall_rect)


func configure(cols: int, intensity: float, heavy: bool) -> void:
	configure_gradient("dense_fog" if heavy else "haze_fog", intensity, cols, true)


func configure_gradient(overlay_id: String, intensity: float = 1.0, _fog_cols: int = 4, instant: bool = false) -> void:
	if overlay_id == "" or overlay_id == "none":
		_target_blend = 0.0
		if instant:
			clear_fog()
		return
	var same := _active and _overlay_id == overlay_id
	_overlay_id = overlay_id
	var odef := WeatherCatalog.get_overlay_def(overlay_id)
	_d_start = float(odef.get("d_start", 0.22))
	_d_end = float(odef.get("d_end", 1.0))
	_rho = clampf(float(odef.get("rho", 0.72)) * lerpf(0.92, 1.05, clampf(intensity, 0.7, 1.4)), 0.45, 1.0)
	_power = float(odef.get("power", 1.25))
	_v_min = float(odef.get("v_min", 0.28))
	_active = true
	_alpha_mult = 1.0
	_target_blend = 1.0
	if instant or not same:
		if instant:
			_overlay_blend = 1.0
		if _fog_puffs.is_empty():
			_rebuild_puffs()
	_sync_shader_params()
	queue_redraw()


func _rebuild_puffs() -> void:
	_fog_puffs.clear()
	for r in range(5):
		for ci in range(8):
			var fx := lerpf(360.0, 1660.0, float(ci) / 7.0) + randf_range(-24.0, 24.0)
			var fy := lerpf(80.0, 700.0, float(r) / 4.0) + randf_range(-24.0, 24.0)
			_fog_puffs.append({
				"base_pos": Vector2(fx, fy),
				"tex_idx": randi() % maxi(1, _puff_textures.size()),
				"scale": randf_range(0.75, 1.18),
				"phase": randf_range(0.0, TAU),
				"speed": randf_range(0.75, 1.45),
				"alpha": randf_range(0.32, 0.54),
			})


func clear_fog() -> void:
	_active = false
	_overlay_id = "none"
	_overlay_blend = 0.0
	_target_blend = 0.0
	_fog_puffs.clear()
	if _wall_rect:
		_wall_rect.visible = false
	queue_redraw()


func has_fog() -> bool:
	return _active and _overlay_blend > 0.05


func set_light_sources(lights: Array[Vector3]) -> void:
	_light_sources = lights.duplicate()
	if _wall_mat == null:
		return
	var packed: Array[Vector3] = []
	for lp in lights:
		if packed.size() >= MAX_FOG_LIGHTS:
			break
		packed.append(lp)
	var cnt := packed.size()
	while packed.size() < MAX_FOG_LIGHTS:
		packed.append(Vector3.ZERO)
	_wall_mat.set_shader_parameter("light_count", cnt)
	_wall_mat.set_shader_parameter("lights", packed)


func _sync_shader_params() -> void:
	if _wall_rect == null or _wall_mat == null:
		return
	_wall_rect.visible = _active and _overlay_blend > 0.01
	_wall_mat.set_shader_parameter("d_start", _d_start)
	_wall_mat.set_shader_parameter("d_end", _d_end)
	_wall_mat.set_shader_parameter("rho", _rho)
	_wall_mat.set_shader_parameter("decay_power", _power)
	_wall_mat.set_shader_parameter("v_min", _v_min)
	_wall_mat.set_shader_parameter("fog_alpha_mult", _alpha_mult)
	_wall_mat.set_shader_parameter("overlay_blend", _overlay_blend)
	_wall_mat.set_shader_parameter("time_sec", _time_sec)


func tick(delta: float, alpha_mult: float) -> void:
	_alpha_mult = alpha_mult
	if not is_equal_approx(_overlay_blend, _target_blend):
		_overlay_blend = move_toward(_overlay_blend, _target_blend, delta / 4.0)
		if _target_blend <= 0.0 and _overlay_blend <= 0.01:
			clear_fog()
			return
	if not _active:
		return
	_time_sec += delta
	_scroll_y = fposmod(_scroll_y + delta * 22.0, 640.0)
	_sync_shader_params()
	for puff in _fog_puffs:
		puff["phase"] = float(puff["phase"]) + delta * float(puff["speed"])
	queue_redraw()


func _base_vis_at_x(x_pos: float) -> float:
	var grid_w := float(GridManager.COLS) * GridManager.CELL_SIZE.x
	var d := clampf((x_pos - GridManager.GRID_START_X) / grid_w, 0.0, 1.0)
	var t := clampf((d - _d_start) / maxf(0.01, _d_end - _d_start), 0.0, 1.0)
	var ss := t * t * (3.0 - 2.0 * t)
	var g := pow(ss, _power)
	return clampf(1.0 - _rho * g, _v_min, 1.0)


func get_visibility_at(world_pos: Vector2) -> float:
	var mob_vis := ZombieMechanicFx.get_mobile_fog_visibility(world_pos, get_tree())
	var has_base := _active and _alpha_mult > 0.15 and _overlay_blend > 0.15
	if not has_base and mob_vis >= 0.999:
		return 1.0
	var vis := minf(_base_vis_at_x(world_pos.x) if has_base else 1.0, mob_vis)
	var light_boost := 0.0
	for lp in _light_sources:
		var rad := maxf(10.0, lp.z)
		var dist := world_pos.distance_to(Vector2(lp.x, lp.y))
		if dist < rad:
			var lt := clampf((rad - dist) / (rad * 0.75), 0.0, 1.0)
			var ss := lt * lt * (3.0 - 2.0 * lt)
			var pwr := 0.90 if rad >= 240.0 else (0.68 if rad >= 180.0 else 0.32)
			light_boost = maxf(light_boost, ss * pwr)
	vis = clampf(vis + light_boost, 0.0, 1.0)
	return clampf(lerpf(1.0, vis, _alpha_mult * _overlay_blend), 0.0, 1.0) if has_base else vis


func is_pos_hidden(world_pos: Vector2) -> bool:
	return get_visibility_at(world_pos) <= 0.05


func _draw() -> void:
	if not _active or _overlay_blend <= 0.02:
		return
	var eff := _alpha_mult * _overlay_blend
	if _wall_tex != null:
		for col_step in range(4):
			var band_x := lerpf(520.0, 1340.0, float(col_step) / 3.0)
			var band_a := clampf((1.0 - _base_vis_at_x(band_x + 110.0)) * 0.28 * eff, 0.0, 0.42)
			if band_a <= 0.02:
				continue
			for k in range(-2, 3):
				var sy := -360.0 + _scroll_y + float(k) * 640.0
				var y0 := maxf(-360.0, sy)
				var y1 := minf(1080.0, sy + 640.0)
				if y1 > y0:
					draw_texture_rect_region(_wall_tex, Rect2(band_x, y0, 210.0, y1 - y0), Rect2(0.0, y0 - sy, 256.0, y1 - y0), Color(0.95, 0.98, 1.0, band_a))
	for puff in _fog_puffs:
		var ph := float(puff["phase"])
		var pos := (puff["base_pos"] as Vector2) + Vector2(sin(ph) * 20.0, cos(ph * 0.75) * 10.0)
		var local_density := clampf(1.0 - _base_vis_at_x(pos.x), 0.0, 1.0)
		var a := clampf(float(puff["alpha"]) * local_density * eff, 0.0, 0.65)
		if a <= 0.02 or _puff_textures.is_empty():
			continue
		var ptex := _puff_textures[int(puff["tex_idx"]) % _puff_textures.size()]
		var sz := ptex.get_size() * float(puff["scale"])
		draw_texture_rect(ptex, Rect2(pos - sz * 0.5, sz), false, Color(0.95, 0.98, 1.0, a))
