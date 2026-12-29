extends Node

## Android 设备分辨率离屏截图 + UI 体检数据采集器
## 非 headless 模式下以小窗口运行在屏外，使用精确 SubViewport 渲染 2000x909 等任意设备分辨率

const AndroidUiAuditor = preload("res://tools/android_board/android_ui_auditor.gd")
const AndroidSceneScenarios = preload("res://tools/android_board/android_scene_scenarios.gd")

const EXTRA_SAVE_PATHS: Array[String] = [
	"user://pvz_active_run.json",
	"user://pvz_travel_run.json",
	"user://pvz_travel_records.cfg",
]

var _res_w: int = 2000
var _res_h: int = 909
var _safe_left: float = 80.0
var _safe_top: float = 0.0
var _safe_right: float = 0.0
var _safe_bottom: float = 0.0
var _font_preset: String = "large"
var _out_dir: String = "tmp/android_board"
var _only_ids: Array[String] = []

var _save_existed: bool = false
var _save_backup: PackedByteArray = PackedByteArray()
var _extra_backups: Dictionary = {}


func _ready() -> void:
	name = "CaptureAndroidScreens"
	_parse_args()
	DisplayServer.window_set_position(Vector2i(4000, -4000))
	DisplayServer.window_set_size(Vector2i(320, 180))
	AudioServer.set_bus_mute(0, true)
	RunTelemetryService.enabled = false
	RunHistoryService.enabled = false
	get_tree().current_scene = null

	await get_tree().process_frame
	await get_tree().process_frame

	_backup_saves()
	UnlockService.bypass_for_test = true

	var logical_w: int = int(round(float(_res_w) * 720.0 / float(_res_h)))
	var logical_h: int = 720
	var logical_sz: Vector2 = Vector2(float(logical_w), float(logical_h))
	var safe_margins: Dictionary = {
		"left": _safe_left,
		"top": _safe_top,
		"right": _safe_right,
		"bottom": _safe_bottom,
	}

	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(_safe_left, _safe_top, _safe_right, _safe_bottom)
	DisplayAdaptService._loaded = true
	DisplayAdaptService._cfg = {
		"fit_mode": "expand",
		"stretch_x": 1.0,
		"stretch_y": 1.0,
		"safe_margin_x": 0.0,
		"safe_margin_y": 0.0,
		"hud_scale": 1.0,
		"font_preset": _font_preset,
	}

	var sub_vp: SubViewport = SubViewport.new()
	sub_vp.name = "AndroidSimViewport"
	sub_vp.size = Vector2i(_res_w, _res_h)
	sub_vp.size_2d_override = Vector2i(logical_w, logical_h)
	sub_vp.size_2d_override_stretch = true
	sub_vp.transparent_bg = false
	sub_vp.gui_embed_subwindows = true
	sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub_vp)

	var abs_out: String = _out_dir if _out_dir.is_absolute_path() else ProjectSettings.globalize_path("res://" + _out_dir)
	var shots_dir: String = abs_out.path_join("shots")
	DirAccess.make_dir_recursive_absolute(shots_dir)

	var rd: Node = get_node("/root/RunData")
	var dr: Node = get_node("/root/DataRegistry")
	var results: Array[Dictionary] = []
	var all_specs: Array[Dictionary] = AndroidSceneScenarios.get_all_scenarios()

	for spec: Dictionary in all_specs:
		var sid: String = str(spec["id"])
		if not _only_ids.is_empty() and not (sid in _only_ids):
			continue
		print("[android_board] capturing %s (%s)..." % [sid, str(spec["title"])])
		var meta: Dictionary = await AndroidSceneScenarios.run_scenario(spec, sub_vp, get_tree(), rd, dr)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw

		var img: Image = sub_vp.get_texture().get_image()
		if img == null or img.get_width() != _res_w or img.get_height() != _res_h:
			var got_sz: String = "null" if img == null else ("%dx%d" % [img.get_width(), img.get_height()])
			push_error("[android_board] capture mismatch for %s: expected %dx%d got %s" % [sid, _res_w, _res_h, got_sz])
		else:
			var png_path: String = shots_dir.path_join(sid + ".png")
			var err: Error = img.save_png(png_path)
			if err != OK:
				push_error("[android_board] save_png failed for %s: err=%d" % [sid, err])

		var audit: Dictionary = AndroidUiAuditor.audit_viewport(sub_vp, logical_sz, safe_margins, bool(meta.get("skip_world", false)))
		var sum: Dictionary = audit["summary"] as Dictionary
		print("  -> min_font=%d small=%d overlap=%d oob=%d safe=%d clip=%d" % [
			int(sum["min_font_size"]),
			int(sum["font_small_count"]),
			int(sum["overlap_count"]),
			int(sum["out_of_bounds_count"]),
			int(sum["safe_area_count"]),
			int(sum["text_clip_count"]),
		])
		results.append({
			"id": sid,
			"category": str(spec["category"]),
			"title": str(spec["title"]),
			"ref_note": str(spec["ref_note"]),
			"image": "shots/" + sid + ".png",
			"audit": audit,
		})
		await AndroidSceneScenarios.cleanup_subvp(sub_vp, get_tree())

	var manifest: Dictionary = {
		"device": {
			"resolution": [_res_w, _res_h],
			"logical_size": [logical_w, logical_h],
			"aspect_ratio": snappedf(float(_res_w) / float(_res_h), 0.0001),
			"pixel_scale": snappedf(float(_res_h) / float(logical_h), 0.0001),
			"safe_margins": safe_margins,
			"font_preset": _font_preset,
			"font_scale": snappedf(DisplayAdaptService.get_font_scale(), 0.01),
			"generated_at": Time.get_datetime_string_from_system(false, true),
		},
		"screens": results,
	}
	var mf: FileAccess = FileAccess.open(abs_out.path_join("manifest.json"), FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify(manifest, "\t"))
		mf.close()
	else:
		push_error("[android_board] failed to write manifest.json")

	sub_vp.queue_free()
	await get_tree().process_frame
	_restore_saves()
	PlatformProfile.reset_override()
	DisplayAdaptService.reload_cache()
	UnlockService.bypass_for_test = false
	rd.call("reset_run")
	await get_tree().process_frame
	await get_tree().process_frame
	print("[android_board] DONE count=%d out=%s" % [results.size(), abs_out])
	get_tree().quit(0)


func _parse_args() -> void:
	for raw_arg: String in OS.get_cmdline_user_args():
		if raw_arg.begins_with("--out="):
			_out_dir = raw_arg.substr(6).strip_edges()
		elif raw_arg.begins_with("--res="):
			var parts: PackedStringArray = raw_arg.substr(6).split("x")
			if parts.size() == 2:
				_res_w = maxi(320, int(parts[0]))
				_res_h = maxi(240, int(parts[1]))
		elif raw_arg.begins_with("--safe-left="):
			_safe_left = maxf(0.0, float(raw_arg.substr(12)))
		elif raw_arg.begins_with("--safe-top="):
			_safe_top = maxf(0.0, float(raw_arg.substr(11)))
		elif raw_arg.begins_with("--safe-right="):
			_safe_right = maxf(0.0, float(raw_arg.substr(13)))
		elif raw_arg.begins_with("--safe-bottom="):
			_safe_bottom = maxf(0.0, float(raw_arg.substr(14)))
		elif raw_arg.begins_with("--font-preset="):
			_font_preset = raw_arg.substr(14).strip_edges()
		elif raw_arg.begins_with("--only="):
			for tok: String in raw_arg.substr(7).split(",", false):
				var clean: String = tok.strip_edges()
				if clean != "":
					_only_ids.append(clean)


func _backup_saves() -> void:
	_save_existed = FileAccess.file_exists(SaveService.SAVE_PATH)
	if _save_existed:
		_save_backup = FileAccess.get_file_as_bytes(SaveService.SAVE_PATH)
	_extra_backups.clear()
	var paths: Array[String] = EXTRA_SAVE_PATHS.duplicate()
	paths.append(ZombieNaturalPool.CONFIG_PATH)
	paths.append(RunHistoryService.DEFAULT_PATH)
	paths.append(IZombieSaveService.SAVE_FILE)
	paths.append(IZombieSaveService.SAVE_FILE + ".tmp")
	for p: String in paths:
		if FileAccess.file_exists(p):
			_extra_backups[p] = FileAccess.get_file_as_bytes(p)


func _restore_saves() -> void:
	if _save_existed:
		var f: FileAccess = FileAccess.open(SaveService.SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_save_backup)
			f.close()
	elif FileAccess.file_exists(SaveService.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))
	var paths: Array[String] = EXTRA_SAVE_PATHS.duplicate()
	paths.append(ZombieNaturalPool.CONFIG_PATH)
	paths.append(RunHistoryService.DEFAULT_PATH)
	paths.append(IZombieSaveService.SAVE_FILE)
	paths.append(IZombieSaveService.SAVE_FILE + ".tmp")
	for p: String in paths:
		if _extra_backups.has(p):
			var ef: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if ef != null:
				ef.store_buffer(_extra_backups[p] as PackedByteArray)
				ef.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
