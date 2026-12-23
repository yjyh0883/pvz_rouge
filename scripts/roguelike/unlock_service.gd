extends RefCounted
class_name UnlockService

## 图鉴收录与条件解锁服务（内存缓存 + 关键节点批量落盘，零 Autoload 静态引用）

const SAVE_PATH := "user://pvz_brotato_save.cfg"

static var bypass_for_test: bool = false; static var debug_unlock_plants: bool = false
static var test_isolate_disk: bool = false
static var _loaded: bool = false; static var _dirty: bool = false; static var _backfilled: bool = false
static var _unlocked: Dictionary = {"plant": {}, "item": {}, "relic": {}}
static var _discovered: Dictionary = {"plant": {}, "item": {}, "relic": {}}
static var _picks: Dictionary = {"plant": {}, "item": {}, "relic": {}}
static var _zombie_kills: Dictionary = {}
static var _stats: Dictionary = {}
static var _unique_stats: Dictionary = {}
static var _pending_slips: Array[Dictionary] = []


static func reset_cache_from_disk() -> void:
	_loaded = false
	_dirty = false
	_ensure_loaded()


static func snapshot_state() -> Dictionary:
	_ensure_loaded()
	return {
		"bypass": bypass_for_test, "backfilled": _backfilled,
		"unlocked": _unlocked.duplicate(true), "discovered": _discovered.duplicate(true),
		"picks": _picks.duplicate(true), "zombie_kills": _zombie_kills.duplicate(true),
		"stats": _stats.duplicate(true), "unique_stats": _unique_stats.duplicate(true),
	}


static func restore_state(snap: Dictionary, save_disk: bool = true) -> void:
	_loaded = true
	bypass_for_test = bool(snap.get("bypass", false))
	_backfilled = bool(snap.get("backfilled", false))
	_unlocked = (snap.get("unlocked", {"plant": {}, "item": {}, "relic": {}}) as Dictionary).duplicate(true)
	_discovered = (snap.get("discovered", {"plant": {}, "item": {}, "relic": {}}) as Dictionary).duplicate(true)
	_picks = (snap.get("picks", {"plant": {}, "item": {}, "relic": {}}) as Dictionary).duplicate(true)
	_zombie_kills = (snap.get("zombie_kills", {}) as Dictionary).duplicate(true)
	_stats = (snap.get("stats", {}) as Dictionary).duplicate(true)
	_unique_stats = (snap.get("unique_stats", {}) as Dictionary).duplicate(true)
	_dirty = save_disk
	if save_disk: flush()


static func _arr_to_set(val: Variant) -> Dictionary:
	var out: Dictionary = {}
	if val is Array:
		for v in (val as Array):
			var s := str(v)
			if s != "": out[s] = true
	return out


static func _ensure_loaded() -> void:
	if _loaded: return
	_loaded = true
	_unlocked = {"plant": {}, "item": {}, "relic": {}}
	_discovered = {"plant": {}, "item": {}, "relic": {}}
	_picks = {"plant": {}, "item": {}, "relic": {}}
	_zombie_kills = {}; _stats = {}; _unique_stats = {}
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH) and cfg.load(SAVE_PATH) == OK:
		_backfilled = bool(cfg.get_value("unlocks", "backfilled", false))
		for k: String in ["plant", "item", "relic"]:
			_unlocked[k] = _arr_to_set(cfg.get_value("unlocks", k + "s", []))
			_discovered[k] = _arr_to_set(cfg.get_value("almanac", "discovered_" + k + "s", []))
			var pk: Variant = cfg.get_value("almanac", k + "_picks", {})
			if pk is Dictionary: _picks[k] = (pk as Dictionary).duplicate(true)
		var zk: Variant = cfg.get_value("almanac", "zombie_kills", {})
		if zk is Dictionary: _zombie_kills = (zk as Dictionary).duplicate(true)
		var ms: Variant = cfg.get_value("meta_stats", "counters", {})
		if ms is Dictionary: _stats = (ms as Dictionary).duplicate(true)
		var us: Variant = cfg.get_value("meta_stats", "uniques", {})
		if us is Dictionary:
			for uk in (us as Dictionary):
				_unique_stats[str(uk)] = _arr_to_set((us as Dictionary)[uk])
		if not _backfilled:
			_backfill_from_legacy_cfg(cfg)
	else:
		_backfilled = true


static func _backfill_from_legacy_cfg(cfg: ConfigFile) -> void:
	_backfilled = true
	var clears := int(cfg.get_value("progress", "total_clears", 0))
	var brains: Array = cfg.get_value("brain_progress", "cleared_brains", []) as Array if cfg.get_value("brain_progress", "cleared_brains", []) is Array else []
	var bdiffs: Array = cfg.get_value("brain_progress", "cleared_brain_diffs", []) as Array if cfg.get_value("brain_progress", "cleared_brain_diffs", []) is Array else []
	if clears >= 1:
		_stats["max_act_cleared"] = maxi(int(_stats.get("max_act_cleared", 0)), 3)
	var has_hard := false
	for bd in bdiffs:
		var s := str(bd)
		if s.ends_with(":hard") or s.ends_with(":nightmare"): has_hard = true
	if has_hard:
		_stats["hard_act1_boss_wins"] = maxi(int(_stats.get("hard_act1_boss_wins", 0)), 1)
		_stats["eternal_night_prog"] = maxi(int(_stats.get("eternal_night_prog", 0)), 6)
	if clears >= 1 or not brains.is_empty():
		_dirty = true
		evaluate_unlocks(false)
		flush()


static func flush() -> void:
	if not _dirty: return
	_dirty = false
	var cfg := ConfigFile.new()
	if not test_isolate_disk and FileAccess.file_exists(SAVE_PATH): cfg.load(SAVE_PATH)
	cfg.set_value("unlocks", "backfilled", _backfilled)
	for k: String in ["plant", "item", "relic"]:
		var uk: Array = (_unlocked[k] as Dictionary).keys(); uk.sort()
		var dk: Array = (_discovered[k] as Dictionary).keys(); dk.sort()
		cfg.set_value("unlocks", k + "s", uk)
		cfg.set_value("almanac", "discovered_" + k + "s", dk)
		cfg.set_value("almanac", k + "_picks", (_picks[k] as Dictionary).duplicate())
	cfg.set_value("almanac", "zombie_kills", _zombie_kills.duplicate())
	cfg.set_value("meta_stats", "counters", _stats.duplicate())
	var us_out: Dictionary = {}
	for uk in _unique_stats:
		var arr: Array = (_unique_stats[uk] as Dictionary).keys(); arr.sort()
		us_out[uk] = arr
	cfg.set_value("meta_stats", "uniques", us_out)
	cfg.save(SAVE_PATH)


static func is_unlocked(kind: String, id: String) -> bool:
	if bypass_for_test or (kind == "plant" and debug_unlock_plants and OS.is_debug_build()): return true
	if not UnlockCatalog.is_gated(kind, id): return true
	_ensure_loaded()
	return (_unlocked[kind] as Dictionary).has(id)

static func is_plant_unlocked(pid: String) -> bool: return is_unlocked("plant", pid)
static func is_item_unlocked(iid: String) -> bool: return is_unlocked("item", iid)
static func is_relic_unlocked(rid: String) -> bool: return is_unlocked("relic", rid)


static func is_discovered(kind: String, id: String) -> bool:
	_ensure_loaded()
	return (_discovered[kind] as Dictionary).has(id)


static func get_pick_count(kind: String, id: String) -> int:
	_ensure_loaded()
	return int((_picks[kind] as Dictionary).get(id, 0))


static func get_zombie_kills(zid: String) -> int:
	_ensure_loaded()
	return int(_zombie_kills.get(zid, 0))


static func mark_discovered(kind: String, id: String, count_pick: bool = false, flush_now: bool = false) -> void:
	if id == "" or not _discovered.has(kind): return
	_ensure_loaded()
	(_discovered[kind] as Dictionary)[id] = true
	if count_pick:
		var pm := _picks[kind] as Dictionary
		pm[id] = int(pm.get(id, 0)) + 1
	_dirty = true
	if flush_now: flush()


static func add_stat(key: String, delta: int = 1, flush_now: bool = false) -> void:
	if delta == 0: return
	_ensure_loaded()
	_stats[key] = int(_stats.get(key, 0)) + delta
	_dirty = true
	if flush_now: flush()


static func set_stat_max(key: String, val: int, flush_now: bool = false) -> void:
	_ensure_loaded()
	if val > int(_stats.get(key, 0)):
		_stats[key] = val
		_dirty = true
		if flush_now: flush()


static func add_unique_stat(key: String, token: String, flush_now: bool = false) -> void:
	if token == "": return
	_ensure_loaded()
	if not _unique_stats.has(key): _unique_stats[key] = {}
	var s := _unique_stats[key] as Dictionary
	if not s.has(token):
		s[token] = true
		_dirty = true
		if flush_now: flush()


static func record_zombie_kill(zd: ZombieData, is_elite: bool, is_boss: bool) -> void:
	if zd == null: return
	_ensure_loaded()
	_zombie_kills[zd.zombie_id] = int(_zombie_kills.get(zd.zombie_id, 0)) + 1
	if zd.lane_affinity in ["water", "both"] or ("aquatic" in zd.theme_tags) or zd.trait_id in ["balloon_fly", "dolphin_leap"]:
		_stats["water_air_kills"] = int(_stats.get("water_air_kills", 0)) + 1
	if is_elite: _stats["total_elites_killed"] = int(_stats.get("total_elites_killed", 0)) + 1
	if is_boss: _stats["total_bosses_killed"] = int(_stats.get("total_bosses_killed", 0)) + 1
	_dirty = true


static func _get_stat_value(stat_key: String, cfg_cache: ConfigFile = null) -> int:
	_ensure_loaded()
	if stat_key == "total_clears":
		var cfg := cfg_cache if cfg_cache != null else (ConfigFile.new() if test_isolate_disk else ConfigFile.new())
		if cfg_cache == null and not test_isolate_disk and FileAccess.file_exists(SAVE_PATH): cfg.load(SAVE_PATH)
		return maxi(int(_stats.get("total_clears", 0)), int(cfg.get_value("progress", "total_clears", 0)))
	if stat_key == "cleared_brains_count":
		var cfg := cfg_cache if cfg_cache != null else ConfigFile.new()
		if cfg_cache == null and not test_isolate_disk and FileAccess.file_exists(SAVE_PATH): cfg.load(SAVE_PATH)
		var arr: Variant = cfg.get_value("brain_progress", "cleared_brains", [])
		return maxi(int(_stats.get("cleared_brains_count", 0)), (arr as Array).size() if arr is Array else 0)
	if stat_key == "seen_weathers_count":
		return (_unique_stats.get("seen_weathers", {}) as Dictionary).size()
	return int(_stats.get(stat_key, 0))


static func get_rule_progress(kind: String, id: String) -> Dictionary:
	_ensure_loaded()
	var rule := UnlockCatalog.get_rule(kind, id)
	if rule.is_empty():
		return {"unlocked": true, "cur": 1, "target": 1, "desc": "初始解锁"}
	var target := maxi(1, int(rule.get("target", 1)))
	var cur := mini(target, _get_stat_value(str(rule.get("stat", ""))))
	var unl := (_unlocked[kind] as Dictionary).has(id)
	return {"unlocked": unl, "cur": target if unl else cur, "target": target, "desc": str(rule.get("desc", ""))}


static func evaluate_unlocks(flush_now: bool = true) -> Array[Dictionary]:
	_ensure_loaded()
	var cfg := ConfigFile.new()
	if not test_isolate_disk and FileAccess.file_exists(SAVE_PATH): cfg.load(SAVE_PATH)
	var newly: Array[Dictionary] = []
	for pass_idx in range(2):
		for rule in UnlockCatalog.RULES:
			var k := str(rule["kind"]); var rid := str(rule["id"])
			if (_unlocked[k] as Dictionary).has(rid): continue
			var pk := str(rule.get("prereq_kind", "")); var pid := str(rule.get("prereq_id", ""))
			if pk != "" and pid != "" and not (_unlocked[pk] as Dictionary).has(pid): continue
			var target := maxi(1, int(rule.get("target", 1)))
			if _get_stat_value(str(rule.get("stat", "")), cfg) >= target:
				(_unlocked[k] as Dictionary)[rid] = true
				_dirty = true
				var slip := rule.duplicate(true)
				slip["unlock_label"] = "已解锁%s「%s」" % [UnlockCatalog.get_kind_label(k), str(rule["name"])]
				slip["icon_path"] = str(rule.get("icon", "res://assets/ui/icon_trophy.png"))
				newly.append(slip)
	if flush_now and _dirty: flush()
	return newly


static func evaluate_and_queue(flush_now: bool = true) -> Array[Dictionary]:
	var newly := evaluate_unlocks(flush_now)
	for s in newly:
		_pending_slips.append(s)
	return newly


static func consume_pending_slips() -> Array[Dictionary]:
	var out := _pending_slips.duplicate(true)
	_pending_slips.clear()
	return out


static func unlock_all(flush_now: bool = true) -> void:
	_ensure_loaded()
	for rule in UnlockCatalog.RULES:
		(_unlocked[str(rule["kind"])] as Dictionary)[str(rule["id"])] = true
	_dirty = true
	if flush_now: flush()


static func get_entry_state(kind: String, id: String) -> String:
	if not is_unlocked(kind, id): return "locked"
	if is_discovered(kind, id): return "discovered"
	return "unlocked"


static func get_global_summary(plant_ids: Array, item_ids: Array, relic_ids: Array) -> Dictionary:
	_ensure_loaded()
	var unl := 0; var disc := 0; var total := plant_ids.size() + item_ids.size() + relic_ids.size()
	for pid in plant_ids:
		var s := get_entry_state("plant", str(pid))
		if s != "locked": unl += 1
		if s == "discovered": disc += 1
	for iid in item_ids:
		var s := get_entry_state("item", str(iid))
		if s != "locked": unl += 1
		if s == "discovered": disc += 1
	for rid in relic_ids:
		var s := get_entry_state("relic", str(rid))
		if s != "locked": unl += 1
		if s == "discovered": disc += 1
	return {"total": total, "unlocked": unl, "discovered": disc}
