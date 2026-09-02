extends Peashooter
class_name SnowPea

## 寒冰射手
## 发射冰豌豆，命中后减速僵尸

func _shoot() -> void:
	"""发射冰豌豆"""
	if projectile_scene == null:
		return
	var pea := projectile_scene.instantiate() as ProjectileBase
	pea.position = position + Vector2(30, 0)
	pea.damage = get_effective_stat("attack_damage")
	pea.row = grid_pos.y
	pea.slow_effect = plant_data.slow_effect
	get_parent().add_child(pea)