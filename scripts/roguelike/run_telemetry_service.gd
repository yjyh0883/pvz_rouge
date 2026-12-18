extends RefCounted
class_name RunTelemetryService

## 离线逐局 JSONL。状态随 RunData 存档，文件只保存值，不持有场景引用。
const SCHEMA: String = "run_telemetry_v1"
const BUILD: String = "v0.5.0-rc1+w4"
const OPTION_KEYS: Array[String] = [
	"id", "kind", "plant_id", "item_id", "star", "rarity", "price", "sold", "locked",
	"title", "label", "effect_type", "gold_cost", "disabled", "stat", "val", "stat_label",
	"tiered_cost", "requires", "slot_role", "arch", "arch_name",
]
static var enabled: bool = true
static var directory: String = "user://telemetry"
static var _serial: int = 0


static func context(rd: Node) -> Dictionary:
	var pending: Resource = rd.call("get_pending_map_node") as Resource
	var mods: Dictionary = rd.get("run_modifiers") as Dictionary
	var travel: Dictionary = mods.get("travel", {})
	return {
		"act": int(rd.get("current_act")), "floor": int(rd.get("current_wave")),
		"node_id": str(pending.get("node_id")) if pending != null else "",
		"gold": int(rd.get("gold")), "lives": int(rd.get("run_lives")),
		"level": int(rd.get("player_level")), "mode": "travel" if bool(travel.get("active", false)) else "main",
		"travel_round": int(travel.get("round", 0)),
	}


static func record(rd: Node, event: String, data: Dictionary = {}) -> void:
	if not enabled or rd == null:
		return
	var state: Dictionary = rd.get("telemetry_state") as Dictionary
	if bool(state.get("ended", false)) or bool(state.get("failed", false)):
		return
	if state.is_empty():
		_serial += 1
		state = {"run_id": "%d_%d_%d" % [int(Time.get_unix_time_from_system() * 1000000.0), Time.get_ticks_usec(), _serial], "seq": 0, "screens": {}}
		rd.set("telemetry_state", state)
		var meta: Dictionary = {
			"build": str(ProjectSettings.get_setting("application/config/version", BUILD)),
			"seed": int(rd.get("run_seed")), "brain": str(rd.get("selected_brain_id")),
			"hero": str(rd.get("selected_hero_id")), "theme": str(rd.get("selected_theme_id")),
			"difficulty": str(rd.get("difficulty_id")), "ascension": RunMetaHelper.get_ascension(rd),
			"deck": rd.get("deck"), "items": rd.get("owned_items"),
		}
		_append(rd, state, "run_start", meta)
	_append(rd, state, event, data)


static func _append(rd: Node, state: Dictionary, event: String, data: Dictionary) -> void:
	if bool(state.get("failed", false)):
		return
	var err: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var path: String = directory.path_join(str(state["run_id"]) + ".jsonl")
	var file: FileAccess = null
	if err == OK:
		file = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		state["failed"] = true
		push_warning("本地对局日志写入失败，本局后续记录已停用。")
		return
	state["seq"] = int(state.get("seq", 0)) + 1
	var row: Dictionary = {
		"schema": SCHEMA, "run_id": state["run_id"], "seq": state["seq"],
		"event": event, "context": context(rd), "data": data,
	}
	file.seek_end()
	file.store_line(JSON.stringify(row))
	file.flush()
	err = file.get_error()
	file.close()
	if err != OK:
		state["failed"] = true
		push_warning("本地对局日志写入失败，本局后续记录已停用。")


static func present(rd: Node, channel: String, options: Array, detail: Dictionary = {}) -> void:
	if not enabled or rd == null:
		return
	var clean: Array[Dictionary] = []
	for option: Variant in options:
		if not option is Dictionary:
			continue
		var entry: Dictionary = {}
		for key: String in OPTION_KEYS:
			if option.has(key):
				entry[key] = option[key]
		entry["index"] = clean.size()
		entry["affordable"] = int(entry.get("price", entry.get("gold_cost", 0))) <= int(rd.get("gold"))
		clean.append(entry)
	record(rd, "screen", {"channel": channel, "options": clean, "detail": detail})
	var state: Dictionary = rd.get("telemetry_state") as Dictionary
	if state.is_empty() or bool(state.get("ended", false)):
		return
	var screens: Dictionary = state["screens"]
	screens[channel] = {"screen_id": state["seq"], "options": clean, "picked": []}


static func choose(rd: Node, channel: String, action: String, selected: Dictionary = {}) -> void:
	if not enabled or rd == null:
		return
	var state: Dictionary = rd.get("telemetry_state") as Dictionary
	var screen: Dictionary = (state.get("screens", {}) as Dictionary).get(channel, {})
	var index: int = -1
	var options: Array = screen.get("options", [])
	for entry: Dictionary in options:
		var match_key: String = "plant_id" if selected.has("plant_id") else ("item_id" if selected.has("item_id") else ("id" if selected.has("id") else ("label" if selected.has("label") else "title")))
		if selected.has(match_key) and entry.get(match_key) == selected[match_key]:
			index = int(entry["index"])
			break
	if action == "pick":
		var picked: Array = screen.get("picked", [])
		if index >= 0 and index in picked:
			return
		picked.append(index)
		screen["picked"] = picked
	record(rd, "decision", {"channel": channel, "action": action, "screen_id": screen.get("screen_id", -1), "index": index})
	if channel != "shop" or action in ["leave", "reroll"]:
		(state.get("screens", {}) as Dictionary).erase(channel)


static func mark_shop_available(rd: Node) -> void:
	if not enabled or rd == null:
		return
	var state: Dictionary = rd.get("telemetry_state") as Dictionary
	var screen: Dictionary = (state.get("screens", {}) as Dictionary).get("shop", {})
	if screen.is_empty() or bool(screen.get("available", false)):
		return
	screen["available"] = true
	record(rd, "shop_available", {"screen_id": screen["screen_id"]})


static func finish(rd: Node, victory: bool) -> void:
	record(rd, "run_end", {"victory": victory, "death_floor": -1 if victory else int(rd.get("current_wave"))})
	if enabled and rd != null and not (rd.get("telemetry_state") as Dictionary).is_empty():
		(rd.get("telemetry_state") as Dictionary)["ended"] = true


static func save_state(rd: Node) -> Dictionary:
	if not enabled:
		return {}
	record(rd, "checkpoint")
	return (rd.get("telemetry_state") as Dictionary).duplicate(true)


static func resume(rd: Node, raw: Dictionary) -> void:
	var state: Dictionary = raw.duplicate(true)
	var rid: String = str(state.get("run_id", ""))
	# 只允许本服务生成的文件名，旧存档没有遥测字段时自动新建。
	if rid.is_empty() or not rid.replace("_", "").is_valid_int():
		state.clear()
	if not state.is_empty():
		var path: String = directory.path_join(rid + ".jsonl")
		if FileAccess.file_exists(path):
			var file: FileAccess = FileAccess.open(path, FileAccess.READ)
			if file != null:
				while not file.eof_reached():
					var line: String = file.get_line()
					if line.is_empty():
						continue
					var parser: JSON = JSON.new()
					if parser.parse(line) == OK and parser.data is Dictionary:
						state["seq"] = maxi(int(state.get("seq", 0)), int(parser.data.get("seq", 0)))
	rd.set("telemetry_state", state)
	record(rd, "run_resume", {"checkpoint_seq": raw.get("seq", 0)})


static func open_directory() -> Error:
	var path: String = ProjectSettings.globalize_path(directory)
	var err: Error = DirAccess.make_dir_recursive_absolute(path)
	return OS.shell_open(path) if err == OK else err
