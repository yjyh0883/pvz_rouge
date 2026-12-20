extends RefCounted
class_name BugReportExporter

## 运行时排障环境快照导出器（JSON + 可选截图 -> user://bug_reports/，零 Autoload 静态引用）

const EXPORT_DIR := "user://bug_reports"


static func collect_snapshot(tree: SceneTree) -> Dictionary:
	var cur_scene := tree.current_scene if tree != null else null
	var win_sz := DisplayServer.window_get_size()
	var meta := {
		"exported_at": Time.get_datetime_string_from_system(),
		"unix_time": int(Time.get_unix_time_from_system()),
		"engine_version": Engine.get_version_info().get("string", ""),
		"display_driver": DisplayServer.get_name(),
		"window_size": [win_sz.x, win_sz.y],
		"scene_path": cur_scene.scene_file_path if (cur_scene != null and is_instance_valid(cur_scene)) else "",
	}
	return {
		"meta": meta,
		"run": _collect_run_state(tree),
		"battle": _collect_battle_state(tree),
		"recent_events": BattleEventRing.snapshot(),
	}


static func _collect_run_state(tree: SceneTree) -> Dictionary:
	var rd := tree.root.get_node_or_null("RunData") if (tree != null and tree.root != null) else null
	if rd == null:
		return {}
	var seed_v := int(rd.get("run_seed"))
	var deck_out: Array[Dictionary] = []
	var raw_deck: Variant = rd.get("deck")
	if raw_deck is Array:
		for dv in (raw_deck as Array):
			if dv is Dictionary:
				var d := dv as Dictionary
				deck_out.append({
					"plant_id": str(d.get("plant_id", "")),
					"star": int(d.get("star", 1)),
					"inscription": str(d.get("inscription", "")),
				})
	var mods := RunModifierHelper.get_mods(rd)
	return {
		"run_seed": seed_v,
		"seed_code": RunRngService.format_seed(seed_v) if seed_v > 0 else "",
		"selected_brain_id": str(rd.get("selected_brain_id")),
		"selected_hero_id": str(rd.get("selected_hero_id")),
		"selected_theme_id": str(rd.get("selected_theme_id")),
		"difficulty_id": str(rd.get("difficulty_id")),
		"ascension": int(mods.get("ascension", 0)),
		"current_act": int(rd.get("current_act")),
		"current_wave": int(rd.get("current_wave")),
		"max_waves": int(rd.get("max_waves")),
		"run_lives": int(rd.get("run_lives")),
		"gold": int(rd.get("gold")),
		"player_level": int(rd.get("player_level")),
		"card_slots": int(rd.get("card_slots")),
		"damaged_mower_rows": rd.get("damaged_mower_rows"),
		"boss_relics": rd.get("boss_relics"),
		"owned_items": rd.get("owned_items"),
		"deck": deck_out,
		"brain_state": rd.get("brain_state"),
		"act_boss_id": str(mods.get("act_boss_id", "")),
		"seen_bosses": mods.get("seen_bosses", []),
		"travel_active": TravelRunService.is_active(rd),
	}


static func _collect_battle_state(tree: SceneTree) -> Dictionary:
	var gm := tree.get_first_node_in_group("game_manager") if tree != null else null
	if gm == null or not is_instance_valid(gm):
		return {}
	var env := gm.get("environment_controller") as Node
	var sp := gm.get("zombie_spawner") as Node
	var grid := gm.get("grid_manager") as Node

	var plants: Array[Dictionary] = []
	if grid != null and grid.get("cells") is Array:
		for cv in (grid.get("cells") as Array):
			var c := cv as Node
			if c == null or not is_instance_valid(c): continue
			var gp := c.get("grid_pos") as Vector2i
			for slot_pair in [["main", c.get("current_plant")], ["shell", c.get("shell_plant")], ["carrier", c.get("carrier_plant")]]:
				var pn := slot_pair[1] as Node
				if pn != null and is_instance_valid(pn) and bool(pn.get("is_active")):
					var pd := pn.get("plant_data") as Resource
					plants.append({
						"col": gp.x, "row": gp.y, "slot": str(slot_pair[0]),
						"plant_id": str(pd.get("plant_id")) if pd != null else "",
						"star": int(pn.get("star_level")),
						"hp": roundf(float(pn.get("current_health"))),
					})

	var zombies: Array[Dictionary] = []
	for zv in tree.get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")): continue
		var zd := z.get("zombie_data") as Resource
		zombies.append({
			"row": int(z.get("row")), "x": roundf(z.position.x),
			"zombie_id": str(zd.get("zombie_id")) if zd != null else "",
			"hp": roundf(float(z.get("current_health"))),
			"armor": roundf(float(z.get("current_armor_health"))),
			"is_boss": bool(z.get("is_boss")),
			"affix": str(z.get("affix_id")),
			"slowed": bool(z.get("is_slowed")),
			"stunned": bool(z.get("is_stunned")),
			"eating": bool(z.get("is_eating")),
		})

	var q_preview: Array[String] = []
	var q_size := 0
	if sp != null and sp.get("spawn_queue") is Array:
		var q := sp.get("spawn_queue") as Array
		q_size = q.size()
		for i in range(mini(10, q.size())):
			var e: Variant = q[i]
			q_preview.append(str((e as Dictionary).get("id", "")) if e is Dictionary else str(e))

	return {
		"game_state": int(gm.get("game_state")),
		"current_sun": int(gm.get("current_sun")),
		"lives": int(gm.get("lives")),
		"env": {
			"time_of_day": str(env.get("time_of_day")) if env != null else "",
			"primary": str(env.get("current_primary")) if env != null else "",
			"secondary": str(env.get("current_secondary")) if env != null else "",
		},
		"spawner": {
			"wave": int(sp.get("current_wave")) if sp != null else 0,
			"total": int(sp.get("total_spawn_count")) if sp != null else 0,
			"spawned": int(sp.get("spawned_count")) if sp != null else 0,
			"queue_len": q_size,
			"queue_head": q_preview,
		},
		"plants": plants,
		"zombies": zombies,
	}


static func export_snapshot(tree: SceneTree, save_screenshot: bool = true) -> Dictionary:
	if tree == null:
		return {"ok": false}
	var abs_dir := ProjectSettings.globalize_path(EXPORT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var stamp := "%s_%03d" % [Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"), Time.get_ticks_msec() % 1000]
	var json_path := "%s/env_%s.json" % [EXPORT_DIR, stamp]
	var snap := collect_snapshot(tree)
	var f := FileAccess.open(json_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "json_path": json_path}
	f.store_string(JSON.stringify(snap, "\t"))
	f.close()

	var png_path := ""
	if save_screenshot and DisplayServer.get_name() != "headless" and tree.root != null:
		var tex := tree.root.get_texture()
		if tex != null:
			var img := tex.get_image()
			if img != null:
				var p_cand := "%s/env_%s.png" % [EXPORT_DIR, stamp]
				if img.save_png(p_cand) == OK:
					png_path = p_cand

	return {
		"ok": true,
		"json_path": json_path,
		"abs_json_path": ProjectSettings.globalize_path(json_path),
		"png_path": png_path,
		"snapshot": snap,
	}


static func export_and_notify(tree: SceneTree) -> Dictionary:
	var res := export_snapshot(tree, true)
	if not bool(res.get("ok", false)):
		return res
	var abs_p := str(res.get("abs_json_path", ""))
	if DisplayServer.get_name() != "headless" and abs_p != "":
		DisplayServer.clipboard_set(abs_p)
	var gm := tree.get_first_node_in_group("game_manager")
	if gm != null and gm.get("hud") != null and (gm.get("hud") as Node).has_method("show_toast"):
		(gm.get("hud") as Node).call("show_toast", "已导出排障快照（路径已复制）", Color(0.45, 0.96, 0.65))
	elif DisplayServer.get_name() != "headless" and tree.root != null:
		_show_root_banner(tree.root, "已导出排障快照：%s（路径已复制）" % abs_p.get_file())
	return res


static func _show_root_banner(root: Window, msg: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	var lbl := Label.new()
	lbl.text = msg
	lbl.position = Vector2(340, 18); lbl.size = Vector2(600, 34)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.55, 0.98, 0.68))
	lbl.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.08, 0.12, 0.09, 0.94), Color(0.42, 0.88, 0.56)))
	layer.add_child(lbl)
	root.add_child(layer)
	var tw := layer.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(2.4)
	tw.tween_callback(layer.queue_free)
