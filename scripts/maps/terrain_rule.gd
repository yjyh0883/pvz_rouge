extends RefCounted
class_name TerrainRule

## 插件化地形规则策略表
## 统一处理地形种植准入、植物加成、僵尸移速与视觉标记

enum TerrainType { GRASS, WATER, ICE, GRAVE, POWER_TILE }


static func can_place_plant(terrain: int, plant_data: PlantData) -> bool:
	if plant_data == null:
		return false
	match terrain:
		TerrainType.GRAVE:
			return false
		TerrainType.WATER:
			return "aquatic" in plant_data.tags
		_:
			return true


static func get_plant_damage_mult(terrain: int) -> float:
	if terrain == TerrainType.POWER_TILE:
		return 1.25
	return 1.0


static func get_plant_speed_mult(terrain: int) -> float:
	match terrain:
		TerrainType.POWER_TILE:
			return 1.20
		TerrainType.ICE:
			return 0.90
		_:
			return 1.0


static func get_zombie_speed_mult(terrain: int) -> float:
	if terrain == TerrainType.ICE:
		return 1.35
	return 1.0


static func get_terrain_label(terrain: int) -> String:
	match terrain:
		TerrainType.GRASS:
			return "草地"
		TerrainType.WATER:
			return "水面"
		TerrainType.ICE:
			return "冰面(僵速+35%)"
		TerrainType.GRAVE:
			return "墓碑(禁种)"
		TerrainType.POWER_TILE:
			return "能量砖(伤+25%/速+20%)"
	return "草地"


static func get_terrain_tint(terrain: int) -> Color:
	match terrain:
		TerrainType.WATER:
			return Color(0.18, 0.55, 0.92, 0.45)
		TerrainType.ICE:
			return Color(0.55, 0.88, 1.0, 0.42)
		TerrainType.GRAVE:
			return Color(0.18, 0.14, 0.22, 0.55)
		TerrainType.POWER_TILE:
			return Color(0.25, 0.95, 0.72, 0.28)
		_:
			return Color(0, 0, 0, 0)
