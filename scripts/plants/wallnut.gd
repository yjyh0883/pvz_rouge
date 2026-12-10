extends PlantBase
class_name WallNut

## 坚果墙
## 高血量植物，阻挡僵尸前进，随受损程度切换裂纹动画

var damage_stage_1: bool = false
var damage_stage_2: bool = false


func _ready() -> void:
	super._ready()
	set_process(false)


func take_damage(amount: float) -> void:
	super.take_damage(amount)
	_update_damage_appearance()


func _update_damage_appearance() -> void:
	"""根据血量更新受损外观"""
	if plant_data == null or plant_data.max_health <= 0:
		return
	var ratio := current_health / plant_data.max_health
	if ratio < 0.33 and not damage_stage_2:
		damage_stage_2 = true
		if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("cracked2"):
			anim_sprite.play("cracked2")
	elif ratio < 0.66 and not damage_stage_1:
		damage_stage_1 = true
		if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("cracked1"):
			anim_sprite.play("cracked1")
