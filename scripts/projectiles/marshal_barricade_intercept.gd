extends RefCounted
class_name MarshalBarricadeIntercept

## A plant projectile's existing hit path stays unchanged unless it crosses a barricade.
const GROUP := &"marshal_barricades"
const WALL_LEFT := -20.0
const WALL_RIGHT := 20.0
const WALL_TOP := -52.0
const WALL_BOTTOM := 26.0
const EXEMPT_DAMAGE := ["fume", "lob", "blast", "explosion", "splash", "trap", "melee"]


static func try_hit(proj: ProjectileBase, from: Vector2, traveled_before: float, lane_hit: bool = false) -> bool:
	if proj.is_queued_for_deletion() or proj.is_lobbed or proj.pierce_remaining > 0 or not proj._hit_ids.is_empty() or proj.damage_type_override in EXEMPT_DAMAGE:
		return false
	var tree := proj.get_tree()
	var endpoint := proj.global_position
	var to := endpoint
	if tree == null or to.x <= from.x or not tree.has_group(GROUP):
		return false
	# Clip the actual step rather than letting a short-range shot hit beyond its reach.
	var local_step := proj._traveled - traveled_before
	if proj.max_travel > 0.0 and local_step > 0.0:
		var remaining := proj.max_travel - traveled_before
		if remaining <= 0.0:
			return false
		to = from.lerp(to, minf(1.0, remaining / local_step))
	var wall: Node2D = null
	var impact := INF
	var wall_ahead := false
	for entry in tree.get_nodes_in_group(GROUP):
		var candidate := entry as Node2D
		if not is_instance_valid(candidate) or candidate.is_queued_for_deletion() or not bool(candidate.get("is_active")) or int(candidate.get("row")) != proj.row or not candidate.has_method("take_damage"):
			continue
		# A projectile already behind the obstacle is not intercepted by its rear half.
		var center := candidate.global_position
		if from.x > center.x:
			continue
		wall_ahead = true
		var t := _entry(from, to, center + Vector2(WALL_LEFT, WALL_TOP), center + Vector2(WALL_RIGHT, WALL_BOTTOM))
		if t < impact:
			wall = candidate
			impact = t
	if not wall_ahead:
		return false

	# Compare swept contacts before claiming the shot; then use the ordinary zombie
	# hit path so shields, focus lock and other zombie defenses keep their semantics.
	var earlier: Array[Dictionary] = []
	var bodies := ZombieSpatialCache.get_in_row(tree, proj.row) if lane_hit else ZombieSpatialCache.get_all(tree)
	for entry in bodies:
		var z := entry as Node2D
		if not is_instance_valid(z) or not bool(z.get("is_active")) or (lane_hit and int(z.call("get_row")) != proj.row):
			continue
		if not proj._can_hit_focus_zombie(z) or not ZombieExtendedTraits.can_projectile_hit_zombie(proj, z):
			continue
		var t := INF
		if lane_hit:
			var x := z.global_position.x
			t = _entry(from, to, Vector2(x - 28.0, -INF), Vector2(x + 28.0, INF))
		else:
			var radius := 36.0 if proj.is_focused and z == proj.focus_target_node else (26.0 if proj.is_focused else 28.0)
			t = _circle_entry(from, to, z.global_position, radius)
		if t < impact:
			earlier.append({"z": z, "t": t})
	earlier.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	for hit in earlier:
		proj.global_position = from.lerp(to, float(hit["t"]))
		proj._hit_zombie(hit["z"])
		if proj.is_queued_for_deletion():
			return true

	if wall == null:
		proj.global_position = endpoint
		return false
	proj.global_position = from.lerp(to, impact)
	var dtype := proj.damage_type_override if proj.damage_type_override != "" else ("ice" if proj.slow_effect > 0.0 else "normal")
	# Mark consumed before damage or splash callbacks. Physics signals and the
	# regular zombie-damage loop may not resolve a second direct impact.
	proj.queue_free()
	wall.call("take_damage", proj.damage * WeatherTrinketHelper.get_projectile_wind_dmg_mult(proj), dtype)
	# A direct fire/ice pea can still emit its own secondary splash at this
	# location. There is no primary zombie, so nearby zombies each take only AoE.
	if proj.splash_radius > 0.0 and proj.splash_damage_ratio > 0.0:
		proj._apply_splash(null, dtype)
	return true


static func _entry(from: Vector2, to: Vector2, low: Vector2, high: Vector2) -> float:
	var dx := to.x - from.x
	var dy := to.y - from.y
	if dx <= 0.0 or from.x > high.x or to.x < low.x:
		return INF
	var enter := maxf(0.0, (low.x - from.x) / dx)
	var leave := minf(1.0, (high.x - from.x) / dx)
	if is_zero_approx(dy):
		if from.y < low.y or from.y > high.y:
			return INF
	else:
		var a := (low.y - from.y) / dy
		var b := (high.y - from.y) / dy
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return enter if enter <= leave else INF


static func _circle_entry(from: Vector2, to: Vector2, center: Vector2, radius: float) -> float:
	var offset := from - center
	var direction := to - from
	var c := offset.length_squared() - radius * radius
	if c <= 0.0:
		return 0.0
	var a := direction.length_squared()
	var b := direction.dot(offset)
	var disc := b * b - a * c
	if a <= 0.0 or disc < 0.0:
		return INF
	var hit := (-b - sqrt(disc)) / a
	return hit if hit >= 0.0 and hit <= 1.0 else INF
