extends ProjectileBase
class_name CattailSpike

## 猫尾草追踪尖刺：无视地形高度全图索敌追踪，目标阵亡自动重新锁定；4阶命中积水/水生僵尸减速+20%增伤

var wet_bonus_4star: bool = false


func _setup_visual() -> void:
	speed = 460.0
	var sp := get_node_or_null("Sprite2D") as Sprite2D
	if sp != null and ResourceLoader.exists("res://assets/effects/cattail_spike.png"):
		sp.texture = VisualAssets.get_texture("res://assets/effects/cattail_spike.png")


func _process(delta: float) -> void:
	if is_focused and (focus_target_node == null or not is_instance_valid(focus_target_node) or not bool(focus_target_node.get("is_active"))):
		var nxt := _find_retarget()
		if nxt != null:
			focus_target_node = nxt
			focus_target_pos = (nxt as Node2D).position
	super._process(delta)


func _find_retarget() -> Node:
	var best: Node = null
	var best_x := 1e9
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if z.position.x < best_x:
			best_x = z.position.x
			best = z
	return best


func _hit_zombie(zombie: Node) -> void:
	if wet_bonus_4star and is_instance_valid(zombie) and zombie is Node2D:
		var grid := get_tree().get_first_node_in_group("grid_manager")
		var env := get_tree().get_first_node_in_group("environment_controller")
		if grid != null and grid.has_method("world_to_grid"):
			var gp: Vector2i = grid.call("world_to_grid", (zombie as Node2D).position) as Vector2i
			var is_water: bool = int(grid.call("get_terrain_at", gp.y, gp.x)) == TerrainRule.TerrainType.WATER
			var plv := 0
			if env != null and env.has_method("get_cell_eco"):
				plv = int((env.call("get_cell_eco", gp.y, gp.x) as Dictionary).get("puddle_level", 0))
			if is_water or plv >= 1:
				damage *= 1.20
				slow_effect = maxf(slow_effect, 0.35)
				slow_duration = maxf(slow_duration, 2.5)
	super._hit_zombie(zombie)
