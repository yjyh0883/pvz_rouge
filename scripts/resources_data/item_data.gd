extends Resource
class_name ItemData

## “一增一减”饰品配置（只读 .tres）
## 直接修改 6 维基础属性，单行可读

@export var item_id: String = ""
@export var item_name: String = ""
@export_multiline var description: String = ""
@export var price: int = 24
@export var rarity: String = "common" # common / rare / epic
@export var slot_bonus: int = 0

## 6 维属性增减: {"attack_speed_pct": 0.18, "plant_hp_pct": -0.10}
@export var stat_mods: Dictionary = {}

## 主题作用域标签（含 "common" 表示全主题可刷）
@export var theme_tags: Array[String] = ["common"]

## 羁绊计数标签（参与射手/产阳/防御/寒冰/爆破套装激活）
@export var synergy_tags: Array[String] = []

@export var icon_path: String = "res://assets/ui/icon_upgrade.png"

## 非空时标记为「结局印记饰品」：仅通过奇遇事件获取，隔离出商店/宝箱/随机池
@export var ending_route_id: String = ""
