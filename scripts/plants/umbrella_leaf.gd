extends PlantBase
class_name UmbrellaLeaf

## 叶子保护伞（三防守护）：3×3（4阶3×5）100%格挡冰雹、暴雨积水-80%、酷暑遮阴-8°C、被啃减伤10%

var _revert_timer: float = 0.0


func _attack_process(delta: float) -> void:
	if _revert_timer > 0.0:
		_revert_timer -= delta
		if _revert_timer <= 0.0 and anim_sprite != null and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")


func on_hail_intercepted(impact_pos: Vector2) -> void:
	if not is_active or not is_inside_tree():
		return
	if anim_sprite != null and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		_revert_timer = 0.48
	var parent_node := get_parent()
	if parent_node != null:
		FeedbackFX.spawn_ring_burst(parent_node, position + Vector2(0, -14), Color(0.45, 0.98, 0.56, 0.85), 54.0, 0.24)
		FeedbackFX.spawn_floating_text(parent_node, position + Vector2(0, -40), "☂ 格挡冰雹!", Color(0.55, 1.0, 0.62), 14)
	Sfx.play("umbrella_boing", 0.06, -3.0)
	if star_level >= 3:
		for zv in get_tree().get_nodes_in_group("zombies"):
			var z := zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(impact_pos) <= 140.0:
				z.call("take_damage", 45.0, "normal")
				FeedbackFX.spawn_hit_spark(parent_node, z.position, Color(0.55, 1.0, 0.62))
