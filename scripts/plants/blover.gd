extends PlantBase
class_name Blover

## 三叶草（瞬发顺风清雾）：驱散全图迷雾8s、击退僵尸并开启6s顺风（弹速+25%、蒸发水坑×3）

var _elapsed: float = 0.0
var _triggered: bool = false


func _attack_process(delta: float) -> void:
	_elapsed += delta
	if anim_sprite != null:
		anim_sprite.speed_scale = 2.4
	if not _triggered and _elapsed >= 0.25:
		_triggered = true
		_trigger_wind_gust()
	if _elapsed >= 1.15:
		die()


func _trigger_wind_gust() -> void:
	if not is_inside_tree():
		return
	var env := get_tree().get_first_node_in_group("environment_controller")
	if env != null:
		if env.has_method("dispel_fog"):
			env.call("dispel_fog", 24.0, true)
		if env.has_method("activate_tailwind"):
			env.call("activate_tailwind", 6.0, star_level >= 4)
	var mult := 1.40 if star_level >= 3 else 1.0
	var stagger := 0.35 if star_level >= 3 else 0.0
	ZombiePansidongFx.clear_webs_by_wind(get_tree())
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node
		if z != null and is_instance_valid(z) and bool(z.get("is_active")):
			ZombieMechanicTraits.on_blover_gust(z as ZombieBase)
			if ZombieExtendedTraits.is_flying(z):
				ZombieExtendedTraits.pop_balloon(z as ZombieBase, true)
			elif z.has_method("apply_wind_pushback"):
				z.call("apply_wind_pushback", randf_range(120.0, 180.0) * mult, stagger)
	var parent_node := get_parent()
	if parent_node != null:
		FeedbackFX.spawn_ring_burst(parent_node, position, Color(0.45, 1.0, 0.72, 0.90), 96.0, 0.35)
		FeedbackFX.spawn_floating_text(parent_node, position + Vector2(0, -40), "吹雾 24s", Color(0.55, 1.0, 0.78), 16)
	Sfx.play("blover_wind", 0.05, 0.0)
