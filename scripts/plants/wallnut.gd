extends PlantBase
class_name WallNut

## 坚果墙
## 高血量植物，阻挡僵尸前进，不攻击

var damage_stage_1: bool = false
var damage_stage_2: bool = false


func _ready() -> void:
	super._ready()
	# 坚果墙不需要攻击逻辑
	set_process(false)


func take_damage(amount: float) -> void:
	super.take_damage(amount)
	_update_damage_appearance()


func _update_damage_appearance() -> void:
	"""根据血量更新外观"""
	var ratio := current_health / plant_data.max_health
	if ratio < 0.33 and not damage_stage_2:
		damage_stage_2 = true
		sprite_rect.color = Color(0.4, 0.2, 0.05)
		label.text = "坚果(濒危)"
	elif ratio < 0.66 and not damage_stage_1:
		damage_stage_1 = true
		sprite_rect.color = Color(0.5, 0.25, 0.08)
		label.text = "坚果(受损)"