extends RefCounted
class_name GraveCombatHelper

## 参考 PvZ2 墓碑机制：
## 1. 直线子弹（豌豆/冰豆/散射等）会被墓碑挡住并消耗耐久；穿透弹（大喷菇等）伤害墓碑并继续穿透；
## 2. 投手（LobPult / is_lobbed）抛物线可越过墓碑直接攻击后方僵尸，且不会空打墓碑；
## 3. 直线射手在射程内无僵尸时仍会主动射击墓碑；樱桃炸弹/火爆辣椒可大范围/整行炸毁墓碑。

const GRAVE_MAX_HP := 360.0
const GRAVE_HALF_W := 28.0
const GRAVE_TOP := -46.0
const GRAVE_BOTTOM := 30.0
const EXEMPT_DAMAGE := ["lob", "blast", "explosion", "splash", "trap", "melee"]


static func sync_cell_reset(cell: Node, terrain_type: int) -> void:
	if cell == null:
		return
	if terrain_type != TerrainRule.TerrainType.GRAVE:
		if cell.has_meta("grave_hp"): cell.remove_meta("grave_hp")
		if cell.has_meta("grave_max_hp"): cell.remove_meta("grave_max_hp")
		var bar := cell.get_node_or_null("GraveHpBar")
		if bar != null:
			cell.remove_child(bar)
			bar.queue_free()
		var icon := cell.get("terrain_icon") as CanvasItem
		if icon != null: icon.modulate = Color.WHITE


static func has_grave_ahead(plant: Node2D, rows: Array[int], max_range: float) -> bool:
	if plant == null or not plant.is_inside_tree() or plant is LobPult:
		return false
	var grid := plant.get_tree().get_first_node_in_group("grid_manager") as GridManager
	if grid == null:
		return false
	for r in rows:
		if r < 0 or r >= GridManager.ROWS:
			continue
		for c in range(GridManager.COLS):
			var cell := grid.get_cell(r, c)
			if cell == null or cell.terrain_type != TerrainRule.TerrainType.GRAVE or bool(cell.get_meta(GraveBuster.META_PROTECTED, false)):
				continue
			var dx := cell.position.x - plant.position.x
			if dx > 8.0 and (max_range <= 0.0 or dx <= max_range + GRAVE_HALF_W):
				if RoofLayoutHelper.is_roof_active(grid) and RoofLayoutHelper.is_straight_shot_blocked_to_pos(grid, r, plant.position + Vector2(26.0, -10.0), cell.position.x):
					continue
				return true
	return false


static func try_intercept(proj: ProjectileBase, from: Vector2, traveled_before: float, lane_hit: bool = false) -> bool:
	if proj == null or proj.is_queued_for_deletion() or proj.is_lobbed or proj.damage_type_override in EXEMPT_DAMAGE:
		return false
	var tree := proj.get_tree()
	if tree == null:
		return false
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager
	if grid == null:
		return false
	var endpoint := proj.global_position
	var to := endpoint
	if to.x <= from.x:
		return false
	var local_step := proj._traveled - traveled_before
	if proj.max_travel > 0.0 and local_step > 0.0:
		var remaining := proj.max_travel - traveled_before
		if remaining <= 0.0:
			return false
		to = from.lerp(to, minf(1.0, remaining / local_step))
	if proj.row < 0 or proj.row >= GridManager.ROWS:
		return false

	var hit_cell: Cell = null
	var impact := INF
	for c in range(GridManager.COLS):
		var cell := grid.get_cell(proj.row, c)
		if cell == null or cell.terrain_type != TerrainRule.TerrainType.GRAVE or bool(cell.get_meta(GraveBuster.META_PROTECTED, false)):
			continue
		if cell.get_instance_id() in proj._hit_ids:
			continue
		var center := cell.global_position
		if from.x > center.x + GRAVE_HALF_W:
			continue
		var t := _entry(from, to, center + Vector2(-GRAVE_HALF_W, GRAVE_TOP), center + Vector2(GRAVE_HALF_W, GRAVE_BOTTOM))
		if t < impact:
			impact = t
			hit_cell = cell
	if hit_cell == null:
		return false

	var is_pierce := proj.pierce_remaining > 0 or proj.damage_type_override == "fume"
	if not is_pierce:
		var bodies := ZombieSpatialCache.get_in_row(tree, proj.row) if lane_hit else ZombieSpatialCache.get_all(tree)
		var earlier: Array[Dictionary] = []
		for entry in bodies:
			var z := entry as Node2D
			if not is_instance_valid(z) or not bool(z.get("is_active")) or (lane_hit and int(z.call("get_row")) != proj.row):
				continue
			if not proj._can_hit_focus_zombie(z) or not ZombieExtendedTraits.can_projectile_hit_zombie(proj, z):
				continue
			var zt := _entry(from, to, Vector2(z.global_position.x - 28.0, -INF), Vector2(z.global_position.x + 28.0, INF)) if lane_hit else _circle_entry(from, to, z.global_position, 28.0)
			if zt < impact:
				earlier.append({"z": z, "t": zt})
		earlier.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
		for hit in earlier:
			proj.global_position = from.lerp(to, float(hit["t"]))
			proj._hit_zombie(hit["z"])
			if proj.is_queued_for_deletion():
				return true

	var hit_world := from.lerp(to, impact)
	var dtype := proj.damage_type_override if proj.damage_type_override != "" else ("ice" if proj.slow_effect > 0.0 else "normal")
	var dmg := proj.damage * WeatherTrinketHelper.get_projectile_wind_dmg_mult(proj)
	proj._hit_ids.append(hit_cell.get_instance_id())
	damage_grave(hit_cell, dmg, dtype)
	if is_pierce:
		proj.pierce_remaining = maxi(0, proj.pierce_remaining - 1)
		proj.global_position = endpoint
		return false
	proj.global_position = hit_world
	proj.queue_free()
	if proj.splash_radius > 0.0 and proj.splash_damage_ratio > 0.0:
		proj._apply_splash(null, dtype)
	return true


static func damage_graves_in_row(grid: GridManager, row: int, amount: float) -> int:
	if grid == null or row < 0 or row >= GridManager.ROWS:
		return 0
	var broken := 0
	for c in range(GridManager.COLS):
		var cell := grid.get_cell(row, c)
		if cell != null and cell.terrain_type == TerrainRule.TerrainType.GRAVE:
			if damage_grave(cell, amount, "burn"):
				broken += 1
	return broken


static func damage_graves_in_radius(grid: GridManager, center: Vector2, radius: float, amount: float) -> int:
	if grid == null:
		return 0
	var broken := 0
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			var cell := grid.get_cell(r, c)
			if cell != null and cell.terrain_type == TerrainRule.TerrainType.GRAVE:
				if center.distance_to(cell.position) <= radius + GRAVE_HALF_W:
					if damage_grave(cell, amount, "burn"):
						broken += 1
	return broken


static func damage_grave(cell: Cell, amount: float, _dtype: String = "normal") -> bool:
	if cell == null or cell.terrain_type != TerrainRule.TerrainType.GRAVE or amount <= 0.0 or bool(cell.get_meta(GraveBuster.META_PROTECTED, false)):
		return false
	var max_hp := float(cell.get_meta("grave_max_hp", GRAVE_MAX_HP))
	var hp := float(cell.get_meta("grave_hp", max_hp)) - amount
	var parent := cell.get_parent()
	if hp <= 0.0:
		_destroy_grave(cell, parent)
		return true
	cell.set_meta("grave_hp", hp)
	cell.set_meta("grave_max_hp", max_hp)
	_update_grave_visual(cell, hp / maxf(1.0, max_hp))
	_spawn_chips(parent, cell.global_position, 2)
	Sfx.play("hit_plastic", 0.12, -7.0)
	return false


static func _destroy_grave(cell: Cell, parent: Node) -> void:
	var pos := cell.global_position
	sync_cell_reset(cell, TerrainRule.TerrainType.GRASS)
	cell.set_terrain_type(TerrainRule.TerrainType.GRASS)
	Sfx.play("armor_break", 0.08, -2.0)
	if parent != null:
		_spawn_chips(parent, pos, 7)
		FeedbackFX.spawn_ring_burst(parent, pos, Color(0.72, 0.72, 0.76, 0.78), 52.0, 0.28)


static func _update_grave_visual(cell: Cell, ratio: float) -> void:
	var icon := cell.get("terrain_icon") as CanvasItem
	if icon != null:
		var shade := 0.70 if ratio < 0.34 else (0.86 if ratio < 0.67 else 1.0)
		icon.modulate = Color(shade, shade, shade * 1.02, 1.0)
	var bar_root := cell.get_node_or_null("GraveHpBar") as Node2D
	if bar_root == null:
		bar_root = Node2D.new()
		bar_root.name = "GraveHpBar"
		bar_root.z_index = 4
		var bg := ColorRect.new()
		bg.position = Vector2(-28.0, 30.0)
		bg.size = Vector2(56.0, 5.0)
		bg.color = Color(0.10, 0.10, 0.12, 0.78)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_root.add_child(bg)
		var fill := ColorRect.new()
		fill.name = "Fill"
		fill.position = Vector2(-27.0, 31.0)
		fill.size = Vector2(54.0, 3.0)
		fill.color = Color(0.84, 0.80, 0.68, 0.95)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_root.add_child(fill)
		cell.add_child(bar_root)
	var fill_n := bar_root.get_node_or_null("Fill") as ColorRect
	if fill_n != null:
		fill_n.size.x = maxf(2.0, 54.0 * clampf(ratio, 0.0, 1.0))


static func _spawn_chips(parent: Node, world_pos: Vector2, count: int) -> void:
	if parent == null or not (parent is Node2D):
		return
	var local_p := (parent as Node2D).to_local(world_pos)
	for i in range(count):
		var chip := ColorRect.new()
		var s := randf_range(4.0, 8.0)
		chip.size = Vector2(s, s * 0.8)
		chip.position = local_p + Vector2(randf_range(-16.0, 16.0), randf_range(-20.0, 8.0))
		var g := randf_range(0.40, 0.64)
		chip.color = Color(g, g, g * 1.04, 0.95)
		chip.z_index = 6
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(chip)
		var tw := chip.create_tween().set_parallel(true)
		tw.tween_property(chip, "position", chip.position + Vector2(randf_range(-28.0, 28.0), randf_range(-34.0, 10.0)), 0.32)
		tw.tween_property(chip, "modulate:a", 0.0, 0.32)
		tw.chain().tween_callback(chip.queue_free)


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
