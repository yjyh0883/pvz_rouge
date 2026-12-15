extends SceneTree

## Offscreen Godot GPU spritesheet baker: reads tools/_reanim_bake_manifest.json
## and renders crisp multi-row spritesheets + sheet.json into assets/zombies/<id>/

const MANIFEST_PATH := "res://tools/_reanim_bake_manifest.json"
var _tex_cache: Dictionary = {}


class _SheetCanvas extends Node2D:
	var job: Dictionary = {}
	var tex_cache: Dictionary = {}

	func _draw() -> void:
		var cw := int(job.get("cell_w", 128))
		var ch := int(job.get("cell_h", 128))
		var ox := float(job.get("ox", 0.0))
		var oy := float(job.get("oy", 0.0))
		var anims: Array = job.get("animations", [])
		for anim_v: Variant in anims:
			var anim: Dictionary = anim_v as Dictionary
			var r_idx := int(anim.get("row", 0))
			var frames: Array = anim.get("frames", [])
			for c_idx: int in range(frames.size()):
				var cell_x0 := float(c_idx * cw)
				var cell_y0 := float(r_idx * ch)
				var layers: Array = frames[c_idx] as Array
				for ly_v: Variant in layers:
					var ly: Dictionary = ly_v as Dictionary
					var p := str(ly.get("path", ""))
					var tex: Texture2D = tex_cache.get(p, null) as Texture2D
					if tex == null:
						continue
					var kx := deg_to_rad(float(ly.get("kx", 0.0)))
					var ky := deg_to_rad(float(ly.get("ky", 0.0)))
					var sx := float(ly.get("sx", 1.0))
					var sy := float(ly.get("sy", 1.0))
					var px := float(ly.get("x", 0.0))
					var py := float(ly.get("y", 0.0))
					var alpha := clampf(float(ly.get("a", 1.0)), 0.0, 1.0)
					var xform := Transform2D(
						Vector2(cos(kx) * sx, sin(kx) * sx),
						Vector2(-sin(ky) * sy, cos(ky) * sy),
						Vector2(cell_x0 + ox + px, cell_y0 + oy + py)
					)
					draw_set_transform_matrix(xform)
					draw_texture(tex, Vector2.ZERO, Color(1.0, 1.0, 1.0, alpha))
		draw_set_transform_matrix(Transform2D.IDENTITY)


func _initialize() -> void:
	_run_bake.call_deferred()


func _load_abs_texture(abs_path: String) -> Texture2D:
	if _tex_cache.has(abs_path):
		return _tex_cache[abs_path] as Texture2D
	var img := Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		push_error("Failed to load part PNG: " + abs_path)
		return null
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[abs_path] = tex
	return tex


func _run_bake() -> void:
	var raw_json := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(raw_json)
	if not (parsed is Array):
		push_error("Invalid bake manifest: " + MANIFEST_PATH)
		quit(1)
		return

	var jobs: Array = parsed as Array
	for j_v: Variant in jobs:
		var job: Dictionary = j_v as Dictionary
		var anims: Array = job.get("animations", [])
		for a_v: Variant in anims:
			for fr_v: Variant in ((a_v as Dictionary).get("frames", []) as Array):
				for ly_v: Variant in (fr_v as Array):
					var p := str((ly_v as Dictionary).get("path", ""))
					if p != "":
						_load_abs_texture(p)

	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)

	var canvas := _SheetCanvas.new()
	canvas.tex_cache = _tex_cache
	vp.add_child(canvas)

	for j_v: Variant in jobs:
		var job: Dictionary = j_v as Dictionary
		var zid := str(job.get("zombie_id", ""))
		var out_dir := str(job.get("out_dir", ""))
		var cw := int(job.get("cell_w", 128))
		var ch := int(job.get("cell_h", 128))
		var cols := int(job.get("cols", 1))
		var rows_cnt := int(job.get("rows_count", 1))
		var sw := cw * cols
		var sh := ch * rows_cnt

		DirAccess.make_dir_recursive_absolute(out_dir)
		vp.size = Vector2i(sw, sh)
		canvas.job = job
		canvas.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		await process_frame

		var img := vp.get_texture().get_image()
		if img == null or img.is_empty():
			push_error("Rendered empty image for " + zid)
			quit(1)
			return
		var sheet_path := out_dir + "/sheet.png"
		var save_err := img.save_png(sheet_path)

		var meta_anims: Array = []
		for a_v: Variant in (job.get("animations", []) as Array):
			var a: Dictionary = a_v as Dictionary
			meta_anims.append({
				"name": str(a.get("name", "walk")),
				"row": int(a.get("row", 0)),
				"count": (a.get("frames", []) as Array).size(),
				"fps": float(a.get("fps", 12.0)),
				"loop": bool(a.get("loop", true)),
			})
		var meta := {
			"zombie_id": zid,
			"cell_w": cw,
			"cell_h": ch,
			"pos": job.get("pos", [-12.0, -16.0]),
			"scale": job.get("scale", [0.78, 0.78]),
			"animations": meta_anims,
		}
		var jf := FileAccess.open(out_dir + "/sheet.json", FileAccess.WRITE)
		jf.store_string(JSON.stringify(meta, "\t"))
		jf.close()
		print("[BAKE] %-16s %dx%d (%d rows) save=%d" % [zid, sw, sh, rows_cnt, save_err])

	print("All zombie spritesheets baked successfully.")
	quit(0)
