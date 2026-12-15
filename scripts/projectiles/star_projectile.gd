extends ProjectileBase
class_name StarProjectile

## 杨桃五向星弹（高速自旋飞向五个方向）


func _ready() -> void:
	speed = 360.0
	spin_speed = 9.0
	super._ready()
