extends RefCounted
class_name RoofProjectileHelper

## 屋顶斜坡直线弹道撞坡判定器（对齐原版 PvZ1 屋顶机制）：
## 直线弹道保持水平飞行，遇上行坡面超过地面高度阈值时先结算坡前僵尸，再在撞坡点消散。

const ZOMBIE_HIT_HALF_W := 28.0
const ZOMBOSS_HIT_HALF_W := 56.0


static func try_block_step(proj: ProjectileBase, prev_x: float) -> bool:
	if proj == null or proj.is_queued_for_deletion() or proj.is_lobbed or proj.is_focused or proj.custom_dir != Vector2.ZERO:
		return false
	if proj.has_meta("_heavy_ballistic"):
		return false
	var tree := proj.get_tree()
	if tree == null:
		return false
	var grid := tree.get_first_node_in_group("grid_manager")
	if not RoofLayoutHelper.is_roof_active(grid):
		return false
	if not proj.has_meta("_roof_launch_x"):
		proj.set_meta("_roof_launch_x", prev_x)
	var launch_x := float(proj.get_meta("_roof_launch_x", prev_x))
	if proj.has_meta("_roof_lane_shift_until_ms") and BattleClock.now_ms() < int(proj.get_meta("_roof_lane_shift_until_ms", 0)):
		return false
	var to_x := proj.position.x
	if to_x <= prev_x:
		return false
	var hit_x := RoofLayoutHelper.find_roof_block_x(grid, proj.row, prev_x, to_x, proj.position.y, launch_x)
	if is_inf(hit_x):
		return false

	# Swept zombie check strictly before the slope impact point so close slope zombies still get hit
	var earlier: Array[Node2D] = []
	for zv in ZombieSpatialCache.get_in_row(tree, proj.row):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if not ZombossBattleController.matches_row(z, proj.row) or (z.get_instance_id() in proj._hit_ids):
			continue
		if not ZombieExtendedTraits.can_projectile_hit_zombie(proj, z):
			continue
		var hw := ZOMBOSS_HIT_HALF_W if ZombossBattleController.is_zomboss(z) else ZOMBIE_HIT_HALF_W
		if z.position.x - hw <= hit_x and z.position.x + hw >= prev_x:
			earlier.append(z)
	if not earlier.is_empty():
		earlier.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.x < b.position.x)
		for z in earlier:
			proj.position.x = clampf(z.position.x, prev_x, hit_x)
			proj._hit_zombie(z)
			if proj.is_queued_for_deletion():
				return true

	proj.position.x = hit_x
	if proj.damage_type_override != "fume" and proj.get_parent() != null and not proj._is_pos_hidden_in_fog(proj.position):
		var col := Color(0.45, 0.85, 1.0) if proj.slow_effect > 0.0 else Color(0.68, 0.88, 0.45)
		FeedbackFX.spawn_hit_spark(proj.get_parent(), proj.position, col)
	proj.queue_free()
	return true
