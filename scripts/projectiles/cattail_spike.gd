extends ProjectileBase
class_name CattailSpike

## 猫尾草平滑追踪尖刺：无视迷雾与逆风，飞行气球优先、最左优先；目标失效自动转火，4阶水上减速增伤

const SPIKE_SPEED := 540.0
const LAUNCH_PHASE_SEC := 0.08
const LAUNCH_TURN_RATE := 8.5
const HOMING_TURN_RATE := 15.0
const HIT_RADIUS := 34.0
const LOST_MAX_DIST := 900.0

var wet_bonus_4star: bool = false
var _is_tac_focus: bool = false
var _homing_age: float = 0.0
var _lost_dist: float = 0.0


func _setup_visual() -> void:
	speed = SPIKE_SPEED
	var sp := get_node_or_null("Sprite2D") as Sprite2D
	if sp != null and ResourceLoader.exists("res://assets/effects/cattail_spike.png"):
		sp.texture = VisualAssets.get_texture("res://assets/effects/cattail_spike.png")


func setup_homing(target: Node2D, launch_dir: Vector2, tac_focus: bool = false) -> void:
	is_focused = true
	_use_bezier = false
	focus_target_node = target
	focus_target_pos = _target_aim_pos(target)
	_move_dir = launch_dir.normalized() if launch_dir.length_squared() > 0.001 else Vector2(0.28, -0.96).normalized()
	_is_tac_focus = tac_focus
	_homing_age = 0.0
	_lost_dist = 0.0
	_trail_pts.clear()
	_trail_pts.append(position)
	rotation = _move_dir.angle()
	modulate = Color(1.28, 0.96, 0.78, 1.0) if tac_focus else Color.WHITE


func _target_aim_pos(z: Node2D) -> Vector2:
	if z == null or not is_instance_valid(z):
		return focus_target_pos
	return z.position + (Vector2(0.0, -26.0) if ZombieExtendedTraits.is_flying(z) else Vector2(0.0, -10.0))


func _can_hit_focus_zombie(zombie: Node) -> bool:
	if focus_target_node != null and is_instance_valid(focus_target_node) and bool(focus_target_node.get("is_active")):
		return zombie == focus_target_node
	return true


func _is_locked_target_valid() -> bool:
	if focus_target_node == null or not is_instance_valid(focus_target_node) or not (focus_target_node is Node2D):
		return false
	return Cattail.is_valid_target(focus_target_node as Node2D, _hit_ids) and ZombieExtendedTraits.can_projectile_hit_zombie(self, focus_target_node)


func _find_retarget() -> Node2D:
	return Cattail.select_best_target(get_tree(), position, _hit_ids)


func _process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0)
	var env_w := get_tree().get_first_node_in_group("environment_controller")
	var wind_m := maxf(1.0, (float(env_w.call("get_projectile_wind_mult", true)) if (env_w != null and env_w.has_method("get_projectile_wind_mult")) else 1.0))
	if not _is_locked_target_valid():
		focus_target_node = _find_retarget()
	var prev_pos := position
	var step_len := speed * eff_delta * wind_m
	var locked := focus_target_node as Node2D if _is_locked_target_valid() else null
	if locked != null:
		_homing_age += eff_delta
		_lost_dist = 0.0
		var aim := _target_aim_pos(locked)
		focus_target_pos = aim
		var to_t := aim - position
		var dist := to_t.length()
		if dist > 0.001:
			if dist <= maxf(step_len * 1.25, 42.0):
				_move_dir = to_t.normalized()
			else:
				var turn_rate := LAUNCH_TURN_RATE if _homing_age < LAUNCH_PHASE_SEC else HOMING_TURN_RATE
				var ang_diff := wrapf(to_t.angle() - _move_dir.angle(), -PI, PI)
				var max_turn := turn_rate * eff_delta
				_move_dir = _move_dir.rotated(clampf(ang_diff, -max_turn, max_turn)).normalized()
			position += _move_dir * minf(step_len, dist)
	else:
		position += _move_dir * step_len
		_lost_dist += step_len
	rotation = _move_dir.angle()
	_traveled += prev_pos.distance_to(position)
	if _trail_pts.is_empty() or _trail_pts[_trail_pts.size() - 1].distance_to(position) >= 6.0:
		_trail_pts.append(position)
		if _trail_pts.size() > 6:
			_trail_pts.remove_at(0)
	queue_redraw()
	if locked != null:
		var aim_chk := _target_aim_pos(locked)
		var seg_d := Geometry2D.get_closest_point_to_segment(aim_chk, prev_pos, position).distance_to(aim_chk)
		if seg_d <= HIT_RADIUS or locked.position.distance_to(position) <= HIT_RADIUS:
			_hit_zombie(locked)
			if is_queued_for_deletion():
				return
	else:
		for zv in ZombieSpatialCache.get_all(get_tree()):
			var z := zv as Node2D
			if Cattail.is_valid_target(z, _hit_ids) and ZombieExtendedTraits.can_projectile_hit_zombie(self, z):
				if z.position.distance_to(position) < 26.0:
					_hit_zombie(z)
					if is_queued_for_deletion():
						return
	if (max_travel > 0.0 and _traveled >= max_travel) or _lost_dist >= LOST_MAX_DIST or position.x > 1400.0 or position.x < -100.0 or position.y < -80.0 or position.y > 800.0:
		queue_free()


func _draw() -> void:
	if _trail_pts.size() < 2:
		return
	if _is_tac_focus:
		for i in range(_trail_pts.size()):
			var t := float(i + 1) / float(_trail_pts.size())
			draw_circle(to_local(_trail_pts[i]), lerpf(2.2, 5.2, t), Color(1.0, 0.84, 0.34, t * 0.48))
		return
	for i in range(_trail_pts.size() - 1):
		var t := float(i + 1) / float(_trail_pts.size() - 1)
		var p0 := to_local(_trail_pts[i])
		var p1 := to_local(_trail_pts[i + 1])
		draw_line(p0, p1, Color(0.95, 0.72, 0.68, t * 0.42), lerpf(1.2, 3.0, t), true)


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
	var was_flying := ZombieExtendedTraits.is_flying(zombie)
	super._hit_zombie(zombie)
	if was_flying and is_instance_valid(zombie) and bool(zombie.get("is_active")) and ZombieExtendedTraits.is_flying(zombie) and zombie is ZombieBase:
		ZombieExtendedTraits.pop_balloon(zombie as ZombieBase, false)
	if not is_queued_for_deletion():
		focus_target_node = _find_retarget()
