extends RefCounted

static func run(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	var saved_path := RunSaveService.active_save_path
	var saved_backup := RunSaveService.legacy_backup_path
	var base := "user://legacy_compat_test_%d" % Time.get_ticks_usec()
	RunSaveService.active_save_path = base + "_active.json"
	RunSaveService.legacy_backup_path = base + "_backup.json"
	var scene := "res://scenes/level_select.tscn"
	for mode: String in ["", "daily", "challenge"]:
		rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9123)
		rd.call("ensure_map_initialized")
		RunModifierHelper.set_mod(rd, "mode_id", mode)
		var saved := RunSaveService.save_run(rd, scene)
		rd.call("reset_run")
		var restored := RunSaveService.load_into_run_data(rd)
		r.call("_ok", saved and restored == scene and RunMetaHelper.get_mode_id(rd) == mode and int(rd.get("run_seed")) == 9123, "LC-1: ordinary active save round trip [" + mode + "]")
	RunSaveService.clear_save()
	var raw := JSON.stringify({"version": 1, "run_modifiers": {"secret_seed": {"id": "waterworld"}}, "run_seed": 789, "gold": 444})
	SaveStorageHelper.write_text_atomic(RunSaveService.active_save_path, raw, false)
	var before: int = int(rd.get("gold"))
	var result := RunSaveService.load_into_run_data(rd)
	var status := RunSaveService.get_legacy_status()
	RunSaveService.clear_save()
	var protected_save := not RunSaveService.save_run(rd, scene)
	var retained := FileAccess.get_file_as_string(RunSaveService.active_save_path) == raw
	var exact := FileAccess.get_file_as_string(RunSaveService.legacy_backup_path) == raw
	r.call("_ok", result.is_empty() and before == int(rd.get("gold")) and bool(status.get("legacy")) and bool(status.get("backed_up")) and protected_save and retained and exact, "LC-2: retired save blocked and byte-identical backup, no mutation or overwrite")
	var menu := Control.new(); menu.size = Vector2(1280, 720); r.add_child(menu)
	var started: Array[bool] = [false]
	var on_start := func() -> void: started[0] = true
	var notice := LegacyRunNotice.show_if_legacy(menu, on_start)
	var dialog := menu.get_node_or_null("RetiredRunDialog") as Control
	var notice_copy := false
	var keep: Button = null
	if dialog != null:
		for button: Node in dialog.find_children("*", "Button", true, false):
			notice_copy = notice_copy or "备份" in (button as Button).text
			if "保留旧档" in (button as Button).text: keep = button as Button
	var keep_found := keep != null
	if keep_found: keep.pressed.emit()
	await r.get_tree().process_frame
	r.call("_ok", notice and notice_copy and keep_found and not started[0] and FileAccess.get_file_as_string(RunSaveService.active_save_path) == raw, "LC-3: themed notice cancel preserves retired save")
	LegacyRunNotice.show_if_legacy(menu, on_start)
	dialog = menu.get_node_or_null("RetiredRunDialog") as Control
	var confirm: Button = null
	if dialog != null:
		for button: Node in dialog.find_children("*", "Button", true, false):
			if "清理进行中旧档" in (button as Button).text: confirm = button as Button
	if confirm != null: confirm.pressed.emit()
	r.call("_ok", started[0] and not RunSaveService.has_saved_run() and FileAccess.get_file_as_string(RunSaveService.legacy_backup_path) == raw, "LC-4: explicit dialog confirmation preserves backup and starts new run")
	menu.queue_free(); await r.get_tree().process_frame
	# A regular file as the parent directory makes the backup destination unwritable.
	var blocker := base + "_not_a_directory"
	var guard_file := FileAccess.open(blocker, FileAccess.WRITE)
	guard_file.store_string("block backup path"); guard_file.close()
	RunSaveService.legacy_backup_path = blocker + "/blocked.json"
	SaveStorageHelper.write_text_atomic(RunSaveService.active_save_path, raw, false)
	var fail_menu := Control.new(); fail_menu.size = Vector2(1280, 720); r.add_child(fail_menu)
	var fail_started: Array[bool] = [false]
	var fail_status := RunSaveService.get_legacy_status()
	LegacyRunNotice.show_if_legacy(fail_menu, func() -> void: fail_started[0] = true)
	var fail_dialog := fail_menu.get_node_or_null("RetiredRunDialog") as Control
	var destructive_available := false
	if fail_dialog != null:
		for button: Node in fail_dialog.find_children("*", "Button", true, false):
			destructive_available = destructive_available or "清理进行中旧档" in (button as Button).text
	var rejected_discard := not RunSaveService.discard_legacy_run()
	var rejected_resume := RunSaveService.load_into_run_data(rd).is_empty()
	r.call("_ok", bool(fail_status.get("legacy")) and not bool(fail_status.get("backed_up")) and fail_dialog != null and not destructive_available and rejected_discard and rejected_resume and not fail_started[0] and FileAccess.get_file_as_string(RunSaveService.active_save_path) == raw, "LC-8: backup failure hides destructive action and preserves exact original bytes")
	fail_menu.queue_free(); await r.get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(blocker))
	RunSaveService.legacy_backup_path = base + "_backup.json"
	RunSaveService.discard_legacy_run()
	var mode_only := {"version": 1, "run_modifiers": {"mode_id": "secret_seed"}}
	r.call("_ok", LegacyRunCompatService.is_legacy_data(mode_only) and LegacyRunCompatService.is_legacy_data({"mode_id": "secret_seed"}) and not LegacyRunCompatService.is_legacy_data({"run_modifiers": {"mode_id": "daily"}}), "LC-5: both legacy markers and unaffected normal modes")
	var rec := {"id": "old", "mode": "secret_seed", "secret_seed_id": "blood_moon", "seed_str": "DRACULA:123"}
	var old_history_path := RunHistoryService.history_path
	RunHistoryService.history_path = base + "_history.json"
	var records: Array[Dictionary] = [rec]
	RunHistoryService.save_records(records)
	var loaded := RunHistoryService.load_records()
	var h_ok := loaded.size() == 1 and loaded[0] == rec and "永夜血月" in LegacyRunCompatService.history_label(loaded[0]) and LegacyRunCompatService.is_legacy_record(loaded[0])
	var hb := VBoxContainer.new(); r.add_child(hb)
	RunHistoryDetailHelper.render_detail(hb, rec, {})
	r.call("_ok", h_ok and hb.find_child("ReplaySeedButton", true, false) == null and hb.find_child("CopySeedButton", true, false) != null, "LC-6: old history intact and replay disabled")
	hb.queue_free(); await r.get_tree().process_frame
	r.call("_ok", RunRngService.parse_seed("12345") == 12345 and RunRngService.parse_seed("SEED：12345") == 12345 and RunRngService.parse_seed("gardener") == RunRngService.parse_seed("GARDENER") and RunRngService.parse_seed("DRACULA") > 0, "LC-7: numeric and text seeds use ordinary parser")
	RunHistoryService.clear_records(); RunHistoryService.history_path = old_history_path
	SaveStorageHelper.remove_with_backup(RunSaveService.active_save_path)
	SaveStorageHelper.remove_with_backup(RunSaveService.legacy_backup_path)
	RunSaveService.active_save_path = saved_path; RunSaveService.legacy_backup_path = saved_backup
	rd.call("reset_run")
