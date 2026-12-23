extends Node

## 数据注册中心 (DataRegistry) - 自动加载单例
## 扫描并管理 plants / zombies / heroes / items / themes / maps / upgrades

var _plants: Dictionary = {}
var _zombies: Dictionary = {}
var _upgrades: Dictionary = {}
var _heroes: Dictionary = {}
var _items: Dictionary = {}
var _themes: Dictionary = {}
var _maps: Dictionary = {}
var _custom_env_hazards: Dictionary = {}


func _ready() -> void:
	_load_all_resources()
	WorldDLCRegistry.scan_and_mount_installed_dlcs()
	print("[DataRegistry] 加载完成: %d 植物, %d 僵尸, %d 流派, %d 饰品, %d 主题, %d 地图" % [
		_plants.size(), _zombies.size(), _heroes.size(), _items.size(), _themes.size(), _maps.size()
	])


func _load_all_resources() -> void:
	_scan_dir("res://resources/plants", PlantData, "plant_id", _plants)
	_scan_dir("res://resources/zombies", ZombieData, "zombie_id", _zombies)
	_scan_dir("res://resources/upgrades", UpgradeData, "upgrade_id", _upgrades)
	_scan_dir("res://resources/heroes", HeroPresetData, "hero_id", _heroes)
	_scan_dir("res://resources/items", ItemData, "item_id", _items)
	_scan_dir("res://resources/themes", ThemeData, "theme_id", _themes)
	_scan_dir("res://resources/maps", BattleMapData, "map_id", _maps)


func _scan_dir(dir_path: String, expected_type: Variant, id_prop: String, target: Dictionary) -> void:
	target.clear()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			# 导出包内 .tres 会被转换成二进制的 .res 并生成 .remap 映射，故三种都要识别并去重
			var clean := file_name.trim_suffix(".remap") if file_name.ends_with(".tres.remap") else (file_name if (file_name.ends_with(".tres") or file_name.ends_with(".res")) else "")
			if clean != "" and not (clean in files):
				files.append(clean)
		file_name = dir.get_next()
	dir.list_dir_end()
	files.sort()

	for f in files:
		var res := load(dir_path + "/" + f)
		if res != null and is_instance_of(res, expected_type):
			var rid := str(res.get(id_prop))
			if rid != "":
				target[rid] = res


func get_plant(plant_id: String) -> PlantData:
	return _plants.get(plant_id, null) as PlantData


func get_zombie(zombie_id: String) -> ZombieData:
	return _zombies.get(zombie_id, null) as ZombieData


func get_upgrade(upgrade_id: String) -> UpgradeData:
	return _upgrades.get(upgrade_id, null) as UpgradeData


func get_hero(hero_id: String) -> HeroPresetData:
	return _heroes.get(hero_id, null) as HeroPresetData


func get_item(item_id: String) -> ItemData:
	return _items.get(item_id, null) as ItemData


func get_theme(theme_id: String) -> ThemeData:
	return _themes.get(theme_id, null) as ThemeData


func get_battle_map(map_id: String) -> BattleMapData:
	return _maps.get(map_id, null) as BattleMapData


func get_all_plant_ids() -> Array:
	return _plants.keys()


func get_all_zombie_ids() -> Array:
	return _zombies.keys()


func get_all_upgrade_ids() -> Array:
	return _upgrades.keys()


func get_all_zombies() -> Array[ZombieData]:
	var list: Array[ZombieData] = []
	for key in _zombies:
		list.append(_zombies[key])
	return list


func get_all_heroes() -> Array[HeroPresetData]:
	var list: Array[HeroPresetData] = []
	for key in _heroes:
		list.append(_heroes[key])
	return list


func get_all_themes() -> Array[ThemeData]:
	var list: Array[ThemeData] = []
	for key in _themes:
		list.append(_themes[key])
	return list


func get_all_items() -> Array[ItemData]:
	var list: Array[ItemData] = []
	for key in _items:
		list.append(_items[key])
	return list


func query_plants_by_tags(pool_tags: Array[String]) -> Array[PlantData]:
	var result: Array[PlantData] = []
	for key in _plants:
		var pd: PlantData = _plants[key]
		if _shares_tag(pd.theme_tags, pool_tags):
			result.append(pd)
	return result


func query_zombies_by_tags(pool_tags: Array[String], max_threat: int = 999) -> Array[ZombieData]:
	var result: Array[ZombieData] = []
	for key in _zombies:
		var zd: ZombieData = _zombies[key]
		if ZombieNaturalPool.allows(zd.zombie_id) and zd.threat_cost <= max_threat and _shares_tag(zd.theme_tags, pool_tags):
			result.append(zd)
	return result


func query_items_by_tags(pool_tags: Array[String]) -> Array[ItemData]:
	var result: Array[ItemData] = []
	for key in _items:
		var it: ItemData = _items[key]
		if _shares_tag(it.theme_tags, pool_tags):
			result.append(it)
	return result


func get_custom_env_hazards() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for key in _custom_env_hazards:
		var item: Dictionary = _custom_env_hazards[key]
		list.append(item.duplicate(true))
	return list


func register_dlc_package(pkg: Resource) -> void:
	if pkg == null:
		return
	var t_path: String = str(pkg.get("theme_resource_path"))
	if t_path != "" and ResourceLoader.exists(t_path):
		var th := load(t_path) as ThemeData
		if th != null and th.theme_id != "":
			if th.bgm_id == "" and str(pkg.get("bgm_id")) != "":
				th.bgm_id = str(pkg.get("bgm_id"))
			if th.boss_bgm_id == "" and str(pkg.get("boss_bgm_id")) != "":
				th.boss_bgm_id = str(pkg.get("boss_bgm_id"))
			if th.boss_skill_config_path == "" and str(pkg.get("boss_skill_config_path")) != "":
				th.boss_skill_config_path = str(pkg.get("boss_skill_config_path"))
			_themes[th.theme_id] = th

	_register_extra_paths(pkg.get("battle_map_paths"), BattleMapData, "map_id", _maps)
	_register_extra_paths(pkg.get("extra_plant_paths"), PlantData, "plant_id", _plants)
	_register_extra_paths(pkg.get("extra_zombie_paths"), ZombieData, "zombie_id", _zombies)
	_register_extra_paths(pkg.get("extra_item_paths"), ItemData, "item_id", _items)

	var hazards: Variant = pkg.get("custom_env_hazards")
	if hazards is Array:
		for h in hazards:
			if h is Dictionary and str(h.get("id", "")) != "":
				_custom_env_hazards[str(h["id"])] = h.duplicate(true)


func _register_extra_paths(paths_var: Variant, expected_type: Variant, id_prop: String, target: Dictionary) -> void:
	if not (paths_var is Array):
		return
	for p_item in paths_var:
		var p := str(p_item)
		if p != "" and ResourceLoader.exists(p):
			var res := load(p)
			if res != null and is_instance_of(res, expected_type):
				var rid := str(res.get(id_prop))
				if rid != "":
					target[rid] = res


func _shares_tag(item_tags: Array[String], pool_tags: Array[String]) -> bool:
	if item_tags.is_empty():
		return true
	for t in item_tags:
		if t in pool_tags:
			return true
	return false
