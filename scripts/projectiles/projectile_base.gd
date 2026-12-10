extends Area2D
class_name ProjectileBase

## 子弹基类（支持 2.0× 暴击判定与飘字反馈）

var damage: float = 20.0
var speed: float = 340.0
var row: int = 0
var slow_effect: float = 0.0
var slow_duration: float = 3.0
var max_travel: float = 0.0
var _traveled: float = 0.0

@onready var sprite_rect: ColorRect = get_node_or_null("SpriteRect") as ColorRect


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_setup_visual()


func _setup_visual() -> void:
	pass


func _process(delta: float) -> void:
	var step := speed * delta
	position.x += step
	_traveled += absf(step)
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and zombie.is_active and zombie.get_row() == row:
			if absf(zombie.position.x - position.x) < 28.0:
				_hit_zombie(zombie)
				return
	if (max_travel > 0.0 and _traveled >= max_travel) or position.x > 1400 or position.x < -100:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("zombies"):
		_hit_zombie(body)


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("zombies"):
		_hit_zombie(area)


func _hit_zombie(zombie: Node) -> void:
	if not is_instance_valid(zombie):
		return
	var is_crit := StatPipeline.roll_crit()
	var final_dmg := damage * (2.0 if is_crit else 1.0)
	zombie.take_damage(final_dmg)
	_spawn_damage_popup(zombie.position + Vector2(0, -45), int(round(final_dmg)), is_crit)
	if slow_effect > 0:
		zombie.apply_slow(slow_effect, slow_duration)
	queue_free()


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
