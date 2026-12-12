extends Node2D
class_name FogRenderer

## 高浓度翻涌雾墙与多层次飘雾渲染器（配合 EnvironmentController 严格遮蔽雾中目标）

const FOG_SHADER := """
shader_type canvas_item;
uniform float fog_left_x = 660.0;
uniform float fog_alpha_mult : hint_range(0.0, 1.0) = 1.0;
uniform float core_opacity : hint_range(0.0, 1.0) = 0.995;
uniform float time_sec = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 px = UV * vec2(1280.0, 720.0);
	float wave = sin(px.y * 0.022 + time_sec * 0.95) * 14.0 + cos(px.y * 0.048 - time_sec * 0.62) * 7.0;
	float edge_x = fog_left_x + wave;
	float edge_mask = smoothstep(edge_x - 30.0, edge_x + 26.0, px.x);
	float n1 = value_noise(px * 0.011 + vec2(-time_sec * 0.24, time_sec * 0.09));
	float n2 = value_noise(px * 0.024 + vec2(-time_sec * 0.42, -time_sec * 0.14));
	float billow = clamp(n1 * 0.65 + n2 * 0.35, 0.0, 1.0);
	vec3 col_deep = vec3(0.76, 0.84, 0.90);
	vec3 col_bright = vec3(0.92, 0.96, 0.99);
	vec3 fog_col = mix(col_deep, col_bright, billow);
	float out_a = edge_mask * core_opacity * fog_alpha_mult;
	COLOR = vec4(fog_col, clamp(out_a, 0.0, 1.0));
}
"""

var _wall_rect: ColorRect = null
var _wall_mat: ShaderMaterial = null
var _fog_tex: Texture2D = null
var _fog_puffs: Array[Dictionary] = []
var _active: bool = false
var _fog_left_x: float = 660.0
var _alpha_mult: float = 1.0
var _time_sec: float = 0.0


func _ready() -> void:
	_fog_tex = _create_dense_fog_texture()
	_wall_rect = ColorRect.new()
	_wall_rect.position = Vector2(0.0, 84.0)
	_wall_rect.size = Vector2(1280.0, 636.0)
	_wall_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall_rect.show_behind_parent = true
	var sh := Shader.new()
	sh.code = FOG_SHADER
	_wall_mat = ShaderMaterial.new()
	_wall_mat.shader = sh
	_wall_rect.material = _wall_mat
	_wall_rect.visible = false
	add_child(_wall_rect)


func _create_dense_fog_texture() -> Texture2D:
	var sz: int = 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.35)
			img.set_pixel(x, y, Color(0.91, 0.96, 0.99, a))
	return ImageTexture.create_from_image(img)


func configure(cols: int, intensity: float, heavy: bool) -> void:
	_fog_puffs.clear()
	var c := clampi(cols, 2, 6)
	_fog_left_x = GridManager.GRID_START_X + float(GridManager.COLS - c) * GridManager.CELL_SIZE.x
	_active = true
	_alpha_mult = 1.0
	if _wall_rect and _wall_mat:
		_wall_rect.visible = true
		_wall_mat.set_shader_parameter("fog_left_x", _fog_left_x)
		_wall_mat.set_shader_parameter("fog_alpha_mult", 1.0)
		_wall_mat.set_shader_parameter("core_opacity", 0.995 if heavy else 0.93)
	var rows := 6
	var col_steps := c * 4 + 2
	for r in range(rows):
		for ci in range(col_steps):
			var fx := lerpf(_fog_left_x + 12.0, 1270.0, float(ci) / float(maxi(1, col_steps - 1))) + randf_range(-24.0, 24.0)
			var fy := lerpf(115.0, 675.0, float(r) / float(rows - 1)) + randf_range(-28.0, 28.0)
			_fog_puffs.append({
				"base_pos": Vector2(fx, fy),
				"radius": randf_range(98.0, 166.0),
				"phase": randf_range(0.0, TAU),
				"speed": randf_range(0.85, 1.65),
				"alpha": clampf(randf_range(0.72, 0.95) * maxf(0.95, intensity), 0.72, 0.98),
			})
	queue_redraw()


func clear_fog() -> void:
	_active = false
	_fog_puffs.clear()
	if _wall_rect:
		_wall_rect.visible = false
	queue_redraw()


func has_fog() -> bool:
	return _active


func tick(delta: float, alpha_mult: float) -> void:
	if not _active:
		return
	_alpha_mult = alpha_mult
	_time_sec += delta
	if _wall_mat:
		_wall_mat.set_shader_parameter("fog_alpha_mult", _alpha_mult)
		_wall_mat.set_shader_parameter("time_sec", _time_sec)
	for puff in _fog_puffs:
		puff["phase"] = float(puff["phase"]) + delta * float(puff["speed"])
	queue_redraw()


func get_visibility_at(world_pos: Vector2) -> float:
	if not _active or _alpha_mult <= 0.45:
		return 1.0
	if world_pos.x <= _fog_left_x - 14.0:
		return 1.0
	if world_pos.x >= _fog_left_x + 24.0:
		return 0.0
	var t := (world_pos.x - (_fog_left_x - 14.0)) / 38.0
	return clampf(1.0 - t, 0.0, 1.0)


func is_pos_hidden(world_pos: Vector2) -> bool:
	return get_visibility_at(world_pos) <= 0.05


func _draw() -> void:
	if not _active or _fog_tex == null:
		return
	for puff in _fog_puffs:
		var ph: float = float(puff["phase"])
		var pos: Vector2 = (puff["base_pos"] as Vector2) + Vector2(sin(ph) * 20.0, cos(ph * 0.75) * 10.0)
		var r: float = float(puff["radius"])
		var a := clampf(float(puff["alpha"]) * _alpha_mult, 0.0, 0.96)
		draw_texture_rect(_fog_tex, Rect2(pos - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(1, 1, 1, a))
