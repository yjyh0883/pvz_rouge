extends RefCounted
class_name LegacyRunCompatService

## Retired run saves are never converted or silently overwritten.
const BACKUP_PATH: String = "user://pvz_legacy_secret_seed_backup.json"
const LEGACY_MODE: String = "secret_seed"
const LEGACY_NAMES: Dictionary = {"painful": "怕痛的僵尸", "blood_moon": "永夜血月", "waterworld": "疯狂水世界", "mirror_lawn": "镜像草坪", "party_time": "草坪周年派对", "bowling_nuts": "坚果滚木保龄球", "dave_chaos": "戴夫忘吃药了"}

static func is_legacy_data(data: Dictionary) -> bool:
	var mods: Variant = data.get("run_modifiers", {})
	return str(data.get("mode_id", "")) == LEGACY_MODE or (mods is Dictionary and ((mods as Dictionary).has(LEGACY_MODE) or str((mods as Dictionary).get("mode_id", "")) == LEGACY_MODE))

static func is_legacy_text(raw: String) -> bool:
	if raw.is_empty(): return false
	var parsed: Variant = JSON.parse_string(raw)
	return parsed is Dictionary and is_legacy_data(parsed as Dictionary)

static func backup_legacy(raw: String, path: String = BACKUP_PATH) -> bool:
	if not is_legacy_text(raw): return false
	# Never lose an earlier, different retired run if another one is restored later.
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) != raw:
		path = path + "." + raw.sha256_text().left(16) + ".json"
	if FileAccess.file_exists(path): return FileAccess.get_file_as_string(path) == raw
	return SaveStorageHelper.write_text_atomic(path, raw, false) and FileAccess.get_file_as_string(path) == raw

static func history_label(record: Dictionary) -> String:
	var label := str(record.get("mode_label", ""))
	if str(record.get("mode", "")) != LEGACY_MODE: return label
	var sid := str(record.get("secret_seed_id", record.get("challenge_id", "")))
	return (label if not label.is_empty() else "彩蛋·" + str(LEGACY_NAMES.get(sid, sid))) + "（已退役）"

static func is_legacy_record(record: Dictionary) -> bool:
	return str(record.get("mode", "")) == LEGACY_MODE
