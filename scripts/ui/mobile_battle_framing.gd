extends RefCounted
class_name MobileBattleFraming

const EXTENSION_SHADER := preload("res://assets/shaders/mobile_battle_extension.gdshader")
const EXTRA_TOP_LEFT := Vector2(520.0, 130.0)
const EXTRA_BOTTOM_RIGHT := Vector2(520.0, 320.0)

# Reserve a single row for every tool (including all four zen tools, both
# tactical specials, glove, slow time, shovel and the cancel button).
static func tool_size(vw: float, sl: float, sr: float, dock_w: float, requested: float) -> float:
	return minf(requested, maxf(48.0, floorf((vw - sl - sr - dock_w - 210.0) / 9.0)))


static func frame(vp_size: Vector2, margins: Dictionary, roof: bool, px: float) -> Dictionary:
	var vw := maxf(1280.0, vp_size.x)
	var vh := maxf(720.0, vp_size.y)
	var st := float(margins["top"])
	var sb := float(margins["bottom"])
	var ty := vh - sb - px - 10.0
	# Include the whole sloped fifth cell at the low left roof eave.
	var field_top := 58.0
	var field_bottom := 770.0 if roof else 690.0
	var screen_top := st + 66.0
	var screen_bottom := ty - 22.0
	var z := minf(1.0, maxf(0.1, (screen_bottom - screen_top) / (field_bottom - field_top)))
	var shift_x := clampf((1440.0 - vw) * 0.3, 0.0, 48.0)
	var center := Vector2(640.0 - shift_x, field_bottom - (screen_bottom - vh * 0.5) / z)
	return {"zoom": z, "center": center, "tool_y": ty}


static func sync_background(bg: TextureRect, mobile: bool, visible_world: Rect2 = Rect2()) -> void:
	if bg == null:
		return
	if not mobile:
		if bg.has_meta("_mobile_original_rect"):
			var original: Rect2 = bg.get_meta("_mobile_original_rect")
			bg.position = original.position
			bg.size = original.size
			bg.material = bg.get_meta("_mobile_original_material") if bg.has_meta("_mobile_original_material") else null
			bg.remove_meta("_mobile_original_rect")
			bg.remove_meta("_mobile_original_material")
		return
	if bg.has_meta("_mobile_original_rect"):
		var existing := bg.material as ShaderMaterial
		if existing != null:
			existing.set_shader_parameter("roof_eave", bg.texture != null and "roof" in bg.texture.resource_path)
			_sync_visible_uv(existing, bg.get_meta("_mobile_original_rect"), visible_world)
		return
	var base := Rect2(bg.position, bg.size)
	bg.set_meta("_mobile_original_rect", base)
	# The original resource remains bound to Background, including dynamic
	# day/night, waterpark, travel, weather and debug texture changes.
	if bg.material != null:
		bg.set_meta("_mobile_original_material", bg.material)
	var mat := ShaderMaterial.new()
	mat.shader = EXTENSION_SHADER
	var expanded := base.size + EXTRA_TOP_LEFT + EXTRA_BOTTOM_RIGHT
	mat.set_shader_parameter("source_size", base.size)
	mat.set_shader_parameter("canvas_size", expanded)
	mat.set_shader_parameter("source_offset", EXTRA_TOP_LEFT)
	mat.set_shader_parameter("roof_eave", bg.texture != null and "roof" in bg.texture.resource_path)
	_sync_visible_uv(mat, base, visible_world)
	bg.position = base.position - EXTRA_TOP_LEFT
	bg.size = expanded
	bg.material = mat


static func _sync_visible_uv(mat: ShaderMaterial, base: Rect2, visible_world: Rect2) -> void:
	if not visible_world.has_area():
		return
	mat.set_shader_parameter("origin_world", base.position)
	var start := (visible_world.position - base.position) / base.size
	var end := (visible_world.end - base.position) / base.size
	mat.set_shader_parameter("visible_uv", Vector4(start.x, start.y, end.x, end.y))
