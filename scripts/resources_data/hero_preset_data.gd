extends Resource
class_name HeroPresetData

## 初始流派预设配置（只读 .tres）
## 通过初始植物卡与 6 维加减属性塑造不同流派玩法

@export var hero_id: String = ""
@export var hero_name: String = ""
@export_multiline var description: String = ""
@export var icon_plant_id: String = "peashooter"

## 初始携带植物卡列表: [{"plant_id": "peashooter", "star": 1}]
@export var initial_cards: Array[Dictionary] = []

## 初始 6 维属性修正: {"damage_pct": 0.15, "plant_hp_pct": -0.25}
@export var stat_bonuses: Dictionary = {}

## 升级经验倍率（< 1.0 表示升级更快）
@export var xp_mult: float = 1.0

## 开局额外阳光加成
@export var starting_sun_bonus: int = 0

## 开局额外金币加成
@export var starting_gold_bonus: int = 0
