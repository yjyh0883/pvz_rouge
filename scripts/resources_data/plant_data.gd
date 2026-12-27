extends Resource
class_name PlantData





















@export var plant_id: String = ""


@export var plant_name: String = ""


@export_multiline var description: String = ""







@export var max_health: float = 100.0



@export var attack_damage: float = 20.0



@export var attack_cooldown: float = 1.5



@export var attack_range: float = 400.0







@export var sun_cost: int = 100



@export var cooldown_time: float = 7.5










@export var plant_type: String = "attacker"




@export var projectile_scene: String = ""



@export var color: Color = Color.WHITE


@export var tags: Array[String] = []
@export var theme_tags: Array[String] = ["common"]
@export var shop_price: int = 28
@export var rarity: String = "common"







@export var sun_production: int = 0


@export var sun_production_interval: float = 0.0



@export var explosion_damage: float = 0.0


@export var explosion_range: float = 0.0




@export var slow_effect: float = 0.0


@export var shots_per_burst: int = 1
@export var multi_lane: bool = false
@export var bomber_mode: String = "area"
@export var grow_time: float = 0.0
@export var grown_sun_production: int = 0


@export var cell_slot: String = "main"
@export var upgrade_from: String = ""
@export_flags("Grass:1", "Water:2", "Ice:4", "Grave:8", "Power:16", "Sun:32", "Lava:64", "Carrier:128") var terrain_mask: int = 0
@export var lobbed_projectile: bool = false
@export var footprint: Vector2i = Vector2i(1, 1)


func occupies_multiple_cells() -> bool:
	return footprint.x > 1 or footprint.y > 1


static func node_occupies_multiple_cells(plant: Node) -> bool:
	if not is_instance_valid(plant) or bool(plant.get_meta("bowling_mode", false)):
		return false
	var pd: = plant.get("plant_data") as PlantData
	return pd != null and pd.occupies_multiple_cells()



static var _stat_pipeline_script: Script = null


func get_effective_stat(stat: String, star: int = 1, terrain: int = 0, exp: int = 0) -> float:
	if _stat_pipeline_script == null:
		_stat_pipeline_script = load("res://scripts/roguelike/stat_pipeline.gd") as Script
	return float(_stat_pipeline_script.call("get_plant_stat", self, stat, star, terrain, exp)) if _stat_pipeline_script != null else 0.0
