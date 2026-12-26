extends RefCounted
class_name MobileSaveBundleService

## 手机端与跨端全量存档包服务：SAF 文件导入导出、PVZR1 压缩校验存档码、本地 3 槽位与导入前备份（零 Autoload 静态引用）

const BUNDLE_MAGIC := "PVZ_ROUGE_SAVE_BUNDLE"
const BUNDLE_VERSION := 1
const CODE_PREFIX := "PVZR1:"
const MAX_DECOMPRESSED_BYTES := 4194304
const SLOT_COUNT := 3

const MANAGED_FILES := {
	"meta_cfg": "user://pvz_brotato_save.cfg",
	"active_run": "user://pvz_active_run.json",
	"travel_run": "user://pvz_travel_run.json",
	"travel_records": "user://pvz_travel_records.cfg",
	"izombie_run": "user://pvz_izombie_run.json",
	"natural_pool": "user://zombie_natural_pool.cfg",
}

static var slots_dir: String = "user://save_slots"


static func _compute_files_sha256(files: Dictionary) -> String:
	var keys: Array = files.keys()
	keys.sort()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var sep := PackedByteArray([0])
	for k_v: Variant in keys:
		var k := str(k_v)
		ctx.update((k + "\n" + str(files[k])).to_utf8_buffer())
		ctx.update(sep)
	return ctx.finish().hex_encode()


static func _sha256_bytes(buf: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(buf)
	return ctx.finish().hex_encode()


static func build_live_summary() -> Dictionary:
	UnlockService.flush()
	var has_run := RunSaveService.has_saved_run()
	var run_s := RunSaveService.get_saved_summary() if has_run else {}
	var active_desc := "无进行中爬塔"
	if has_run and not run_s.is_empty():
		active_desc = "第%d幕 %d/%d层" % [int(run_s.get("current_act", 1)), int(run_s.get("global_floor", 0)), int(run_s.get("total_floors", 36))]
	var has_tr := TravelSaveService.has_saved_travel()
	var tr_s := TravelSaveService.get_saved_summary() if has_tr else {}
	var f_cnt := 0
	for k_v: Variant in MANAGED_FILES:
		var p := str(MANAGED_FILES[str(k_v)])
		if FileAccess.file_exists(p) or FileAccess.file_exists(p + ".bak"):
			f_cnt += 1
	return {
		"clears": SaveService.get_total_clears(),
		"best_floor": SaveService.get_best_global_floor(),
		"ascension": MetaProgressionService.get_unlocked_ascension(),
		"has_active_run": has_run,
		"active_desc": active_desc,
		"has_travel": has_tr,
		"travel_round": int(tr_s.get("round", 0)) if has_tr else 0,
		"file_count": f_cnt,
	}


static func capture_bundle(label: String = "") -> Dictionary:
	UnlockService.flush()
	var files: Dictionary = {}
	for k_v: Variant in MANAGED_FILES:
		var key := str(k_v)
		var txt := SaveStorageHelper.read_text_with_backup(str(MANAGED_FILES[key]))
		if txt != "":
			files[key] = txt
	var app_ver := str(ProjectSettings.get_setting("application/config/version", "0.7.0")).strip_edges()
	return {
		"magic": BUNDLE_MAGIC,
		"version": BUNDLE_VERSION,
		"app_version": app_ver if app_ver != "" else "0.7.0",
		"platform": OS.get_name(),
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"unix_time": int(Time.get_unix_time_from_system()),
		"label": label,
		"summary": build_live_summary(),
		"files": files,
		"checksum": _compute_files_sha256(files),
	}


static func validate_bundle(parsed: Variant) -> Dictionary:
	if not (parsed is Dictionary):
		return {"ok": false, "error": "存档格式无效（非 JSON 对象）"}
	var d := parsed as Dictionary
	if str(d.get("magic", "")) != BUNDLE_MAGIC:
		return {"ok": false, "error": "不是本游戏的有效存档文件"}
	if int(d.get("version", 0)) != BUNDLE_VERSION:
		return {"ok": false, "error": "存档版本不受支持 (v%d)" % int(d.get("version", 0))}
	var files_v: Variant = d.get("files", null)
	if not (files_v is Dictionary):
		return {"ok": false, "error": "存档包缺少文件数据"}
	var files := files_v as Dictionary
	for k_v: Variant in files:
		var key := str(k_v)
		if not MANAGED_FILES.has(key):
			return {"ok": false, "error": "存档包含未知条目: " + key}
		if not (files[k_v] is String):
			return {"ok": false, "error": "存档条目内容类型异常: " + key}
	var expected := str(d.get("checksum", ""))
	if expected == "" or expected != _compute_files_sha256(files):
		return {"ok": false, "error": "存档校验失败（文件可能已损坏或被篡改）"}
	return {"ok": true, "bundle": d}


static func serialize_bundle_json(bundle: Dictionary) -> String:
	return JSON.stringify(bundle, "\t")


static func encode_save_code(bundle: Dictionary) -> String:
	var raw := JSON.stringify(bundle).to_utf8_buffer()
	var comp := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var tag := _sha256_bytes(raw).substr(0, 8)
	return "%s%d:%s:%s" % [CODE_PREFIX, raw.size(), tag, Marshalls.raw_to_base64(comp)]


static func decode_save_code(code_text: String) -> Dictionary:
	var cleaned := code_text.replace(" ", "").replace("\r", "").replace("\n", "").replace("\t", "")
	if not cleaned.begins_with(CODE_PREFIX):
		return {"ok": false, "error": "存档码必须以 %s 开头" % CODE_PREFIX}
	var body := cleaned.substr(CODE_PREFIX.length())
	var parts := body.split(":", false)
	if parts.size() != 3:
		return {"ok": false, "error": "存档码格式不完整"}
	if not parts[0].is_valid_int():
		return {"ok": false, "error": "存档码长度字段无效"}
	var raw_size := int(parts[0])
	if raw_size <= 0 or raw_size > MAX_DECOMPRESSED_BYTES:
		return {"ok": false, "error": "存档码数据大小异常 (%d)" % raw_size}
	var tag := parts[1].to_lower()
	var comp := Marshalls.base64_to_raw(parts[2])
	if comp.is_empty():
		return {"ok": false, "error": "存档码 Base64 解码失败"}
	var raw := comp.decompress(raw_size, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != raw_size:
		return {"ok": false, "error": "存档码解压失败或已截断"}
	if _sha256_bytes(raw).substr(0, 8).to_lower() != tag:
		return {"ok": false, "error": "存档码校验和不匹配（可能漏复制了字符）"}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	return validate_bundle(parsed)


static func parse_import_text(raw_text: String) -> Dictionary:
	var trimmed := raw_text.strip_edges()
	if trimmed == "":
		return {"ok": false, "error": "导入内容为空"}
	var compact := trimmed.replace(" ", "").replace("\r", "").replace("\n", "").replace("\t", "")
	if compact.begins_with(CODE_PREFIX):
		return decode_save_code(compact)
	var parsed: Variant = JSON.parse_string(trimmed)
	return validate_bundle(parsed)


static func restore_bundle(bundle: Dictionary, tree: SceneTree = null, make_safety_backup: bool = true) -> Dictionary:
	var v := validate_bundle(bundle)
	if not bool(v["ok"]):
		return v
	var valid_bundle := v["bundle"] as Dictionary
	if make_safety_backup:
		var pre_bundle := capture_bundle("导入前自动备份")
		SaveStorageHelper.write_text_atomic(get_pre_import_path(), serialize_bundle_json(pre_bundle), false)
	var files := valid_bundle["files"] as Dictionary
	for k_v: Variant in MANAGED_FILES:
		var key := str(k_v)
		var dst := str(MANAGED_FILES[key])
		if files.has(key) and str(files[key]) != "":
			if not SaveStorageHelper.write_text_atomic(dst, str(files[key]), true):
				return {"ok": false, "error": "写入本地存档失败: " + key}
		else:
			SaveStorageHelper.remove_with_backup(dst)
	reload_all_runtime_caches(tree)
	return {"ok": true, "summary": valid_bundle.get("summary", {})}


static func reload_all_runtime_caches(tree: SceneTree = null) -> void:
	SaveService.reset_caches()
	UnlockService.reset_cache_from_disk()
	DisplayAdaptService.reload_cache()
	LoadoutMemory.reset_cache()
	PvzOptionsStyleHelper.reset_display_cache_for_test()
	ZombieNaturalPool.reset_cache()
	if tree != null:
		if DisplayServer.get_name() != "headless":
			DisplayAdaptService.apply_to_tree(tree)
		var am := tree.root.get_node_or_null("AudioManager") if tree.root != null else null
		if am != null and am.has_method("set_volumes"):
			am.call("set_volumes", SaveService.get_audio_bgm_volume(), SaveService.get_audio_sfx_volume(), SaveService.is_audio_muted())


static func get_slot_path(slot_idx: int) -> String:
	return "%s/slot_%d.json" % [slots_dir, clampi(slot_idx, 1, SLOT_COUNT)]


static func get_pre_import_path() -> String:
	return "%s/auto_pre_import.json" % slots_dir


static func _read_bundle_file(path: String) -> Dictionary:
	var txt := SaveStorageHelper.read_text_with_backup(path)
	if txt == "":
		return {"ok": false, "error": "槽位为空"}
	return parse_import_text(txt)


static func save_to_slot(slot_idx: int, label: String = "") -> Dictionary:
	var idx := clampi(slot_idx, 1, SLOT_COUNT)
	var b := capture_bundle(label if label != "" else ("手动槽位 %d" % idx))
	var ok := SaveStorageHelper.write_text_atomic(get_slot_path(idx), serialize_bundle_json(b), true)
	return {"ok": ok, "slot": idx, "summary": b.get("summary", {}), "saved_at": str(b.get("saved_at", "")), "error": "" if ok else "写入槽位失败"}


static func get_slot_summary(slot_idx: int) -> Dictionary:
	var idx := clampi(slot_idx, 1, SLOT_COUNT)
	var r := _read_bundle_file(get_slot_path(idx))
	if not bool(r["ok"]):
		return {"exists": false, "slot": idx}
	var b := r["bundle"] as Dictionary
	return {
		"exists": true,
		"slot": idx,
		"label": str(b.get("label", "")),
		"saved_at": str(b.get("saved_at", "")),
		"platform": str(b.get("platform", "")),
		"summary": (b.get("summary", {}) as Dictionary).duplicate(true),
	}


static func load_from_slot(slot_idx: int, tree: SceneTree = null) -> Dictionary:
	var r := _read_bundle_file(get_slot_path(clampi(slot_idx, 1, SLOT_COUNT)))
	if not bool(r["ok"]):
		return r
	return restore_bundle(r["bundle"] as Dictionary, tree, true)


static func delete_slot(slot_idx: int) -> bool:
	var p := get_slot_path(clampi(slot_idx, 1, SLOT_COUNT))
	SaveStorageHelper.remove_with_backup(p)
	return not FileAccess.file_exists(p)


static func has_pre_import_backup() -> bool:
	return bool(_read_bundle_file(get_pre_import_path())["ok"])


static func restore_pre_import_backup(tree: SceneTree = null) -> Dictionary:
	var r := _read_bundle_file(get_pre_import_path())
	if not bool(r["ok"]):
		return {"ok": false, "error": "没有可撤销的导入前备份"}
	return restore_bundle(r["bundle"] as Dictionary, tree, false)


static func get_default_export_filename() -> String:
	var stamp := Time.get_datetime_string_from_system(false, false).replace("-", "").replace(":", "").replace("T", "_").replace(" ", "_")
	return "pvz_tower_save_%s.json" % stamp


static func export_to_path(path_or_uri: String) -> Dictionary:
	var bundle := capture_bundle("导出备份")
	var txt := serialize_bundle_json(bundle)
	var res := SaveStorageHelper.write_external_text(path_or_uri, txt)
	res["summary"] = bundle.get("summary", {})
	res["bytes"] = txt.to_utf8_buffer().size()
	return res


static func import_from_path(path_or_uri: String, tree: SceneTree = null) -> Dictionary:
	var r := SaveStorageHelper.read_external_text(path_or_uri)
	if not bool(r["ok"]):
		return r
	var p := parse_import_text(str(r["text"]))
	if not bool(p["ok"]):
		return p
	return restore_bundle(p["bundle"] as Dictionary, tree, true)
