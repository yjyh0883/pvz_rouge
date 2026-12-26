extends RefCounted

## 手机端存档备份、校验、多槽位、切后台自动落盘与 UI 回归测试（MS-1 ~ MS-6）
## 全程快照并还原真实 user:// 文件，使用独立测试槽位目录，零污染开发者存档。


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func _snapshot_managed() -> Dictionary:
	var snap: Dictionary = {}
	for k_v: Variant in MobileSaveBundleService.MANAGED_FILES:
		var p := str(MobileSaveBundleService.MANAGED_FILES[str(k_v)])
		snap[p] = FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else null
		snap[p + ".bak"] = FileAccess.get_file_as_string(p + ".bak") if FileAccess.file_exists(p + ".bak") else null
	return snap


static func _restore_managed(snap: Dictionary, tree: SceneTree) -> void:
	for p_v: Variant in snap:
		var p := str(p_v)
		var val: Variant = snap[p_v]
		if val == null:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		else:
			SaveStorageHelper.ensure_parent_dir(p)
			var f := FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(val))
				f.close()
	MobileSaveBundleService.reload_all_runtime_caches(tree)


static func _remove_dir_recursive(user_dir: String) -> void:
	var abs_d := ProjectSettings.globalize_path(user_dir)
	var d := DirAccess.open(user_dir)
	if d == null:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not d.current_is_dir():
			DirAccess.remove_absolute(abs_d.path_join(fn))
		fn = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(abs_d)


static func run(r: Node) -> void:
	print("\n---------- MS. 手机端存档与跨端迁移回归 ----------")
	var tree := r.get_tree()
	var rd := r.get_node("/root/RunData")
	var old_slots_dir := MobileSaveBundleService.slots_dir
	var test_slots_dir := "user://_test_mobile_save_slots"
	var test_export_file := "user://_test_mobile_export.json"
	var snap := _snapshot_managed()
	var unlock_snap := UnlockService.snapshot_state()
	var prev_isolate := UnlockService.test_isolate_disk

	MobileSaveBundleService.slots_dir = test_slots_dir
	UnlockService.test_isolate_disk = false

	_test_ms1_atomic_and_backup(r)
	_test_ms2_bundle_export_import_and_tamper(r, tree, rd, test_export_file)
	_test_ms3_save_code_roundtrip(r, tree)
	_test_ms4_slots_and_pre_import_undo(r, tree)
	_test_ms5_lifecycle_autosave(r, tree, rd)
	await _test_ms6_ui_and_export_preset(r)

	# 清理并还原真实存档与状态
	if FileAccess.file_exists(test_export_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_export_file))
	_remove_dir_recursive(test_slots_dir)
	MobileSaveBundleService.slots_dir = old_slots_dir
	UnlockService.test_isolate_disk = prev_isolate
	_restore_managed(snap, tree)
	UnlockService.restore_state(unlock_snap, false)
	PlatformProfile.reset_override()
	MobileViewportHelper.reset_back_state()
	rd.reset_run()
	await tree.process_frame


static func _test_ms1_atomic_and_backup(r: Node) -> void:
	var p := "user://_test_atomic_save.json"
	var valid_check := func(t: String) -> bool:
		var parsed: Variant = JSON.parse_string(t)
		return parsed is Dictionary and int((parsed as Dictionary).get("version", 0)) == 1
	var w1 := SaveStorageHelper.write_text_atomic(p, "{\"version\":1,\"val\":\"good\"}", true)
	var w2 := SaveStorageHelper.write_text_atomic(p, "{\"version\":1,\"val\":\"v2\"}", true)
	# 模拟主文件损坏 -> 应自动从 .bak 恢复 good
	var cf := FileAccess.open(p, FileAccess.WRITE)
	if cf != null:
		cf.store_string("{corrupted")
		cf.close()
	var recovered := SaveStorageHelper.read_text_with_backup(p, valid_check)
	var rec_ok := w1 and w2 and ("\"good\"" in recovered)
	# 再次读取主文件也已被修复
	var main_fixed := FileAccess.get_file_as_string(p)
	SaveStorageHelper.remove_with_backup(p)
	var removed_ok := (not FileAccess.file_exists(p)) and (not FileAccess.file_exists(p + ".bak"))
	_ok(r, rec_ok and ("\"good\"" in main_fixed) and removed_ok,
		"MS-1: SaveStorageHelper 原子写入、主文件损坏自动从 .bak 恢复与清理正常",
		"rec=%s removed=%s" % [str(rec_ok), str(removed_ok)])


static func _test_ms2_bundle_export_import_and_tamper(r: Node, tree: SceneTree, rd: Node, export_path: String) -> void:
	# 写入一份特征鲜明的主存档
	SaveService.set_audio_settings(0.35, 0.65, true)
	MetaProgressionService.set_unlocked_ascension(3)
	UnlockService.add_stat("mobile_save_test_cnt", 7, true)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 5502)
	rd.call("ensure_map_initialized")
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")

	var exp_res := MobileSaveBundleService.export_to_path(export_path)
	var exp_ok := bool(exp_res.get("ok", false)) and FileAccess.file_exists(export_path)

	# 篡改校验：修改 JSON 文件后导入必须被拒绝且不破坏现有存档
	var orig_txt := FileAccess.get_file_as_string(export_path)
	var bad_txt := orig_txt.replace("0.35", "0.99") if ("0.35" in orig_txt) else (orig_txt + " ")
	var bad_parsed: Variant = JSON.parse_string(bad_txt)
	var tamper_rejected := not bool(MobileSaveBundleService.validate_bundle(bad_parsed)["ok"])

	# 清空并改变现有磁盘数据，再从导出文件导入还原
	SaveService.set_audio_settings(0.9, 0.9, false)
	MetaProgressionService.set_unlocked_ascension(0)
	RunSaveService.clear_save()
	var imp_res := MobileSaveBundleService.import_from_path(export_path, tree)
	var imp_ok := bool(imp_res.get("ok", false)) \
		and is_equal_approx(SaveService.get_audio_bgm_volume(), 0.35) \
		and SaveService.is_audio_muted() \
		and MetaProgressionService.get_unlocked_ascension() == 3 \
		and RunSaveService.has_saved_run()
	_ok(r, exp_ok and tamper_rejected and imp_ok,
		"MS-2: 全量存档包导出/导入往返准确且篡改校验会被拦截",
		"exp=%s tamper=%s imp=%s" % [str(exp_ok), str(tamper_rejected), str(imp_ok)])


static func _test_ms3_save_code_roundtrip(r: Node, _tree: SceneTree) -> void:
	var bundle := MobileSaveBundleService.capture_bundle("code_test")
	var code := MobileSaveBundleService.encode_save_code(bundle)
	var prefix_ok := code.begins_with(MobileSaveBundleService.CODE_PREFIX)
	# 注入换行和空格模拟微信/备忘录复制
	var messy := code.substr(0, 20) + "\n  " + code.substr(20) + "\r\n"
	var dec := MobileSaveBundleService.parse_import_text(messy)
	var dec_ok := bool(dec["ok"]) and str((dec["bundle"] as Dictionary).get("checksum", "")) == str(bundle.get("checksum", ""))
	var bad_code := not bool(MobileSaveBundleService.decode_save_code("PVZR1:99:deadbeef:abc")["ok"])
	var mid_idx := code.length() / 2
	var bad_char := code.substr(0, mid_idx) + ("A" if code.substr(mid_idx, 1) != "A" else "B") + code.substr(mid_idx + 1)
	var corrupt_rejected := not bool(MobileSaveBundleService.decode_save_code(bad_char)["ok"])
	_ok(r, prefix_ok and dec_ok and bad_code and corrupt_rejected,
		"MS-3: PVZR1 压缩存档码支持换行空格容错往返并拦截截断/损坏码",
		"pfx=%s dec=%s bad=%s corr=%s" % [str(prefix_ok), str(dec_ok), str(bad_code), str(corrupt_rejected)])


static func _test_ms4_slots_and_pre_import_undo(r: Node, tree: SceneTree) -> void:
	MetaProgressionService.set_unlocked_ascension(2)
	var s1 := MobileSaveBundleService.save_to_slot(1, "slot1")
	var sum1 := MobileSaveBundleService.get_slot_summary(1)
	var slot_ok := bool(s1["ok"]) and bool(sum1["exists"]) and int((sum1["summary"] as Dictionary).get("ascension", 0)) == 2
	MetaProgressionService.set_unlocked_ascension(4)
	var load_ok := bool(MobileSaveBundleService.load_from_slot(1, tree)["ok"]) and MetaProgressionService.get_unlocked_ascension() == 2
	var has_undo := MobileSaveBundleService.has_pre_import_backup()
	var undo_ok := bool(MobileSaveBundleService.restore_pre_import_backup(tree)["ok"]) and MetaProgressionService.get_unlocked_ascension() == 4
	var del_ok := MobileSaveBundleService.delete_slot(1) and not bool(MobileSaveBundleService.get_slot_summary(1)["exists"])
	_ok(r, slot_ok and load_ok and has_undo and undo_ok and del_ok,
		"MS-4: 本地 3 槽位存入/读档/清空及导入前自动备份撤销正常",
		"slot=%s load=%s has_undo=%s undo=%s del=%s" % [str(slot_ok), str(load_ok), str(has_undo), str(undo_ok), str(del_ok)])


static func _test_ms5_lifecycle_autosave(r: Node, tree: SceneTree, rd: Node) -> void:
	RunSaveService.clear_save()
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 5505)
	rd.call("ensure_map_initialized")
	UnlockService.add_stat("bg_flush_probe", 1, false)
	SaveLifecycleHelper.on_app_background(tree, "map")
	var map_saved := RunSaveService.has_saved_run() and str(RunSaveService.get_saved_summary().get("resume_scene", "")) == "res://scenes/level_select.tscn"
	SaveLifecycleHelper.on_app_background(tree, "shop", [])
	var shop_saved := RunSaveService.has_saved_run() and str(RunSaveService.get_saved_summary().get("resume_scene", "")) == "res://scenes/ui/shop_ui.tscn"
	var cfg := ConfigFile.new()
	var flush_ok := cfg.load(UnlockService.SAVE_PATH) == OK and int((cfg.get_value("meta_stats", "counters", {}) as Dictionary).get("bg_flush_probe", 0)) >= 1
	_ok(r, map_saved and shop_saved and flush_ok,
		"MS-5: 切后台自动落盘保存地图/商店进度并刷盘图鉴统计",
		"map=%s shop=%s flush=%s" % [str(map_saved), str(shop_saved), str(flush_ok)])


static func _test_ms6_ui_and_export_preset(r: Node) -> void:
	var ep := FileAccess.get_file_as_string("res://export_presets.cfg")
	var mf := FileAccess.get_file_as_string("res://android/build/src/main/AndroidManifest.xml")
	var cfg_ok := ("package/retain_data_on_uninstall=true" in ep) \
		and ("user_data_backup/allow=true" in ep) \
		and ("android:allowBackup=\"true\"" in mf) \
		and ("android:hasFragileUserData=\"true\"" in mf)

	PlatformProfile.set_mobile_preview(true)
	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	r.get_tree().root.add_child(mm)
	await r.get_tree().process_frame
	var mm_save_btn := mm.get_node_or_null("SaveManagerButton") as Button
	var mm_log_btn := mm.get_node_or_null("OpenTelemetryButton") as Control
	var mob_btn_ok := mm_save_btn != null and mm_save_btn.visible and mm_log_btn != null and mm_log_btn.visible and not mm_save_btn.get_global_rect().intersects(mm_log_btn.get_global_rect())
	mm_save_btn.pressed.emit()
	await r.get_tree().process_frame
	var ov := mm.get_node_or_null("SaveManagerOverlay") as SaveManagerOverlay
	var ov_ok := ov != null and ov.visible
	if ov != null:
		ov.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await r.get_tree().process_frame
	var closed_ok := mm.get_node_or_null("SaveManagerOverlay") == null
	PlatformProfile.set_mobile_preview(false)
	mm._refresh_save_state()
	var desk_ok := (not mm_save_btn.visible) and (mm_log_btn != null and mm_log_btn.visible)
	mm.queue_free()

	var sm := (load("res://scenes/ui/settings_menu.tscn") as PackedScene).instantiate() as SettingsMenu
	r.get_tree().root.add_child(sm)
	await r.get_tree().process_frame
	var set_save_btn := sm.side_buttons.get_node_or_null("SaveManagerButton") as Button
	var set_ok := set_save_btn != null
	sm.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.reset_override()
	_ok(r, cfg_ok and mob_btn_ok and ov_ok and closed_ok and desk_ok and set_ok,
		"MS-6: 安卓卸载保留/备份配置、主菜单与设置菜单存档管理入口及返回键关闭均正常",
		"cfg=%s mob=%s ov=%s cls=%s desk=%s set=%s" % [str(cfg_ok), str(mob_btn_ok), str(ov_ok), str(closed_ok), str(desk_ok), str(set_ok)])
