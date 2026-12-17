extends RefCounted
class_name TravelRecordService

## 旅行无尽模式独立纪录存储（与标准三幕局外存档隔离，防二周目重复计数，零 Autoload 静态引用）

const RECORD_PATH := "user://pvz_travel_records.cfg"


static func _load_cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(RECORD_PATH):
		cfg.load(RECORD_PATH)
	return cfg


static func record_progress(rd: Node, cleared_round: int) -> void:
	if rd == null or cleared_round <= 0:
		return
	var cfg := _load_cfg()
	var prev_best := int(cfg.get_value("travel", "best_round", 0))
	if cleared_round > prev_best:
		cfg.set_value("travel", "best_round", cleared_round)
	var bid := _resolve_brain_id(rd)
	if bid != "":
		var b_key := "best_" + bid
		if cleared_round > int(cfg.get_value("travel_brains", b_key, 0)):
			cfg.set_value("travel_brains", b_key, cleared_round)
	cfg.set_value("travel", "last_round", cleared_round)
	cfg.save(RECORD_PATH)


static func record_defeat(rd: Node) -> void:
	if rd == null:
		return
	var tr: Variant = RunModifierHelper.get_mods(rd).get("travel", {})
	var cleared := int((tr as Dictionary).get("max_cleared_round", 0)) if tr is Dictionary else 0
	record_progress(rd, cleared)
	var cfg := _load_cfg()
	cfg.set_value("travel", "total_runs", int(cfg.get_value("travel", "total_runs", 0)) + 1)
	cfg.save(RECORD_PATH)


static func get_best_round(brain_id: String = "") -> int:
	var cfg := _load_cfg()
	if brain_id != "":
		return int(cfg.get_value("travel_brains", "best_" + brain_id, 0))
	return int(cfg.get_value("travel", "best_round", 0))


static func get_summary() -> Dictionary:
	var cfg := _load_cfg()
	return {
		"best_round": int(cfg.get_value("travel", "best_round", 0)),
		"last_round": int(cfg.get_value("travel", "last_round", 0)),
		"total_runs": int(cfg.get_value("travel", "total_runs", 0)),
	}


static func clear_records() -> void:
	if FileAccess.file_exists(RECORD_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RECORD_PATH))


static func _resolve_brain_id(rd: Node) -> String:
	var bid := str(rd.get("selected_brain_id"))
	return bid if bid != "" else str(rd.get("selected_hero_id"))
