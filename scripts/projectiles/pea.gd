extends ProjectileBase
class_name Pea

## 豌豆子弹
## 普通绿色豌豆

func _setup_visual() -> void:
	if sprite_rect:
		sprite_rect.color = Color(0.2, 0.8, 0.2)
		sprite_rect.size = Vector2(16, 16)