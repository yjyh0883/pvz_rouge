extends Resource
class_name BattleMapData

## 战斗地图配置（只读 .tres）
## 定义棋盘尺寸、地形分布、天降阳光与高难补偿倍率

@export var map_id: String = "frontyard_standard"
@export var map_name: String = "前院草坪"
@export var rows: int = 5
@export var cols: int = 9

## 地形编码数组（长度 rows * cols，对应 TerrainRule.TerrainType）
@export var terrain_grid: PackedInt32Array = PackedInt32Array()

@export var sky_sun_interval: float = 11.0
@export var brain_bonus_mult: float = 1.0
