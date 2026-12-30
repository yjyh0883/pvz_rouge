extends RefCounted
class_name MobileBattleFraming

const EXTENSION_SHADER := preload("res://assets/shaders/mobile_battle_extension.gdshader")
const MOBILE_EXT_DIR := "res://assets/backgrounds/mobile_ext/"
const BREACH_X := 40.0
const BREACH_PAD_MIN := 16.0
const BOTTOM_MARGIN := 17.0
const BOTTOM_EXT_BASE_H := 240.0
const BOTTOM_EXT_OVERLAP_PX := 60.0
const TOP_EXT_OVERLAP_PX := 24.0
const EXTRA_TOP_LEFT := Vector2(520.0, 180.0)
const EXTRA_BOTTOM_RIGHT := Vector2(520.0, 320.0)
const FAMILY_MAP := {
	"lawn_pool_5row_day": "lawn_day",
	"lawn_sod_1row": "lawn_day",
	"lawn_sod_3row": "lawn_day",
	"lawn_unsodded": "lawn_day",
	"lawn_pool_5row_night": "lawn_night",
	"lawn_frozen_lake": "lawn_frostbite",
}

static var _ext_cache: Dictionary = {}


# Fit up to 5 permanent tools + 2x2 pouch expansion height on the right single rail
# while keeping touch targets readable and protecting the playable battlefield.
static func tool_size(vw: float, sl: float, sr: float, dock_w: float, requested: float, vh: float = 720.0, st: float = 0.0, sb: float = 0.0) -> float:
	var max_h_px := floorf((maxf(720.0, vh) - st - sb - 116.0) / 6.0)
	var max_w_px := floorf(maxf(1280.0, vw) - sl - sr - dock_w - 860.0)
	return minf(requested, maxf(58.0, minf(max_h_px, max_w_px)))


static func frame(vp_size: Vector2, margins: Dictionary, roof: bool, px: float, dock_w: float = 118.0) -> Dictionary:
	var vw := maxf(1280.0, vp_size.x)
	var vh := maxf(720.0, vp_size.y)
	var sl := float(margins["left"])
	var st := float(margins["top"])
	var sr := float(margins["right"])
	var sb := float(margins["bottom"])
	var dock_r := sl + 8.0 + dock_w + 8.0
	var right_dock_left := vw - sr - px - 16.0
	var screen_top := st + 58.0
	var screen_bottom := vh - sb - BOTTOM_MARGIN
	var field_top := 38.0 if roof else 46.0
	var field_bottom := 746.0 if roof else 674.0
	var z_v := minf(1.06, maxf(0.1, (screen_bottom - screen_top) / (field_bottom - field_top)))
	var grid_r := 1040.0 if roof else 1060.0
	var left_lim := dock_r + 6.0
	var right_lim := right_dock_left - 8.0
	var avail_w := maxf(320.0, right_lim - left_lim)
	var z_h := maxf(0.1, (avail_w - BREACH_PAD_MIN) / (grid_r - BREACH_X))
	var z := minf(z_v, z_h)
	var used_w := (grid_r - BREACH_X) * z
	var slack_w := maxf(0.0, avail_w - used_w)
	var left_pad := minf(slack_w * 0.5, 12.0)
	var breach_screen_x := left_lim + left_pad
	var cx := BREACH_X - (breach_screen_x - vw * 0.5) / z
	var used_h := (field_bottom - field_top) * z
	var extra_h := maxf(0.0, (screen_bottom - screen_top) - used_h)
	var cy := field_bottom - ((screen_bottom - extra_h * 0.5) - vh * 0.5) / z
	var ty := vh - sb - px - 8.0
	return {"zoom": z, "center": Vector2(cx, cy), "tool_y": ty, "right_dock_left": right_dock_left, "breach_screen_x": breach_screen_x}


static func resolve_bottom_extension_path(bg_path: String) -> String:
	if bg_path == "":
		return ""
	var stem: String = bg_path.get_file().get_basename()
	var fam: String = str(FAMILY_MAP.get(stem, stem))
	var cand: String = MOBILE_EXT_DIR + fam + "_bottom.jpg"
	return cand if ResourceLoader.exists(cand) else ""


static func resolve_top_extension_path(bg_path: String) -> String:
	if bg_path == "":
		return ""
	var stem: String = bg_path.get_file().get_basename()
	var fam: String = str(FAMILY_MAP.get(stem, stem))
	var cand: String = MOBILE_EXT_DIR + fam + "_top.jpg"
	return cand if ResourceLoader.exists(cand) else ""


static func _load_ext_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _ext_cache.has(path):
		return _ext_cache[path] as Texture2D
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_ext_cache[path] = tex
	return tex


static func _bind_bottom_extension(mat: ShaderMaterial, src_tex: Texture2D) -> void:
	if mat == null:
		return
	var src_path: String = src_tex.resource_path if src_tex != null else ""
	var ext_path: String = resolve_bottom_extension_path(src_path)
	var ext_tex: Texture2D = _load_ext_texture(ext_path)
	var src_h := maxf(1.0, float(src_tex.get_height())) if src_tex != null else 600.0
	if ext_tex != null and src_tex != null:
		var ext_h := float(ext_tex.get_height())
		var overlap_px := BOTTOM_EXT_OVERLAP_PX if ext_h > 240.0 else 0.0
		var below_px := maxf(1.0, ext_h - overlap_px)
		mat.set_shader_parameter("has_bottom_ext", true)
		mat.set_shader_parameter("bottom_ext_tex", ext_tex)
		mat.set_shader_parameter("bottom_ext_height_ratio", below_px / src_h)
		mat.set_shader_parameter("bottom_ext_overlap_ratio", overlap_px / src_h)
	else:
		mat.set_shader_parameter("has_bottom_ext", false)
		mat.set_shader_parameter("bottom_ext_overlap_ratio", 0.0)
	var top_path: String = resolve_top_extension_path(src_path)
	var top_tex: Texture2D = _load_ext_texture(top_path)
	if top_tex != null and src_tex != null:
		var top_h := float(top_tex.get_height())
		var t_ov := TOP_EXT_OVERLAP_PX if top_h > 120.0 else 0.0
		var above_px := maxf(1.0, top_h - t_ov)
		mat.set_shader_parameter("has_top_ext", true)
		mat.set_shader_parameter("top_ext_tex", top_tex)
		mat.set_shader_parameter("top_ext_height_ratio", above_px / src_h)
		mat.set_shader_parameter("top_ext_overlap_ratio", t_ov / src_h)
	else:
		mat.set_shader_parameter("has_top_ext", false)
		mat.set_shader_parameter("top_ext_overlap_ratio", 0.0)


static func refresh_background_texture(bg: TextureRect) -> void:
	if bg == null or not bg.has_meta("_mobile_original_rect"):
		return
	var mat := bg.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("roof_eave", bg.texture != null and "roof" in bg.texture.resource_path)
	_bind_bottom_extension(mat, bg.texture)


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
			_bind_bottom_extension(existing, bg.texture)
			_sync_visible_uv(existing, bg.get_meta("_mobile_original_rect"), visible_world)
		return
	var base := Rect2(bg.position, bg.size)
	bg.set_meta("_mobile_original_rect", base)
	if bg.material != null:
		bg.set_meta("_mobile_original_material", bg.material)
	var mat := ShaderMaterial.new()
	mat.shader = EXTENSION_SHADER
	var expanded := base.size + EXTRA_TOP_LEFT + EXTRA_BOTTOM_RIGHT
	mat.set_shader_parameter("source_size", base.size)
	mat.set_shader_parameter("canvas_size", expanded)
	mat.set_shader_parameter("source_offset", EXTRA_TOP_LEFT)
	mat.set_shader_parameter("roof_eave", bg.texture != null and "roof" in bg.texture.resource_path)
	_bind_bottom_extension(mat, bg.texture)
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
