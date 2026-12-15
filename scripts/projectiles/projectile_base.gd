extends Area2D
class_name ProjectileBase

## 子弹基类（支持 2.0× 暴击判定、飘字反馈与全图集火斜向追踪）

var damage: float = 20.0
var speed: float = 340.0
var row: int = 0
var slow_effect: float = 0.0
var slow_duration: float = 3.0
var max_travel: float = 0.0
var _traveled: float = 0.0

var is_focused: bool = false
var focus_target_node: Node = null
var focus_target_pos: Vector2 = Vector2.ZERO
var _move_dir: Vector2 = Vector2.RIGHT

var pierce_remaining: int = 0
var splash_radius: float = 0.0
var splash_damage_ratio: float = 0.0
var splash_slow: float = 0.0
var _hit_ids: Array[int] = []

@onready var sprite_rect: ColorRect = get_node_or_null("SpriteRect") as ColorRect


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_setup_visual()


func _setup_visual() -> void:
	pass


func set_focus_target(target_node: Node, target_pos: Vector2) -> void:
	is_focused = true
	focus_target_node = target_node
	focus_target_pos = target_pos
	var delta_v := focus_target_pos - position
	if delta_v.length_squared() > 4.0:
		_move_dir = delta_v.normalized()
	rotation = _move_dir.angle()
	modulate = Color(1.35, 0.92, 0.72, 1.0)


func _process(delta: float) -> void:
	var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0)
	if is_focused:
		if focus_target_node != null and is_instance_valid(focus_target_node) and focus_target_node.is_active:
			focus_target_pos = focus_target_node.position
			var to_t := focus_target_pos - position
			if to_t.length_squared() > 4.0:
				_move_dir = _move_dir.lerp(to_t.normalized(), minf(1.0, eff_delta * 10.0)).normalized()
				rotation = _move_dir.angle()
		var step_v := _move_dir * (speed * 1.25 * eff_delta)
		position += step_v
		_traveled += step_v.length()
		for zombie in get_tree().get_nodes_in_group("zombies"):
			if is_instance_valid(zombie) and zombie.is_active and not (zombie.get_instance_id() in _hit_ids):
				if zombie == focus_target_node and zombie.position.distance_to(position) < 34.0:
					_hit_zombie(zombie)
					return
				if zombie.position.distance_to(position) < 26.0:
					_hit_zombie(zombie)
					return
	else:
		var step := speed * eff_delta
		position.x += step
		_traveled += absf(step)
		for zombie in get_tree().get_nodes_in_group("zombies"):
			if is_instance_valid(zombie) and zombie.is_active and zombie.get_row() == row and not (zombie.get_instance_id() in _hit_ids):
				if absf(zombie.position.x - position.x) < 28.0:
					_hit_zombie(zombie)
					return

	if (max_travel > 0.0 and _traveled >= max_travel) or position.x > 1400 or position.x < -100 or position.y < -80 or position.y > 800:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("zombies"):
		_hit_zombie(body)


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("zombies"):
		_hit_zombie(area)


func _hit_zombie(zombie: Node) -> void:
	if not is_instance_valid(zombie) or not zombie.is_active:
		return
	var zid := zombie.get_instance_id()
	if zid in _hit_ids:
		return
	_hit_ids.append(zid)
	var is_crit := StatPipeline.roll_crit()
	var final_dmg := damage * (2.0 if is_crit else 1.0)
	var dtype := "ice" if slow_effect > 0.0 else "normal"
	zombie.take_damage(final_dmg, dtype)
	if not _is_pos_hidden_in_fog(zombie.position):
		_spawn_damage_popup(zombie.position + Vector2(0, -45), int(round(final_dmg)), is_crit)
		var spark_col := Color(0.45, 0.85, 1.0) if slow_effect > 0.0 else (Color(0.85, 0.55, 1.0) if max_travel > 0.0 else Color(0.55, 1.0, 0.45))
		FeedbackFX.spawn_hit_spark(get_parent(), position, Color(1.0, 0.92, 0.25) if is_crit else spark_col)
	if slow_effect > 0 and is_instance_valid(zombie) and zombie.is_active:
		zombie.apply_slow(slow_effect, slow_duration)
	BuildCombatEngine.on_projectile_hit(self, zombie, final_dmg, is_crit)
	if splash_radius > 0.0 and splash_damage_ratio > 0.0:
		_apply_splash(zombie, dtype)
	if pierce_remaining > 0:
		pierce_remaining -= 1
		damage *= 0.75
		return
	queue_free()


func _apply_splash(primary_zombie: Node, dtype: String) -> void:
	var s_dmg := damage * splash_damage_ratio
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.is_active and z != primary_zombie:
			if z.position.distance_to(position) <= splash_radius:
				z.take_damage(s_dmg, dtype)
				if splash_slow > 0.0 and is_instance_valid(z) and z.is_active:
					z.apply_slow(splash_slow, slow_duration)
	if not _is_pos_hidden_in_fog(position):
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.45, 0.85, 1.0, 0.75) if splash_slow > 0.0 else Color(0.65, 1.0, 0.45, 0.75), splash_radius * 0.65, 0.20)


func _is_pos_hidden_in_fog(world_pos: Vector2) -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var env := tree.get_first_node_in_group("environment_controller")
	return env != null and env.has_method("is_pos_hidden_in_fog") and bool(env.call("is_pos_hidden_in_fog", world_pos))


func _spawn_damage_popup(pos: Vector2, dmg_val: int, is_crit: bool) -> void:
	var p := get_parent()
	if p == null:
		return
	var lbl := Label.new()
	lbl.position = pos + Vector2(randf_range(-10, 10), 0)
	lbl.text = "%d!" % dmg_val if is_crit else str(dmg_val)
	lbl.add_theme_font_size_override("font_size", 20 if is_crit else 14)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.22) if is_crit else Color(0.98, 0.98, 0.98))
	lbl.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.02))
	lbl.add_theme_constant_override("outline_size", 3)
	p.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, 0.42)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.42)
	tw.chain().tween_callback(lbl.queue_free)
