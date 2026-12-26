extends RefCounted
class_name SecretSeedMetaService

## 彩蛋种子独立存档进度服务（读写 user://pvz_brotato_save.cfg [secret_seeds] 分段，严禁 static 缓存与污染主线进度）

const SAVE_PATH := "user://pvz_brotato_save.cfg"
static var test_unlock_all: bool = false


static func _load_cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		cfg.load(SAVE_PATH)
	return cfg


static func _read_str_arr(val: Variant) -> Array[String]:
	var out: Array[String] = []
	if val is Array:
		for v in (val as Array):
			var s := str(v)
			if s != "" and not (s in out):
				out.append(s)
	return out


static func get_discovered() -> Array[String]:
	if test_unlock_all:
		return SecretSeedCatalog.get_all_ids(true)
	return _read_str_arr(_load_cfg().get_value("secret_seeds", "discovered", []))


static func get_cleared() -> Array[String]:
	if test_unlock_all:
		return SecretSeedCatalog.get_all_ids(false)
	return _read_str_arr(_load_cfg().get_value("secret_seeds", "cleared", []))


static func is_discovered(sid: String) -> bool:
	return sid in get_discovered()


static func is_cleared(sid: String) -> bool:
	return sid in get_cleared()


static func get_core_clear_count() -> int:
	var cl := get_cleared()
	var n := 0
	for sid: String in SecretSeedCatalog.CORE_IDS:
		if sid in cl:
			n += 1
	return n


static func is_dave_chaos_unlocked() -> bool:
	if test_unlock_all:
		return true
	return get_core_clear_count() >= SecretSeedCatalog.CORE_IDS.size()


static func mark_discovered(sid: String) -> void:
	if sid == "" or SecretSeedCatalog.get_def(sid).is_empty():
		return
	var cfg := _load_cfg()
	var cur := _read_str_arr(cfg.get_value("secret_seeds", "discovered", []))
	if not (sid in cur):
		cur.append(sid)
		cfg.set_value("secret_seeds", "discovered", cur)
		cfg.save(SAVE_PATH)


static func get_best_record(sid: String) -> Dictionary:
	var raw: Variant = _load_cfg().get_value("secret_seeds", "best_" + sid, {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func record_run_end(victory: bool, rd: Node) -> Dictionary:
	if rd == null:
		return {}
	var sid := RunMetaHelper.get_challenge_id(rd)
	if sid == "" and rd.get("run_modifiers") is Dictionary:
		var st_v: Variant = (rd.get("run_modifiers") as Dictionary).get("secret_seed", {})
		if st_v is Dictionary:
			sid = str((st_v as Dictionary).get("id", ""))
	if sid == "" or SecretSeedCatalog.get_def(sid).is_empty():
		return {}
	var cfg := _load_cfg()
	var disc := _read_str_arr(cfg.get_value("secret_seeds", "discovered", []))
	if not (sid in disc):
		disc.append(sid)
		cfg.set_value("secret_seeds", "discovered", disc)
	var in_map := not (rd.get("current_map") as Dictionary).is_empty()
	var g_floor := int(rd.call("get_global_floor")) if (in_map and rd.has_method("get_global_floor")) else int(rd.get("current_wave"))
	var diff_id := str(rd.get("difficulty_id")) if str(rd.get("difficulty_id")) != "" else "normal"
	var prev_v: Variant = cfg.get_value("secret_seeds", "best_" + sid, {})
	var prev: Dictionary = (prev_v as Dictionary).duplicate(true) if prev_v is Dictionary else {}
	var best_floor := maxi(int(prev.get("best_floor", 0)), maxi(0, g_floor))
	var best_diff := _pick_higher_diff(str(prev.get("best_diff", "")), diff_id if victory else str(prev.get("best_diff", "")))
	var clears := int(prev.get("clears", 0)) + (1 if victory else 0)
	var rec := {
		"best_floor": best_floor,
		"best_diff": best_diff,
		"clears": clears,
		"cleared": bool(prev.get("cleared", false)) or victory,
		"first_bonus_paid": bool(prev.get("first_bonus_paid", false)) or victory,
	}
	cfg.set_value("secret_seeds", "best_" + sid, rec)
	if victory:
		var cl := _read_str_arr(cfg.get_value("secret_seeds", "cleared", []))
		if not (sid in cl):
			cl.append(sid)
			cfg.set_value("secret_seeds", "cleared", cl)
	cfg.save(SAVE_PATH)
	return rec


static func _pick_higher_diff(a: String, b: String) -> String:
	var order := {"": 0, "easy": 1, "normal": 2, "hard": 3, "nightmare": 4}
	return b if int(order.get(b, 0)) >= int(order.get(a, 0)) else a
