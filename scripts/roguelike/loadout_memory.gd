extends RefCounted
class_name LoadoutMemory

## 跨关/跨局记忆「上次出战选卡」（写入 user://pvz_brotato_save.cfg 的 [prefs] 段，零 Autoload 静态引用）

const SAVE_PATH := "user://pvz_brotato_save.cfg"
const SECTION := "prefs"
const KEY := "last_loadout"

static var _loaded: bool = false
static var _cache: Array[String] = []


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_cache.clear()
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH) and cfg.load(SAVE_PATH) == OK:
		var raw: Variant = cfg.get_value(SECTION, KEY, [])
		if raw is Array:
			for item in (raw as Array):
				var pid := str(item).strip_edges()
				if pid != "" and not (pid in _cache):
					_cache.append(pid)


static func get_raw_last() -> Array[String]:
	_ensure_loaded()
	return _cache.duplicate()


static func get_usable_last(deck: Array, card_slots: int) -> Array[String]:
	_ensure_loaded()
	if _cache.is_empty():
		return []
	return LoadoutService.sanitize_loadout(deck, _cache, card_slots, true)


static func save_last(loadout: Array) -> void:
	var clean: Array[String] = []
	for item in loadout:
		var pid := str(item).strip_edges()
		if pid != "" and not (pid in clean):
			clean.append(pid)
	if clean.is_empty():
		return
	_loaded = true
	_cache = clean.duplicate()
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		cfg.load(SAVE_PATH)
	var out: Array = []
	for pid in _cache:
		out.append(pid)
	cfg.set_value(SECTION, KEY, out)
	cfg.save(SAVE_PATH)


static func reset_cache() -> void:
	_loaded = false
	_cache.clear()


static func clear_memory() -> void:
	_loaded = true
	_cache.clear()
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		cfg.load(SAVE_PATH)
		cfg.set_value(SECTION, KEY, [])
		cfg.save(SAVE_PATH)
