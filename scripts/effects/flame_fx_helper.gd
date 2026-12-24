extends RefCounted
class_name FlameFXHelper

## 程序化火焰着色器挂载助手（驱动 assets/shaders/lawn_flame.gdshader，严守 <=300 行）
## 用于火炬树桩顶焰、被点燃火球尾焰以及火爆辣椒整行烈焰强化

const FLAME_SHADER_PATH := "res://assets/shaders/lawn_flame.gdshader"
static var _cached_shader: Shader = null
static var _steam_tex: ImageTexture = null


static func _get_steam_tex() -> ImageTexture:
	if _steam_tex != null:
		return _steam_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(15.5, 15.5)
	for y: int in range(sz):
		for x: int in range(sz):
			var d := Vector2(float(x), float(y)).distance_to(c) / 15.5
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a * 0.92))
	_steam_tex = ImageTexture.create_from_image(img)
	return _steam_tex


static func _make_steam_ramp() -> Gradient:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([Color(0.95, 0.99, 1.0, 0.82), Color(0.84, 0.93, 1.0, 0.56), Color(0.88, 0.95, 1.0, 0.0)])
	return grad


static func attach_steam_trail(proj: Node2D) -> CPUParticles2D:
	if proj == null or not is_instance_valid(proj):
		return null
	var old := proj.get_node_or_null("SteamTrail") as CPUParticles2D
	if old != null and is_instance_valid(old):
		return old
	var fx := CPUParticles2D.new()
	fx.name = "SteamTrail"
	fx.texture = _get_steam_tex()
	fx.position = Vector2(-6.0, 0.0)
	fx.amount = 14
	fx.lifetime = 0.42
	fx.local_coords = false
	fx.direction = Vector2(-1.0, -0.35)
	fx.spread = 36.0
	fx.gravity = Vector2(0.0, -52.0)
	fx.initial_velocity_min = 24.0
	fx.initial_velocity_max = 62.0
	fx.scale_amount_min = 0.45
	fx.scale_amount_max = 0.95
	fx.color_ramp = _make_steam_ramp()
	fx.z_index = -1
	fx.emitting = true
	proj.add_child(fx)
	return fx


static func spawn_steam_burst(parent: Node, world_pos: Vector2, radius: float = 48.0) -> CPUParticles2D:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var fx := CPUParticles2D.new()
	fx.name = "SteamBurst"
	fx.texture = _get_steam_tex()
	fx.position = world_pos
	fx.one_shot = true
	fx.explosiveness = 0.88
	fx.amount = 14
	fx.lifetime = 0.48
	fx.spread = 180.0
	fx.gravity = Vector2(0.0, -68.0)
	fx.initial_velocity_min = radius * 0.55
	fx.initial_velocity_max = radius * 1.45
	fx.scale_amount_min = 0.55
	fx.scale_amount_max = 1.25
	fx.color_ramp = _make_steam_ramp()
	fx.z_index = 6
	parent.add_child(fx)
	fx.emitting = true
	if fx.is_inside_tree():
		var tw := fx.create_tween()
		tw.tween_interval(0.62)
		tw.tween_callback(fx.queue_free)
	return fx


static func get_flame_shader() -> Shader:
	if _cached_shader == null and ResourceLoader.exists(FLAME_SHADER_PATH):
		_cached_shader = load(FLAME_SHADER_PATH) as Shader
	return _cached_shader


static func _make_flame_mat(vertical: bool, flip_x: bool, intensity: float, star_level: int) -> ShaderMaterial:
	var sh := get_flame_shader()
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("vertical_mode", vertical)
	mat.set_shader_parameter("flip_x", flip_x)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("time_offset", randf_range(0.0, 12.0))
	mat.set_shader_parameter("emit_elapsed", 2.0)
	mat.set_shader_parameter("remain_sec", 2.0)
	if star_level >= 4:
		mat.set_shader_parameter("color_outer", Color(1.0, 0.34, 0.05))
		mat.set_shader_parameter("color_inner", Color(1.0, 0.86, 0.24))
		mat.set_shader_parameter("color_hot", Color(0.86, 0.96, 1.0))
	return mat


static func attach_torchwood_flame(torch: Node2D, star_level: int = 1) -> ColorRect:
	if torch == null:
		return null
	var old := torch.get_node_or_null("FlameOverlay") as ColorRect
	if old != null and is_instance_valid(old):
		return old
	var mat := _make_flame_mat(true, false, 0.95 if star_level < 3 else 1.25, star_level)
	if mat == null:
		return null
	var rect := ColorRect.new()
	rect.name = "FlameOverlay"
	rect.position = Vector2(-24.0, -56.0)
	rect.size = Vector2(48.0, 48.0)
	rect.color = Color.WHITE
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 1
	torch.add_child(rect)
	return rect


static func attach_fireball_trail(proj: Node2D, star_level: int = 1) -> ColorRect:
	if proj == null:
		return null
	var old := proj.get_node_or_null("FlameTrail") as ColorRect
	if old != null and is_instance_valid(old):
		return old
	var mat := _make_flame_mat(false, true, 1.15 if star_level < 4 else 1.40, star_level)
	if mat == null:
		return null
	var rect := ColorRect.new()
	rect.name = "FlameTrail"
	rect.position = Vector2(-54.0, -18.0)
	rect.size = Vector2(56.0, 36.0)
	rect.color = Color.WHITE
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = -1
	proj.add_child(rect)
	return rect


static func spawn_row_flame_burst(parent: Node, row: int, star_level: int = 1) -> ColorRect:
	if parent == null or not is_instance_valid(parent):
		return null
	var mat := _make_flame_mat(false, false, 1.35 if star_level < 4 else 1.65, star_level)
	if mat == null:
		return null
	mat.set_shader_parameter("emit_elapsed", 0.0)
	mat.set_shader_parameter("remain_sec", 0.65)
	var row_y := GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	var grid_w := float(GridManager.COLS) * GridManager.CELL_SIZE.x + 120.0
	var rect := ColorRect.new()
	rect.name = "RowFlameShaderBurst"
	rect.position = Vector2(GridManager.GRID_START_X - 40.0, row_y - 46.0)
	rect.size = Vector2(grid_w, 92.0)
	rect.color = Color.WHITE
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 7
	parent.add_child(rect)
	if rect.is_inside_tree():
		var tw := rect.create_tween().set_parallel(true)
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("emit_elapsed", v), 0.0, 0.50, 0.28)
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("remain_sec", v), 0.65, 0.0, 0.65)
		tw.chain().tween_callback(rect.queue_free)
	return rect
