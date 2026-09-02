extends PlantBase
class_name Peashooter

## 豌豆射手
## 定期向前方发射豌豆

var projectile_scene: PackedScene


func _ready() -> void:
	super._ready()
	if plant_data != null:
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = plant_data.attack_cooldown


func _attack_process(delta: float) -> void:
	# 检查该行是否有僵尸
	if not _has_zombies_in_row():
		attack_timer = plant_data.attack_cooldown
		return

	attack_timer -= delta
	if attack_timer <= 0:
		_shoot()
		attack_timer = get_effective_stat("attack_cooldown")


func _has_zombies_in_row() -> bool:
	"""检查同一行是否有僵尸"""
	var zombies := get_tree().get_nodes_in_group("zombies")
	for zombie in zombies:
		if is_instance_valid(zombie) and zombie.has_method("get_row"):
			if zombie.get_row() == grid_pos.y:
				if zombie.position.x > position.x:
					return true
	return false


func _shoot() -> void:
	"""发射豌豆"""
	if projectile_scene == null:
		return
	var pea := projectile_scene.instantiate() as ProjectileBase
	pea.position = position + Vector2(30, 0)
	pea.damage = get_effective_stat("attack_damage")
	pea.row = grid_pos.y
	get_parent().add_child(pea)