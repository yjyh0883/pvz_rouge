extends PlantBase
class_name Sunflower

## 向日葵
## 定期产生阳光掉落物，玩家点击后结算阳光

var sun_timer: float = 0.0
var sun_scene: PackedScene


func _ready() -> void:
	super._ready()
	if plant_data != null:
		sun_timer = plant_data.sun_production_interval


func _attack_process(delta: float) -> void:
	sun_timer -= delta
	if sun_timer <= 0:
		_produce_sun()
		sun_timer = plant_data.sun_production_interval


func _produce_sun() -> void:
	# 创建阳光掉落物，玩家点击后才结算阳光（避免双重结算）
	if sun_scene == null:
		sun_scene = load("res://scenes/effects/sun.tscn")
	if sun_scene:
		var sun := sun_scene.instantiate() as Sun
		sun.position = position + Vector2(randf_range(-30, 30), randf_range(-40, -20))
		sun.sun_amount = plant_data.sun_production
		get_parent().add_child(sun)
