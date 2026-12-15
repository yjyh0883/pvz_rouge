extends Node2D
class_name LawnMower

## 原版 PvZ 草坪小推车（单路容错兜底：首破横扫清线，受损后需于休整营修复）

signal mower_triggered(row_index: int)

const REST_X := 134.0
const TRIGGER_X := 156.0
const DRIVE_SPEED := 620.0
const EXIT_X := 1340.0

var row: int = 0
var is_running: bool = false
var _exhaust_timer: float = 0.0
var _smoke_offset: float = 0.0


static func spawn_row_mowers(parent: Node, damaged_rows: Array, on_triggered: Callable) -> Array[LawnMower]:
	var spawned: Array[LawnMower] = []
	if parent == null:
		return spawned
	for c in parent.get_children():
		if c is LawnMower and is_instance_valid(c):
			c.queue_free()
	for r in range(GridManager.ROWS):
		if r in damaged_rows:
			continue
		var mower := LawnMower.new()
		mower.row = r
		var cy := GridManager.GRID_START_Y + float(r) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5 + 14.0
		mower.position = Vector2(REST_X, cy)
		mower.z_index = 4
		if on_triggered.is_valid():
			mower.mower_triggered.connect(on_triggered)
		parent.add_child(mower)
		spawned.append(mower)
	return spawned


func _process(delta: float) -> void:
	if not is_running:
		_check_trigger()
		return
	position.x += DRIVE_SPEED * delta
	_smoke_offset += delta * 28.0
	_exhaust_timer -= delta
	if _exhaust_timer <= 0.0:
		_exhaust_timer = 0.08
		FeedbackFX.spawn_ring_burst(get_parent(), position + Vector2(-24, -6), Color(0.85, 0.85, 0.82, 0.45), 14.0, 0.22)
	queue_redraw()
	_sweep_row_zombies()
	if position.x >= EXIT_X:
		queue_free()


func _check_trigger() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or not z.is_active:
			continue
		if z.has_method("get_row") and int(z.call("get_row")) == row:
			if z.position.x <= TRIGGER_X:
				_activate()
				return


func _activate() -> void:
	if is_running:
		return
	is_running = true
	Sfx.play("mower_start", 0.03)
	mower_triggered.emit(row)
	FeedbackFX.shake_node(get_parent() as Node2D, 5.5, 0.24)
	FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(18, -32), "小推车启动!", Color(1.0, 0.88, 0.30), 15)
	_sweep_row_zombies()


func _sweep_row_zombies() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or not z.is_active:
			continue
		if z.has_method("get_row") and int(z.call("get_row")) == row:
			if z.position.x <= position.x + 38.0 and z.position.x >= position.x - 160.0:
				if z.has_method("take_damage"):
					z.call("take_damage", 99999.0, "normal")


func _draw() -> void:
	var jiggle := sin(_smoke_offset) * 1.4 if is_running else 0.0
	var base := Vector2(0.0, jiggle)
	# 阴影
	draw_circle(base + Vector2(0, 14), 16.0, Color(0, 0, 0, 0.28))
	# 推车手把
	draw_line(base + Vector2(-14, -4), base + Vector2(-26, -24), Color(0.75, 0.78, 0.82), 3.0)
	draw_line(base + Vector2(-29, -24), base + Vector2(-22, -26), Color(0.25, 0.25, 0.28), 4.0)
	# 红色底盘机壳
	draw_rect(Rect2(base + Vector2(-18, -6), Vector2(36, 15)), Color(0.84, 0.16, 0.14), true)
	draw_rect(Rect2(base + Vector2(-18, -6), Vector2(36, 15)), Color(0.45, 0.06, 0.06), false, 1.5)
	# 银色引擎顶盖与条纹
	draw_rect(Rect2(base + Vector2(-8, -14), Vector2(20, 9)), Color(0.78, 0.82, 0.88), true)
	draw_rect(Rect2(base + Vector2(2, -12), Vector2(8, 4)), Color(0.22, 0.24, 0.28), true)
	# 前后轮
	for wx in [-12.0, 11.0]:
		var wc := base + Vector2(wx, 10.0)
		draw_circle(wc, 7.0, Color(0.14, 0.14, 0.16))
		draw_circle(wc, 3.2, Color(0.75, 0.78, 0.82))
