extends Node

## =============================================================================
## 数据注册中心 (DataRegistry) - 自动加载单例
## =============================================================================
## 这是项目的核心数据管理模块，负责在游戏启动时自动扫描并加载
## resources/ 目录下所有 .tres 资源文件，建立 ID → 数据 的映射表。
##
## 核心设计理念：
##   - 零代码添加新内容：只需在对应目录下创建新的 .tres 文件
##   - 单一数据源：所有模块通过 DataRegistry 获取数据，避免分散定义
##   - 轻松扩展：新增植物/僵尸/关卡类型无需修改任何代码
##
## 使用方式：
##   var plant_data = DataRegistry.get_plant("peashooter")
##   var zombie_data = DataRegistry.get_zombie("basic")
##   var level_list = DataRegistry.get_all_levels()
## =============================================================================

# =============================================================================
# 数据存储字典
# =============================================================================

## 植物数据字典：plant_id → PlantData
var _plants: Dictionary = {}

## 僵尸数据字典：zombie_id → ZombieData
var _zombies: Dictionary = {}

## 强化项数据字典：upgrade_id → UpgradeData
var _upgrades: Dictionary = {}

## 可用植物 ID 列表（通常为 peasper + sunflower 初始可用）
var _available_plants: Array[String] = ["peashooter", "sunflower"]


## =============================================================================
## 初始化
## =============================================================================

func _ready() -> void:
	_load_all_resources()
	print("[DataRegistry] 初始化完成：加载 %d 种植物，%d 种僵尸，%d 个强化项" % [
		_plants.size(), _zombies.size(), _upgrades.size()
	])


## 扫描并加载所有数据资源文件
func _load_all_resources() -> void:
	_load_plant_resources()
	_load_zombie_resources()
	_load_upgrade_resources()


## 加载 resources/plants/ 目录下所有 .tres 文件
func _load_plant_resources() -> void:
	_plants.clear()
	var dir := DirAccess.open("res://resources/plants")
	if dir == null:
		push_warning("[DataRegistry] 无法打开 resources/plants/ 目录")
		return

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var resource := load("res://resources/plants/" + file_name) as PlantData
			if resource and resource.plant_id != "":
				_plants[resource.plant_id] = resource
				print("[DataRegistry] 加载植物: %s (%s)" % [resource.plant_id, resource.plant_name])
		file_name = dir.get_next()
	dir.list_dir_end()


## 加载 resources/zombies/ 目录下所有 .tres 文件
func _load_zombie_resources() -> void:
	_zombies.clear()
	var dir := DirAccess.open("res://resources/zombies")
	if dir == null:
		push_warning("[DataRegistry] 无法打开 resources/zombies/ 目录")
		return

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var resource := load("res://resources/zombies/" + file_name) as ZombieData
			if resource and resource.zombie_id != "":
				_zombies[resource.zombie_id] = resource
				print("[DataRegistry] 加载僵尸: %s (%s)" % [resource.zombie_id, resource.zombie_name])
		file_name = dir.get_next()
	dir.list_dir_end()


## 加载 resources/upgrades/ 目录下所有 .tres 文件
func _load_upgrade_resources() -> void:
	_upgrades.clear()
	var dir := DirAccess.open("res://resources/upgrades")
	if dir == null:
		push_warning("[DataRegistry] 无法打开 resources/upgrades/ 目录")
		return

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var resource := load("res://resources/upgrades/" + file_name) as UpgradeData
			if resource and resource.upgrade_id != "":
				_upgrades[resource.upgrade_id] = resource
		file_name = dir.get_next()
	dir.list_dir_end()


# =============================================================================
# 公共查询接口
# =============================================================================

## 根据 ID 获取植物数据
func get_plant(plant_id: String) -> PlantData:
	if _plants.has(plant_id):
		return _plants[plant_id]
	push_warning("[DataRegistry] 未找到植物数据: %s" % plant_id)
	return null


## 根据 ID 获取僵尸数据
func get_zombie(zombie_id: String) -> ZombieData:
	if _zombies.has(zombie_id):
		return _zombies[zombie_id]
	push_warning("[DataRegistry] 未找到僵尸数据: %s" % zombie_id)
	return null


## 根据 ID 获取强化项数据
func get_upgrade(upgrade_id: String) -> UpgradeData:
	if _upgrades.has(upgrade_id):
		return _upgrades[upgrade_id]
	return null


## 获取所有植物 ID 列表
func get_all_plant_ids() -> Array:
	var ids: Array[String] = []
	for key in _plants:
		ids.append(key)
	return ids


## 获取所有僵尸 ID 列表
func get_all_zombie_ids() -> Array:
	var ids: Array[String] = []
	for key in _zombies:
		ids.append(key)
	return ids


## 获取所有强化项 ID 列表
func get_all_upgrade_ids() -> Array:
	var ids: Array[String] = []
	for key in _upgrades:
		ids.append(key)
	return ids


## 获取所有僵尸数据（用于难度筛选）
func get_all_zombies() -> Array:
	var list: Array[ZombieData] = []
	for key in _zombies:
		list.append(_zombies[key])
	return list


## 获取所有强化项数据
func get_all_upgrades() -> Array:
	var list: Array[UpgradeData] = []
	for key in _upgrades:
		list.append(_upgrades[key])
	return list


# =============================================================================
# 可用植物管理
# =============================================================================

## 获取当前可用的植物 ID 列表
func get_available_plants() -> Array[String]:
	return _available_plants


## 解锁新植物（通过奖励系统调用）
func unlock_plant(plant_id: String) -> void:
	if plant_id not in _available_plants:
		_available_plants.append(plant_id)
		print("[DataRegistry] 解锁植物: %s" % plant_id)


## 检查植物是否已解锁
func is_plant_unlocked(plant_id: String) -> bool:
	return plant_id in _available_plants


## 重置可用植物列表（新游戏开始时调用）
func reset_available_plants() -> void:
	_available_plants = ["peashooter", "sunflower"]