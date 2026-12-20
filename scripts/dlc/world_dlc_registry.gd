extends RefCounted
class_name WorldDLCRegistry

## 世界 DLC 注册与挂载器（预留类似 PvZ2 世界模式的扩展包接口）
## 主线仅开放经典草坪，DLC 目录中的扩展包或外部 .pck 可通过本类无侵入挂载

const BASE_WORLD_ID := "day_frontyard"
const DLC_SCAN_DIRS := ["res://dlc/worlds", "user://dlc/worlds"]

static var _mounted_packs: Dictionary = {}


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func get_base_world() -> ThemeData:
	var dr := _get_data_registry()
	return dr.call("get_theme", BASE_WORLD_ID) as ThemeData if dr else null


static func is_world_playable(th: ThemeData) -> bool:
	if th == null:
		return false
	if not th.is_dlc:
		return true
	return th.dlc_pack_id != "" and _mounted_packs.has(th.dlc_pack_id)


static func get_playable_worlds() -> Array[ThemeData]:
	var result: Array[ThemeData] = []
	var dr := _get_data_registry()
	if dr == null:
		return result
	var all_themes: Array = dr.call("get_all_themes")
	for th_item in all_themes:
		var th := th_item as ThemeData
		if is_world_playable(th):
			result.append(th)
	return result


static func get_coming_soon_worlds() -> Array[ThemeData]:
	var result: Array[ThemeData] = []
	var dr := _get_data_registry()
	if dr == null:
		return result
	var all_themes: Array = dr.call("get_all_themes")
	for th_item in all_themes:
		var th := th_item as ThemeData
		if th != null and not is_world_playable(th):
			result.append(th)
	return result


static func scan_and_mount_installed_dlcs() -> int:
	var mounted_count: int = 0
	for dir_path: String in DLC_SCAN_DIRS:
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		var seen: Dictionary = {}
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir():
				var clean := fname.trim_suffix(".remap") if fname.ends_with(".tres.remap") else (fname if (fname.ends_with(".tres") or fname.ends_with(".res")) else "")
				if clean != "" and not seen.has(clean):
					seen[clean] = true
					var full_path := dir_path + "/" + clean
					var pkg := load(full_path) as WorldDLCPackage
					if pkg != null and register_package(pkg):
						mounted_count += 1
			fname = dir.get_next()
		dir.list_dir_end()
	return mounted_count


static func mount_pck_world(pck_path: String) -> bool:
	if pck_path == "" or not FileAccess.file_exists(pck_path):
		return false
	if not ProjectSettings.load_resource_pack(pck_path, true):
		return false
	return scan_and_mount_installed_dlcs() > 0


static func register_package(pkg: WorldDLCPackage) -> bool:
	if pkg == null or pkg.pack_id == "":
		return false
	_mounted_packs[pkg.pack_id] = pkg
	var dr := _get_data_registry()
	if dr != null and dr.has_method("register_dlc_package"):
		dr.call("register_dlc_package", pkg)
	return true
