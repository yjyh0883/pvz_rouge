extends Node2D
class_name BoneMarshalBarricade

## A battlefield obstacle, never a ZombieBase and never a grid occupant.
var row: int = 0
var current_health: float = 240.0
var max_health: float = 240.0
var is_active: bool = true
var remaining: float = 18.0
var marked_target: Node2D = null
var owner_boss: ZombieBase = null
var _pulse: float = 0.0


func _ready() -> void:
	add_to_group("marshal_barricades")
	z_index = 3


func _process(delta: float) -> void:
	if not is_active:
		return
	remaining -= delta
	_pulse += delta
	if remaining <= 0.0:
		deactivate()
	else:
		queue_redraw()


func take_damage(amount: float, _damage_type: String = "normal") -> void:
	if not is_active or amount <= 0.0:
		return
	current_health = maxf(0.0, current_health - amount)
	if current_health <= 0.0:
		BossPatrolInterruptHelper.on_marshal_barricade_destroyed(owner_boss)
		deactivate()
	else:
		queue_redraw()


func deactivate() -> void:
	if not is_active:
		return
	is_active = false
	marked_target = null
	remove_from_group("marshal_barricades")
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.81,0.87,0.74,0.75), 35.0, 0.24)
	queue_free()


func _draw() -> void:
	if not is_active:
		return
	var ink := Color(0.16,0.11,0.14)
	var bone := Color(0.81,0.76,0.59)
	var hi := Color(0.96,0.91,0.74)
	var glow := Color(0.37,0.96,0.92,0.72)
	draw_ellipse_shadow()
	for j in range(3):
		var x := -15.0 + 15.0 * j
		var top := Vector2(x + (2.0 if j == 1 else -2.0),-43.0 + absf(x)*0.24)
		var foot := Vector2(x,23.0)
		draw_line(top,foot,ink,14.0,true)
		draw_line(top,foot,bone,10.0,true)
		draw_line(top+Vector2(-2,1),foot+Vector2(-2,-1),hi,2.5,true)
		draw_circle(top+Vector2(-3,-2),6.4,ink)
		draw_circle(top+Vector2(3,-2),6.4,ink)
		draw_circle(top+Vector2(-3,-2),4.6,hi)
		draw_circle(top+Vector2(3,-2),4.6,bone)
	draw_line(Vector2(-17,-15),Vector2(17,9),ink,12.0,true)
	draw_line(Vector2(-17,-15),Vector2(17,9),bone,8.0,true)
	draw_line(Vector2(-17,9),Vector2(17,-15),ink,12.0,true)
	draw_line(Vector2(-17,9),Vector2(17,-15),hi,8.0,true)
	draw_arc(Vector2(0,19), 23.0,0.0,PI,18,glow,2.0,true)
	draw_rect(Rect2(-23,-63,46,6),ink)
	draw_rect(Rect2(-22,-62,44.0*clampf(current_health/max_health,0.0,1.0),4),glow)
	if marked_target != null and is_instance_valid(marked_target):
		var dest := to_local(marked_target.global_position)
		var warn := Color(1.0,0.62,0.23,0.65+0.23*sin(_pulse*17.0))
		draw_line(Vector2(0,-21),dest+Vector2(0,-16),warn,3.0,true)
		draw_arc(dest+Vector2(0,18),29.0,0,TAU,30,warn,3.0,true)


func draw_ellipse_shadow() -> void:
	draw_set_transform(Vector2(0,23),0,Vector2(1,0.27))
	draw_circle(Vector2.ZERO,27,Color(0.09,0.06,0.11,0.60))
	draw_set_transform(Vector2.ZERO)
