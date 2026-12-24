extends Node2D
class_name ZombossReanimPlayer

## 原版 PvZ1 PopCap .reanim 轨道播放器（僵王机甲/驾驶舱/冰火球共用，零 Autoload 静态引用）
## 支持 60FPS 仿射插值、三阶战损、冰/火 ADD 平滑发光通道、后臂砸车对齐与驾驶舱矩阵挂载。

const PARTS_DIR := "res://assets/zombies/dr_zomboss/parts/"
const DAMAGE_SWAPS := {
	"zombie_boss_head": "zombie_boss_head_damage",
	"zombie_boss_jaw": "zombie_boss_jaw_damage",
	"zombie_boss_foot": "zombie_boss_foot_damage",
	"zombie_boss_outerarm_hand": "zombie_boss_outerarm_hand_damage",
	"zombie_boss_outerarm_thumb1": "zombie_boss_outerarm_thumb_damage",
	"zombie_boss_outerarm_thumb2": "zombie_boss_outerarm_thumb_damage",
}
const ADD_TRACKS := {
	"additive": true, "superglow": true, "ice_highlight": true,
}

static var _json_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

var json_path: String = ""
var current_anim: String = ""
var frame_f: float = 0.0
var fps_scale: float = 1.0
var loop_anim: bool = false
var playing: bool = false
var manual_tick: bool = false
var damage_stage: int = 0
var glow_mode: String = "none"
var rv_damaged: bool = false
var back_arm_offset: Vector2 = Vector2.ZERO
var driver_player: ZombossReanimPlayer = null
var driver_offset: Vector2 = Vector2(36.0, -48.0)
var driver_scale: Vector2 = Vector2(0.95, 0.95)
var hide_tracks: Dictionary = {}
var render_scale: Vector2 = Vector2(1.24, 1.28)
var _data: Dictionary = {}
var _fps: float = 12.0
var _blend_from: Dictionary = {}
var _blend_left: float = 0.0
var _blend_duration: float = 0.0
var _add_layer: _AddLayer = null


class _AddLayer extends Node2D:
	var owner_player: ZombossReanimPlayer = null
	func _draw() -> void:
		if DisplayServer.get_name() == "headless" or owner_player == null or not is_instance_valid(owner_player): return
		var root_xf := Transform2D(Vector2(owner_player.render_scale.x, 0.0), Vector2(0.0, owner_player.render_scale.y), Vector2.ZERO)
		owner_player.draw_into(self, root_xf, Color.WHITE, 1)
		draw_set_transform_matrix(Transform2D.IDENTITY)


func _ready() -> void:
	_add_layer = _AddLayer.new()
	_add_layer.name = "AdditiveGlowLayer"
	_add_layer.owner_player = self
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_add_layer.material = mat
	add_child(_add_layer)


func _exit_tree() -> void:
	if _add_layer != null and is_instance_valid(_add_layer): _add_layer.owner_player = null
	_add_layer = null


func _request_redraw() -> void:
	if DisplayServer.get_name() == "headless": return
	queue_redraw()
	if _add_layer != null and is_instance_valid(_add_layer): _add_layer.queue_redraw()


static func _is_back_arm_track(track_name: String) -> bool:
	return track_name.begins_with("Boss_innerarm_") or track_name.begins_with("Boss_RV")


static func load_part_texture(stem: String) -> Texture2D:
	if stem == "": return null
	if _tex_cache.has(stem): return _tex_cache[stem] as Texture2D
	var path := PARTS_DIR + stem + ".png"
	if not ResourceLoader.exists(path): return null
	var tex := load(path) as Texture2D
	_tex_cache[stem] = tex
	return tex


static func load_json_data(path: String) -> Dictionary:
	if _json_cache.has(path): return _json_cache[path] as Dictionary
	if not FileAccess.file_exists(path) and not ResourceLoader.exists(path): return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var out: Dictionary = parsed as Dictionary if parsed is Dictionary else {}
	_json_cache[path] = out
	return out


func load_reanim(path: String) -> bool:
	json_path = path; _data = load_json_data(path); _fps = float(_data.get("fps", 12.0))
	current_anim = ""; frame_f = 0.0; playing = false
	return not _data.is_empty()


func has_anim(anim_name: String) -> bool:
	return (_data.get("animations", {}) as Dictionary).has(anim_name)


func get_anim_length(anim_name: String = "") -> int:
	var target := current_anim if anim_name == "" else anim_name
	var anims: Dictionary = _data.get("animations", {}) as Dictionary
	return int((anims[target] as Dictionary).get("len", 0)) if anims.has(target) else 0


func play_anim(anim_name: String, loop: bool = false, rate: float = 1.0, blend_sec: float = 0.0) -> void:
	if not has_anim(anim_name): return
	_blend_from.clear(); _blend_left = maxf(0.0, blend_sec); _blend_duration = _blend_left
	if _blend_left > 0.0 and current_anim != "":
		var prev: Dictionary = (_data.get("animations", {}) as Dictionary).get(current_anim, {})
		for tr: Dictionary in prev.get("tracks", []):
			_blend_from[str(tr.get("name", ""))] = _eval_track_frame(tr.get("frames", []) as Array, frame_f)
	current_anim = anim_name; frame_f = 0.0; loop_anim = loop; fps_scale = rate; playing = true
	_request_redraw()


func advance_time(delta: float) -> void:
	if _blend_left > 0.0:
		_blend_left = maxf(0.0, _blend_left - delta)
		if _blend_left <= 0.0: _blend_from.clear()
	if not playing or current_anim == "": return
	var ln := get_anim_length(current_anim)
	if ln <= 1: return
	frame_f += delta * _fps * fps_scale
	if frame_f >= float(ln - 1):
		if loop_anim: frame_f = fposmod(frame_f, float(ln))
		else: frame_f = float(ln - 1); playing = false
	_request_redraw()


func _process(delta: float) -> void:
	if manual_tick: return
	advance_time(delta)
	if driver_player != null: driver_player.advance_time(delta)


func is_anim_finished() -> bool:
	var ln := get_anim_length(current_anim)
	return (not loop_anim) and ((not playing) or frame_f >= float(maxi(0, ln - 1)) - 0.01)


func get_anim_progress() -> float:
	var ln := get_anim_length(current_anim)
	return 1.0 if ln <= 1 else clampf(frame_f / float(ln - 1), 0.0, 1.0)


func set_damage_stage(stage: int) -> void:
	damage_stage = clampi(stage, 0, 2); _request_redraw()


func set_glow_mode(mode: String) -> void:
	glow_mode = mode; _request_redraw()


func _eval_track_frame(frames: Array, f_val: float) -> Dictionary:
	var cnt := frames.size()
	if cnt <= 0: return {"vis": false}
	var clamped := clampf(f_val, 0.0, float(cnt - 1))
	var i0 := clampi(floori(clamped), 0, cnt - 1); var i1 := mini(i0 + 1, cnt - 1)
	var t := clamped - float(i0)
	var a0: Array = frames[i0] as Array; var a1: Array = frames[i1] as Array
	if int(a0[6]) < 0: return {"vis": false}
	if int(a1[6]) < 0: t = 0.0
	var x := lerpf(float(a0[0]), float(a1[0]), t); var y := lerpf(float(a0[1]), float(a1[1]), t)
	var kx0 := float(a0[2]); var ky0 := float(a0[3])
	var kx := deg_to_rad(kx0 + (fposmod(float(a1[2]) - kx0 + 180.0, 360.0) - 180.0) * t)
	var ky := deg_to_rad(ky0 + (fposmod(float(a1[3]) - ky0 + 180.0, 360.0) - 180.0) * t)
	var sx := lerpf(float(a0[4]), float(a1[4]), t); var sy := lerpf(float(a0[5]), float(a1[5]), t)
	var al := clampf(lerpf(float(a0[7]), float(a1[7]), t), 0.0, 1.0); var stem := str(a0[8])
	return {"vis": al > 0.005 and stem != "", "xform": Transform2D(Vector2(cos(kx) * sx, sin(kx) * sx), Vector2(-sin(ky) * sy, cos(ky) * sy), Vector2(x, y)), "alpha": al, "stem": stem}


func _sample_track(track: Dictionary) -> Dictionary:
	var ev := _eval_track_frame(track.get("frames", []) as Array, frame_f)
	if _blend_left <= 0.0: return ev
	var old: Dictionary = _blend_from.get(str(track.get("name", "")), {})
	var t := 1.0 - _blend_left / maxf(0.001, _blend_duration)
	if bool(old.get("vis", false)) and bool(ev.get("vis", false)):
		ev["xform"] = (old["xform"] as Transform2D).interpolate_with(ev["xform"] as Transform2D, t)
		ev["alpha"] = lerpf(float(old["alpha"]), float(ev["alpha"]), t)
	elif bool(old.get("vis", false)):
		ev = old.duplicate(); ev["alpha"] = float(old["alpha"]) * (1.0 - t)
	elif bool(ev.get("vis", false)):
		ev["alpha"] = float(ev["alpha"]) * t
	return ev


func _resolve_img_stem(track_name: String, base_stem: String) -> String:
	if hide_tracks.has(track_name): return ""
	if track_name == "Boss_eyeglow" or track_name == "Boss_mouthglow": return ""
	if track_name == "Boss_eyeglow_red" or track_name == "Boss_mouthglow_red":
		if glow_mode == "ice": return "zombie_boss_eyeglow_blue" if track_name == "Boss_eyeglow_red" else "zombie_boss_mouthglow_blue"
		if glow_mode == "fire": return "zombie_boss_eyeglow_red" if track_name == "Boss_eyeglow_red" else "zombie_boss_mouthglow_red"
		return ""
	if rv_damaged and base_stem == "zombie_boss_rv": return "zombie_boss_rv2"
	if damage_stage >= 1 and DAMAGE_SWAPS.has(base_stem):
		var sw := str(DAMAGE_SWAPS[base_stem]) + str(damage_stage)
		if load_part_texture(sw) != null: return sw
	return base_stem


func draw_into(target: CanvasItem, parent_xform: Transform2D, tint: Color = Color.WHITE, pass_mode: int = -1, flag_filter: int = 0) -> void:
	if current_anim == "" or _data.is_empty(): return
	var anims: Dictionary = _data.get("animations", {}) as Dictionary
	var tracks: Array = (anims.get(current_anim, {}) as Dictionary).get("tracks", []) as Array
	var cached_drv_xf := Transform2D.IDENTITY; var has_drv_xf := false
	for tr_v: Variant in tracks:
		var tr: Dictionary = tr_v as Dictionary; var tname := str(tr.get("name", ""))
		var is_add := ADD_TRACKS.has(tname)
		if (pass_mode == 0 and is_add) or (pass_mode == 1 and not is_add): continue
		var is_flag := tname in ["flag", "flagpole"]
		if (flag_filter == 1 and is_flag) or (flag_filter == 2 and not is_flag): continue
		var ev := _sample_track(tr)
		if not bool(ev.get("vis", false)): continue
		var p_xf := parent_xform * Transform2D(0.0, back_arm_offset) if (back_arm_offset != Vector2.ZERO and _is_back_arm_track(tname)) else parent_xform
		var world_xf: Transform2D = p_xf * (ev["xform"] as Transform2D)
		var stem := _resolve_img_stem(tname, str(ev["stem"]))
		if stem != "":
			var tex := load_part_texture(stem)
			if tex != null:
				target.draw_set_transform_matrix(world_xf)
				target.draw_texture(tex, Vector2.ZERO, Color(tint.r, tint.g, tint.b, tint.a * float(ev["alpha"])))
		if pass_mode != 1 and tname == "Boss_head2" and driver_player != null:
			cached_drv_xf = world_xf * Transform2D(Vector2(driver_scale.x, 0.0), Vector2(0.0, driver_scale.y), driver_offset)
			has_drv_xf = true
			driver_player.draw_into(target, cached_drv_xf, tint, pass_mode, 1)
	if pass_mode != 1 and has_drv_xf and driver_player != null and driver_player.current_anim in ["anim_flag", "anim_flag_loop"]:
		driver_player.draw_into(target, cached_drv_xf, tint, pass_mode, 2)


func _draw() -> void:
	if DisplayServer.get_name() == "headless": return
	var root_xf := Transform2D(Vector2(render_scale.x, 0.0), Vector2(0.0, render_scale.y), Vector2.ZERO)
	draw_into(self, root_xf, Color.WHITE, 0)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func get_track_world_pos(track_name: String) -> Vector2:
	if current_anim == "" or _data.is_empty(): return global_position
	var anim_d: Dictionary = (_data.get("animations", {}) as Dictionary).get(current_anim, {}) as Dictionary
	for tr_v: Variant in (anim_d.get("tracks", []) as Array):
		var tr: Dictionary = tr_v as Dictionary
		if str(tr.get("name", "")) != track_name: continue
		var ev := _sample_track(tr)
		if not bool(ev.get("vis", false)): continue
		var tex := load_part_texture(str(ev["stem"]))
		var center := tex.get_size() * 0.5 if tex != null else Vector2.ZERO
		var root_xf := Transform2D(Vector2(render_scale.x, 0.0), Vector2(0.0, render_scale.y), Vector2.ZERO)
		if back_arm_offset != Vector2.ZERO and _is_back_arm_track(track_name):
			root_xf = root_xf * Transform2D(0.0, back_arm_offset)
		return to_global((root_xf * (ev["xform"] as Transform2D)) * center)
	return global_position


func dispose() -> void:
	if _add_layer != null and is_instance_valid(_add_layer): _add_layer.owner_player = null
	_add_layer = null
	if driver_player != null:
		var dp := driver_player; driver_player = null; dp.dispose()
		if is_instance_valid(dp) and dp.get_parent() == null: dp.free()
	_data = {}; playing = false
