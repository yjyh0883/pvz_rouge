extends RefCounted
class_name AlmanacFlavorCatalog

## 图鉴趣味短评只读加载器（零 Autoload 静态引用）
## - 优先使用 data/almanac_flavors.json（提取自本地原版 LawnStrings + 原创补全）
## - 仅在已收录/已遭遇单位底部展示，不修改共享 .tres 资源

const DATA_PATH := "res://data/almanac_flavors.json"

static var _loaded: bool = false
static var _plants: Dictionary = {}
static var _zombies: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(DATA_PATH):
		return
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var d := parsed as Dictionary
		if d.get("plants") is Dictionary:
			_plants = d["plants"] as Dictionary
		if d.get("zombies") is Dictionary:
			_zombies = d["zombies"] as Dictionary


static func get_plant_flavor(plant_id: String) -> String:
	_ensure_loaded()
	return str(_plants.get(plant_id, ""))


static func get_zombie_flavor(zombie_id: String) -> String:
	_ensure_loaded()
	return str(_zombies.get(zombie_id, ""))
