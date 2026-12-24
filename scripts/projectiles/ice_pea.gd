extends ProjectileBase
class_name IcePea

## 冰豌豆子弹
## 蓝色冰豌豆，命中后减速僵尸

func _setup_visual() -> void:
	set_meta("element_frost", true)
	if sprite_rect:
		sprite_rect.color = Color(0.3, 0.7, 1.0)
		sprite_rect.size = Vector2(16, 16)