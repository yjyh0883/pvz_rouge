extends Resource
class_name ItemData




@export var item_id: String = ""
@export var item_name: String = ""
@export_multiline var description: String = ""
@export var price: int = 24
@export var rarity: String = "common"
@export var slot_bonus: int = 0


@export var stat_mods: Dictionary = {}


@export var theme_tags: Array[String] = ["common"]


@export var synergy_tags: Array[String] = []

@export var icon_path: String = "res://assets/ui/icon_upgrade.png"


@export var ending_route_id: String = ""


@export var is_curse: bool = false
@export var shop_only: bool = false
