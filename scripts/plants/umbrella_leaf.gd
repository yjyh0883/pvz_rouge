extends PlantBase
class_name UmbrellaLeaf

## 叶子保护伞（三防守护）：3×3（4阶3×5）挡冰雹/投石、积水-80%、遮阴-8°C；2阶减伤18%且缓回，3阶提速+反击，4阶格挡返阳

var _revert_timer: float = 0.0
var _heal_timer: float = 3.0


func _attack_process(delta: float) -> void:
	if _revert_timer > 0.0:
		_revert_timer -= delta
		if _revert_timer <= 0.0 and anim_sprite != null and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")
	if star_level >= 2:
		_heal_timer -= delta
		if _heal_timer <= 0.0:
			_heal_timer = 3.0
			EcoAuraCombatHelper.tick_umbrella_heal(self, _get_grid_manager())


func on_hail_intercepted(impact_pos: Vector2) -> void:
	if not is_active or not is_inside_tree():
		return
	if anim_sprite != null and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		_revert_timer = 0.48
	var parent_node := get_parent()
	if parent_node != null:
		FeedbackFX.spawn_ring_burst(parent_node, position + Vector2(0, -14), Color(0.45, 0.98, 0.56, 0.85), 54.0, 0.24)
	Sfx.play("umbrella_boing", 0.06, -3.0)
	EcoAuraCombatHelper.on_umbrella_block_reward(self, impact_pos, get_tree())


func on_projectile_deflected(impact_pos: Vector2) -> void:
	if not is_active or not is_inside_tree():
		return
	if anim_sprite != null and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		_revert_timer = 0.45
	if get_parent() != null:
		FeedbackFX.spawn_ring_burst(get_parent(), position + Vector2(0, -14), Color(0.50, 1.0, 0.62, 0.85), 48.0, 0.22)
	Sfx.play("umbrella_boing", 0.06, -3.0)
	EcoAuraCombatHelper.on_umbrella_block_reward(self, impact_pos, get_tree())


static func find_protector_for_cell(tree: SceneTree, gp: Vector2i) -> UmbrellaLeaf:
	if tree == null:
		return null
	var grid: Node = tree.get_first_node_in_group("grid_manager")
	var pool: Array = (grid.call("get_all_plants") as Array) if (grid != null and grid.has_method("get_all_plants")) else tree.get_nodes_in_group("plants")
	for pv in pool:
		var umb := pv as UmbrellaLeaf
		if umb == null or not is_instance_valid(umb) or not umb.is_active:
			continue
		var col_span := 2 if umb.star_level >= 4 else 1
		if absi(umb.grid_pos.y - gp.y) <= 1 and absi(umb.grid_pos.x - gp.x) <= col_span:
			return umb
	return null
