extends RefCounted
class_name SaveService



const SAVE_PATH: = "user://pvz_brotato_save.cfg"

const KEYBIND_ACTIONS: = [
	{"id": "bullet_time", "label": "子弹时间", "default": KEY_Q, "group": "tactical"}, 
	{"id": "glove", "label": "园艺手套", "default": KEY_E, "group": "tactical"}, 
	{"id": "focus_fire", "label": "集中火力", "default": KEY_F, "group": "tactical"}, 
	{"id": "shovel", "label": "铲子", "default": KEY_S, "group": "tactical"}, 
	{"id": "zen_water", "label": "园艺水壶", "default": KEY_Z, "group": "tactical"}, 
	{"id": "zen_fertilizer", "label": "强效肥料", "default": KEY_X, "group": "tactical"}, 
	{"id": "zen_spray", "label": "除虫喷雾", "default": KEY_C, "group": "tactical"}, 
	{"id": "pause", "label": "暂停 / 恢复战斗", "default": KEY_SPACE, "group": "tactical"}, 
	{"id": "speed_toggle", "label": "战斗倍速", "default": KEY_TAB, "group": "tactical"}, 
	{"id": "card_1", "label": "选中卡槽 1", "default": KEY_1, "group": "cards"}, 
	{"id": "card_2", "label": "选中卡槽 2", "default": KEY_2, "group": "cards"}, 
	{"id": "card_3", "label": "选中卡槽 3", "default": KEY_3, "group": "cards"}, 
	{"id": "card_4", "label": "选中卡槽 4", "default": KEY_4, "group": "cards"}, 
	{"id": "card_5", "label": "选中卡槽 5", "default": KEY_5, "group": "cards"}, 
	{"id": "card_6", "label": "选中卡槽 6", "default": KEY_6, "group": "cards"}, 
	{"id": "card_7", "label": "选中卡槽 7", "default": KEY_7, "group": "cards"}, 
	{"id": "card_8", "label": "选中卡槽 8", "default": KEY_8, "group": "cards"}, 
	{"id": "card_9", "label": "选中卡槽 9", "default": KEY_9, "group": "cards"}, 
	{"id": "card_10", "label": "选中卡槽 10", "default": KEY_0, "group": "cards"}, 
	{"id": "card_11", "label": "选中卡槽 11", "default": KEY_MINUS, "group": "cards"}, 
	{"id": "card_12", "label": "选中卡槽 12", "default": KEY_EQUAL, "group": "cards"}, 
]

static var _keybind_cache: Dictionary = {}
static var _seen_terrains_loaded: bool = false
static var _seen_terrains_cache: Array[String] = []
static var _seen_hints_loaded: bool = false
static var _seen_hints_cache: Array[String] = []
static var _audio_loaded: bool = false
static var _audio_cache: Dictionary = {"bgm": 0.72, "sfx": 0.85, "muted": false}


static func _load_cfg() -> ConfigFile:
	var cfg: = ConfigFile.new()
	cfg.load(SAVE_PATH)
	return cfg


static func reset_caches() -> void :
	_keybind_cache.clear()
	_seen_terrains_loaded = false; _seen_terrains_cache.clear()
	_seen_hints_loaded = false; _seen_hints_cache.clear()
	_audio_loaded = false


static func _ensure_keybind_cache() -> void :
	if not _keybind_cache.is_empty():
		return
	var cfg: = _load_cfg()
	for entry in KEYBIND_ACTIONS:
		var aid: = str(entry["id"])
		var def_kc: = int(entry["default"])
		if aid == "bullet_time" and not cfg.has_section_key("keybinds", "bullet_time") and cfg.has_section_key("controls", "bullet_time_key"):
			_keybind_cache[aid] = int(cfg.get_value("controls", "bullet_time_key", def_kc))
		else:
			_keybind_cache[aid] = int(cfg.get_value("keybinds", aid, def_kc))


static func get_action_keycode(action: String) -> int:
	_ensure_keybind_cache()
	if _keybind_cache.has(action):
		return int(_keybind_cache[action])
	return KEY_Q


static func set_action_keycode(action: String, keycode: int) -> Dictionary:
	_ensure_keybind_cache()
	var old_kc: = get_action_keycode(action)
	var swapped_name: = ""
	var swapped_id: = ""
	if keycode != KEY_NONE:
		for entry in KEYBIND_ACTIONS:
			var other_id: = str(entry["id"])
			if other_id != action and int(_keybind_cache.get(other_id, 0)) == keycode:
				_keybind_cache[other_id] = old_kc
				swapped_name = str(entry["label"])
				swapped_id = other_id
	_keybind_cache[action] = keycode
	_save_keybinds()
	return {"swapped_with": swapped_name, "swapped_id": swapped_id}


static func reset_all_keybinds() -> void :
	_keybind_cache.clear()
	for entry in KEYBIND_ACTIONS:
		_keybind_cache[str(entry["id"])] = int(entry["default"])
	_save_keybinds()


static func _save_keybinds() -> void :
	var cfg: = _load_cfg()
	for entry in KEYBIND_ACTIONS:
		var aid: = str(entry["id"])
		cfg.set_value("keybinds", aid, int(_keybind_cache.get(aid, int(entry["default"]))))
	cfg.set_value("controls", "bullet_time_key", int(_keybind_cache.get("bullet_time", KEY_Q)))
	cfg.save(SAVE_PATH)


static func get_bullet_time_keycode() -> int:
	return get_action_keycode("bullet_time")


static func set_bullet_time_keycode(keycode: int) -> void :
	set_action_keycode("bullet_time", keycode)


static func get_key_label(keycode: int) -> String:
	match keycode:
		KEY_NONE: return "—"
		KEY_SPACE: return "Space"
		KEY_TAB: return "Tab"
		KEY_SHIFT: return "Shift"
		KEY_CTRL: return "Ctrl"
		KEY_ALT: return "Alt"
		KEY_ENTER, KEY_KP_ENTER: return "Enter"
	var s: = OS.get_keycode_string(keycode)
	return s if s != "" else "?"


static func record_run(victory: bool) -> void :
	# Retired runs cannot award normal progression or rewrite the legacy sticker section.
	if LegacyRunCompatService.is_legacy_data({"run_modifiers": RunModifierHelper.get_mods(RunData)}):
		return
	var cfg: = _load_cfg()
	var in_map: = not RunData.current_map.is_empty()
	var total_floors: = maxi(RunData.max_waves, RunData.get_total_floors())
	var global_floor: = clampi(RunData.get_global_floor() if in_map else RunData.current_wave, 0, total_floors)
	var wave_reached: = clampi(global_floor if in_map else RunData.current_wave, 1, total_floors)
	if global_floor > int(cfg.get_value("progress", "best_global_floor", 0)):
		cfg.set_value("progress", "best_global_floor", global_floor)
	if ( not in_map or global_floor > 0) and wave_reached > int(cfg.get_value("progress", "best_wave", 0)):
		cfg.set_value("progress", "best_wave", wave_reached)
	var act_idx: = clampi(RunData.current_act, 1, maxi(1, RunData.max_acts))
	var act_layer: = clampi(RunData.get_current_layer() if in_map else RunData.current_wave, 0, maxi(RunData.max_waves, 1))
	var prev_act: = int(cfg.get_value("progress", "best_act", 1))
	var prev_layer: = int(cfg.get_value("progress", "best_act_layer", 0))
	if act_idx > prev_act or (act_idx == prev_act and act_layer > prev_layer):
		cfg.set_value("progress", "best_act", act_idx)
		cfg.set_value("progress", "best_act_layer", act_layer)
	if RunData.player_level > int(cfg.get_value("progress", "best_brain_level", 1)):
		cfg.set_value("progress", "best_brain_level", RunData.player_level)
	cfg.set_value("progress", "total_brain_cells", int(cfg.get_value("progress", "total_brain_cells", 0)) + RunData.total_brain_cells)

	var tkey: = "best_wave_" + RunData.selected_theme_id
	if ( not in_map or global_floor > 0) and wave_reached > int(cfg.get_value("progress", tkey, 0)):
		cfg.set_value("progress", tkey, wave_reached)

	var brain_id: = RunData.selected_brain_id if RunData.selected_brain_id != "" else RunData.selected_hero_id
	var diff_id: = RunData.difficulty_id if RunData.difficulty_id != "" else "normal"
	if brain_id != "":
		var b_key: = "best_floor_" + brain_id
		if global_floor > int(cfg.get_value("brain_progress", b_key, 0)):
			cfg.set_value("brain_progress", b_key, global_floor)
		var bd_key: = "%s_%s" % [b_key, diff_id]
		if global_floor > int(cfg.get_value("brain_progress", bd_key, 0)):
			cfg.set_value("brain_progress", bd_key, global_floor)

	if victory:
		cfg.set_value("progress", "total_clears", int(cfg.get_value("progress", "total_clears", 0)) + 1)
		var heroes: Array = cfg.get_value("progress", "cleared_heroes", [])
		if RunData.selected_hero_id != "" and not (RunData.selected_hero_id in heroes):
			heroes.append(RunData.selected_hero_id)
			cfg.set_value("progress", "cleared_heroes", heroes)
		if brain_id != "":
			var brains: Array = cfg.get_value("brain_progress", "cleared_brains", [])
			if not (brain_id in brains):
				brains.append(brain_id)
				cfg.set_value("brain_progress", "cleared_brains", brains)
			var bdiffs: Array = cfg.get_value("brain_progress", "cleared_brain_diffs", [])
			var combo: = "%s:%s" % [brain_id, diff_id]
			if not (combo in bdiffs):
				bdiffs.append(combo)
				cfg.set_value("brain_progress", "cleared_brain_diffs", bdiffs)
	cfg.save(SAVE_PATH)
	MetaProgressionService.record_run_end(victory, RunData)


static func get_theme_best_wave(theme_id: String) -> int: return int(_load_cfg().get_value("progress", "best_wave_" + theme_id, 0))
static func get_best_global_floor() -> int:
	var cfg: = _load_cfg()
	return maxi(int(cfg.get_value("progress", "best_global_floor", 0)), int(cfg.get_value("progress", "best_wave", 0)))
static func get_best_act() -> int: return int(_load_cfg().get_value("progress", "best_act", 1))
static func get_best_act_layer() -> int: return int(_load_cfg().get_value("progress", "best_act_layer", 0))
static func get_brain_best_floor(brain_id: String, diff_id: String = "") -> int: return int(_load_cfg().get_value("brain_progress", "best_floor_" + brain_id + (("_" + diff_id) if diff_id != "" else ""), 0))

static func is_brain_cleared(brain_id: String, diff_id: String = "") -> bool:
	var cfg: = _load_cfg()
	if diff_id != "":
		var bdiffs: Array = cfg.get_value("brain_progress", "cleared_brain_diffs", [])
		return ("%s:%s" % [brain_id, diff_id]) in bdiffs
	var brains: Array = cfg.get_value("brain_progress", "cleared_brains", [])
	return brain_id in brains

static func get_cleared_brain_diffs() -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = _load_cfg().get_value("brain_progress", "cleared_brain_diffs", [])
	if raw is Array:
		for item in (raw as Array): out.append(str(item))
	return out

static func is_hero_cleared(hero_id: String) -> bool: return hero_id in (_load_cfg().get_value("progress", "cleared_heroes", []) as Array)
static func get_total_clears() -> int: return int(_load_cfg().get_value("progress", "total_clears", 0))

static func _ensure_seen_terrains_cache() -> void :
	if _seen_terrains_loaded: return
	_seen_terrains_loaded = true;_seen_terrains_cache.clear()
	var raw_val: Variant = _load_cfg().get_value("tutorial", "seen_terrains", [])
	if raw_val is Array:
		for item in (raw_val as Array):
			var sid: = str(item)
			if sid != "" and not (sid in _seen_terrains_cache): _seen_terrains_cache.append(sid)

static func get_seen_terrains() -> Array[String]:
	_ensure_seen_terrains_cache()
	var copy_arr: Array[String] = []
	for sid in _seen_terrains_cache: copy_arr.append(sid)
	return copy_arr

static func has_seen_terrain(terrain_id: String) -> bool:
	if terrain_id == "": return true
	_ensure_seen_terrains_cache();return terrain_id in _seen_terrains_cache

static func mark_terrain_seen(terrain_id: String) -> void :
	if terrain_id == "": return
	_ensure_seen_terrains_cache()
	if terrain_id in _seen_terrains_cache: return
	_seen_terrains_cache.append(terrain_id)
	var cfg: = _load_cfg(); var out_arr: Array = []
	for sid in _seen_terrains_cache: out_arr.append(sid)
	cfg.set_value("tutorial", "seen_terrains", out_arr);cfg.save(SAVE_PATH)

static func reset_seen_terrains() -> void :
	_seen_terrains_loaded = true;_seen_terrains_cache.clear()
	var cfg: = _load_cfg();cfg.set_value("tutorial", "seen_terrains", []);cfg.save(SAVE_PATH)

static func _ensure_seen_hints_cache() -> void :
	if _seen_hints_loaded: return
	_seen_hints_loaded = true;_seen_hints_cache.clear()
	var raw_val: Variant = _load_cfg().get_value("tutorial", "seen_hints", [])
	if raw_val is Array:
		for item in (raw_val as Array):
			var sid: = str(item)
			if sid != "" and not (sid in _seen_hints_cache): _seen_hints_cache.append(sid)

static func has_seen_hint(hint_id: String) -> bool:
	if hint_id == "": return true
	_ensure_seen_hints_cache();return hint_id in _seen_hints_cache

static func mark_hint_seen(hint_id: String) -> void :
	if hint_id == "": return
	_ensure_seen_hints_cache()
	if hint_id in _seen_hints_cache: return
	_seen_hints_cache.append(hint_id)
	var cfg: = _load_cfg(); var out_arr: Array = []
	for sid in _seen_hints_cache: out_arr.append(sid)
	cfg.set_value("tutorial", "seen_hints", out_arr);cfg.save(SAVE_PATH)

static func reset_seen_hints() -> void :
	_seen_hints_loaded = true;_seen_hints_cache.clear()
	var cfg: = _load_cfg();cfg.set_value("tutorial", "seen_hints", []);cfg.save(SAVE_PATH)

static func _ensure_audio_cache() -> void :
	if _audio_loaded: return
	_audio_loaded = true; var cfg: = _load_cfg()
	_audio_cache["bgm"] = clampf(float(cfg.get_value("audio", "bgm_volume", 0.72)), 0.0, 1.0)
	_audio_cache["sfx"] = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	_audio_cache["muted"] = bool(cfg.get_value("audio", "muted", false))

static func get_audio_bgm_volume() -> float: _ensure_audio_cache();return float(_audio_cache.get("bgm", 0.72))
static func get_audio_sfx_volume() -> float: _ensure_audio_cache();return float(_audio_cache.get("sfx", 0.85))
static func is_audio_muted() -> bool: _ensure_audio_cache();return bool(_audio_cache.get("muted", false))


static func set_audio_settings(bgm_vol: float, sfx_vol: float, muted: bool) -> void :
	_audio_loaded = true
	_audio_cache["bgm"] = clampf(bgm_vol, 0.0, 1.0)
	_audio_cache["sfx"] = clampf(sfx_vol, 0.0, 1.0)
	_audio_cache["muted"] = muted
	var cfg: = _load_cfg()
	cfg.set_value("audio", "bgm_volume", _audio_cache["bgm"])
	cfg.set_value("audio", "sfx_volume", _audio_cache["sfx"])
	cfg.set_value("audio", "muted", muted)
	cfg.save(SAVE_PATH)
