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


static func get_terrain_meta(terrain: int) -> Dictionary:
	match terrain:
		TerrainType.POWER_TILE:
			return {
				"id": "power_tile",
				"name": "能量砖",
				"tag": "增益地形",
				"badge": "⚡能量",
				"swatch": Color(0.25, 0.95, 0.72, 0.85),
				"accent": Color(0.38, 1.0, 0.75, 1.0),
				"desc": "种在此格的植物：\n· 伤害 +25%\n· 攻速 +20%\n建议优先放主力输出",
			}
		TerrainType.ICE:
			return {
				"id": "ice",
				"name": "寒霜冰面",
				"tag": "干扰地形",
				"badge": "❄冰面",
				"swatch": Color(0.55, 0.88, 1.0, 0.88),
				"accent": Color(0.65, 0.93, 1.0, 1.0),
				"desc": "· 僵尸经过移速 +35%\n· 植物种植攻速 -10%\n· 火爆辣椒可融化整行",
			}
		TerrainType.GRAVE:
			return {
				"id": "grave",
				"name": "墓碑格",
				"tag": "障碍地形",
				"badge": "",
				"swatch": Color(0.45, 0.38, 0.56, 0.95),
				"accent": Color(0.76, 0.66, 0.90, 1.0),
				"desc": "· 墓碑占据该格\n· 无法直接种植植物\n请绕开此格调整布阵",
			}
		TerrainType.WATER:
			return {
				"id": "water",
				"name": "水面格",
				"tag": "水域地形",
				"badge": "≈水面",
				"swatch": Color(0.18, 0.55, 0.92, 0.90),
				"accent": Color(0.45, 0.80, 1.0, 1.0),
				"desc": "· 仅允许水生植物种植\n· 陆地植物无法放置",
			}
		_:
			return {}
