extends RefCounted
class_name TerrainRule

## 插件化地形规则策略表（含 PvZ2 能量砖 / 阳光砖块 / 岩浆块 / 冰面 / 水域 / 墓碑）

enum TerrainType { GRASS, WATER, ICE, GRAVE, POWER_TILE, SUN_TILE, LAVA_TILE }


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
	match terrain:
		TerrainType.POWER_TILE:
			return 1.25
		TerrainType.LAVA_TILE:
			return 1.15
		_:
			return 1.0


static func get_plant_speed_mult(terrain: int) -> float:
	match terrain:
		TerrainType.POWER_TILE:
			return 1.20
		TerrainType.LAVA_TILE:
			return 1.15
		TerrainType.ICE:
			return 0.90
		_:
			return 1.0


static func get_plant_hp_mult(terrain: int) -> float:
	if terrain == TerrainType.LAVA_TILE:
		return 0.80
	return 1.0


static func get_sun_production_mult(terrain: int) -> float:
	if terrain == TerrainType.SUN_TILE:
		return 1.35
	return 1.0


static func get_plant_sun_refund(terrain: int) -> int:
	if terrain == TerrainType.SUN_TILE:
		return 25
	return 0


static func get_zombie_burn_dps(terrain: int) -> float:
	if terrain == TerrainType.LAVA_TILE:
		return 12.0
	return 0.0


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
		TerrainType.SUN_TILE:
			return "阳光砖(产阳+35%/返阳+25)"
		TerrainType.LAVA_TILE:
			return "岩浆块(灼烧僵尸/伤+15%/血-20%)"
	return "草地"


static func get_terrain_tint(terrain: int) -> Color:
	match terrain:
		TerrainType.WATER:
			return Color(0.18, 0.55, 0.92, 0.35)
		TerrainType.ICE:
			return Color(0.55, 0.88, 1.0, 0.25)
		TerrainType.GRAVE:
			return Color(0.18, 0.14, 0.22, 0.40)
		TerrainType.POWER_TILE:
			return Color(0.25, 0.95, 0.72, 0.18)
		TerrainType.SUN_TILE:
			return Color(1.0, 0.84, 0.22, 0.20)
		TerrainType.LAVA_TILE:
			return Color(0.95, 0.30, 0.10, 0.22)
		_:
			return Color(0, 0, 0, 0)


static func get_terrain_meta(terrain: int) -> Dictionary:
	match terrain:
		TerrainType.POWER_TILE:
			return {
				"id": "power_tile", "name": "能量砖", "tag": "增益砖块", "badge": "⚡能量",
				"swatch": Color(0.25, 0.95, 0.72, 0.90), "accent": Color(0.38, 1.0, 0.75, 1.0),
				"brief": "· 植物伤害 +25%\n· 植物攻速 +20%\n· 推荐部署主力输出",
				"desc": "种在此格的植物：\n· 伤害 +25%\n· 攻速 +20%\n建议优先放主力输出",
			}
		TerrainType.SUN_TILE:
			return {
				"id": "sun_tile", "name": "阳光砖块", "tag": "产阳圣砖", "badge": "☀阳光",
				"swatch": Color(1.0, 0.82, 0.24, 0.92), "accent": Color(1.0, 0.88, 0.34, 1.0),
				"brief": "· 首次种植返还 +25☀\n· 产阳植物产量 +35%\n· 驻守每 18s 额外产阳",
				"desc": "失落金砖地块：\n· 首次种植返还 +25☀\n· 产阳植物产量 +35%\n· 有植物驻守每 18s 掉阳",
			}
		TerrainType.LAVA_TILE:
			return {
				"id": "lava_tile", "name": "岩浆块", "tag": "炽热险砖", "badge": "🔥岩浆",
				"swatch": Color(0.98, 0.38, 0.12, 0.92), "accent": Color(1.0, 0.50, 0.22, 1.0),
				"brief": "· 经过僵尸灼烧 12/秒\n· 植物 伤+15% / 速+15%\n· 植物最大生命 -20%",
				"desc": "高温熔岩裂砖：\n· 灼烧经过僵尸 12 点/秒\n· 植物 伤害+15% / 攻速+15%\n· 植物最大生命 -20%",
			}
		TerrainType.ICE:
			return {
				"id": "ice", "name": "寒霜冰砖", "tag": "干扰砖块", "badge": "❄冰面",
				"swatch": Color(0.55, 0.88, 1.0, 0.88), "accent": Color(0.65, 0.93, 1.0, 1.0),
				"brief": "· 僵尸经过移速 +35%\n· 植物攻速 -10%\n· 火爆辣椒可融化整行",
				"desc": "· 僵尸经过移速 +35%\n· 植物种植攻速 -10%\n· 火爆辣椒可融化整行",
			}
		TerrainType.GRAVE:
			return {
				"id": "grave", "name": "墓碑石砖", "tag": "障碍地块", "badge": "",
				"swatch": Color(0.45, 0.38, 0.56, 0.95), "accent": Color(0.76, 0.66, 0.90, 1.0),
				"brief": "· 墓碑占据此格\n· 无法直接种植植物\n· 请绕开调整布阵",
				"desc": "· 墓碑占据该格\n· 无法直接种植植物\n请绕开此格调整布阵",
			}
		TerrainType.WATER:
			return {
				"id": "water", "name": "水域砖块", "tag": "水域地块", "badge": "≈水面",
				"swatch": Color(0.18, 0.55, 0.92, 0.90), "accent": Color(0.45, 0.80, 1.0, 1.0),
				"brief": "· 仅允许水生植物种植\n· 陆地植物无法放置",
				"desc": "· 仅允许水生植物种植\n· 陆地植物无法放置",
			}
		_:
			return {}
