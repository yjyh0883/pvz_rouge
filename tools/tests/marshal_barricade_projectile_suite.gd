extends RefCounted
class_name MarshalBarricadeProjectileSuite

const PEA := preload("res://scenes/projectile/pea.tscn")
const ICE := preload("res://scenes/projectile/ice_pea.tscn")
const KERNEL := preload("res://scenes/projectile/kernel.tscn")
const FUME := preload("res://scenes/projectile/fume.tscn")


class _Wall extends Node2D:
	var row: int = 0
	var is_active: bool = true
	var current_health: float = 100.0
	var hit_count: int = 0
	var last_type: String = ""

	func _ready() -> void:
		add_to_group("marshal_barricades")

	func take_damage(amount: float, damage_type: String = "normal") -> void:
		hit_count += 1
		last_type = damage_type
		current_health -= amount
		if current_health <= 0.0:
			is_active = false


class _Zombie extends ZombieBase:
	var direct_hits: int = 0
	var indirect_hits: int = 0

	func _ready() -> void:
		add_to_group("zombies")
		ZombieSpatialCache.invalidate()
		set_process(false)

	func take_damage(amount: float, _damage_type: String = "normal", direct_hit: bool = false) -> void:
		current_health -= amount
		if direct_hit:
			direct_hits += 1
		else:
			indirect_hits += 1


static func run(r: Node) -> void:
	var host := _host(r)
	var far := _wall(host, 0, 137.0)
	var near := _wall(host, 0, 65.0)
	var wrong := _wall(host, 1, 36.0)
	var enemy := _zombie(host, 0, 180.0)
	var shot := _shot(host)
	shot._process(0.5)
	shot._on_body_entered(enemy)
	shot._process(0.5)
	r.call("_ok", near.hit_count == 1 and near.current_health == 70.0 and far.hit_count == 0 and wrong.hit_count == 0 and enemy.direct_hits == 0 and shot.is_queued_for_deletion(), "MAR-P1: sweep chooses first same-row wall and consumes direct shot once")
	r.call("_ok", not near.is_in_group("zombies") and ZombieSpatialCache.count_alive(host.get_tree()) == 1, "MAR-P2: barricade is never a zombie target or victory count")
	host.free()

	host = _host(r)
	var wall := _wall(host, 0, 90.0)
	var first := _zombie(host, 0, 38.0)
	enemy = _zombie(host, 0, 175.0)
	shot = _shot(host)
	shot._process(0.5)
	r.call("_ok", first.direct_hits == 1 and enemy.direct_hits == 0 and wall.hit_count == 0, "MAR-P3: closer actual zombie takes the shot even when a large step crosses the wall")
	# The shot can cross a front zombie on a prior large step that stops before
	# the barricade, not only on the same step that crosses the barricade.
	wall.position.x = 155.0
	first.direct_hits = 0
	shot = _shot(host)
	shot._process(0.26)
	r.call("_ok", first.direct_hits == 1 and wall.hit_count == 0, "MAR-P3a: earlier frame does not tunnel through a front zombie while a barricade lies ahead")
	host.free()

	host = _host(r)
	wall = _wall(host, 0, 65.0)
	shot = _shot(host)
	shot.position.x = 69.0
	shot._process(0.5)
	var rear_ok := wall.hit_count == 0
	shot = _shot(host)
	shot.position.x = 102.0
	shot.custom_dir = Vector2.LEFT
	shot._process(0.5)
	var right_to_left_ok := wall.hit_count == 0
	shot = _shot(host)
	shot.position.y -= 90.0
	shot._process(0.5)
	var height_ok := wall.hit_count == 0
	shot = _shot(host)
	shot.max_travel = 38.0
	shot._process(0.5)
	r.call("_ok", rear_ok and right_to_left_ok and height_ok and wall.hit_count == 0, "MAR-P4: no rear, leftward, high or out-of-range phantom contacts")
	host.free()

	host = _host(r)
	wall = _wall(host, 0, 80.0)
	shot = _shot(host)
	shot.pierce_remaining = 1
	shot._process(0.5)
	shot = _shot(host, FUME)
	shot._process(0.5)
	shot = _shot(host, KERNEL)
	shot.set_lobbed_target(null, Vector2(190, 180), 140.0)
	shot._process(1.5)
	shot = _shot(host)
	shot.damage_type_override = "explosion"
	shot._process(0.5)
	r.call("_ok", wall.hit_count == 0, "MAR-P5: piercing, fume, lob and pure explosion bypass barricades")
	host.free()

	host = _host(r)
	wall = _wall(host, 0, 71.0)
	shot = _shot(host, ICE)
	shot.slow_effect = 0.4
	shot._process(0.5)
	var ice_ok := wall.hit_count == 1 and wall.last_type == "ice"
	shot = _shot(host)
	shot.damage_type_override = "burn"
	shot.splash_radius = 72.0
	shot.splash_damage_ratio = 0.4
	enemy = _zombie(host, 0, 110.0)
	shot._process(0.5)
	r.call("_ok", ice_ok and wall.hit_count == 2 and wall.last_type == "burn" and wall.current_health == 40.0 and enemy.direct_hits == 0 and enemy.indirect_hits == 1 and is_equal_approx(enemy.current_health, 88.0), "MAR-P6: ice and fire hit the wall; fire's secondary splash reaches the zombie once, without primary damage")
	host.free()

	host = _host(r)
	wall = _wall(host, 0, 78.0)
	enemy = _zombie(host, 0, 190.0)
	shot = _shot(host)
	shot.set_focus_curve(enemy, enemy.position)
	shot._process(0.55)
	var focus_ok := wall.hit_count == 1 and enemy.direct_hits == 0
	shot = _shot(host)
	shot.set_focus_curve(null, Vector2(200, 180))
	shot._process(0.55)
	var empty_ok := wall.hit_count == 2
	shot = _shot(host)
	shot.set_focus_curve(null, Vector2(200, 295), 1)
	shot._process(0.60)
	r.call("_ok", focus_ok and empty_ok and wall.hit_count == 2, "MAR-P7: same-lane lock or empty target still collides along its path; cross-lane curve is not frontal")
	host.free()

	host = _host(r)
	wall = _wall(host, 0, 65.0)
	wall.current_health = 25.0
	enemy = _zombie(host, 0, 173.0)
	shot = _shot(host)
	shot._process(0.5)
	shot = _shot(host)
	shot._process(0.5)
	r.call("_ok", not wall.is_active and wall.hit_count == 1 and enemy.direct_hits == 1, "MAR-P8: the killing shot is consumed, next projectile bypasses a broken wall")
	host.free()
	ZombieSpatialCache.invalidate()


static func _host(r: Node) -> Node2D:
	var host := Node2D.new()
	host.position = Vector2(80, 45)
	r.add_child(host)
	ZombieSpatialCache.invalidate()
	return host


static func _wall(host: Node2D, row: int, x: float) -> _Wall:
	var wall := _Wall.new()
	wall.position = Vector2(x, 180)
	wall.row = row
	host.add_child(wall)
	return wall


static func _zombie(host: Node2D, row: int, x: float) -> _Zombie:
	var z := _Zombie.new()
	z.position = Vector2(x, 180)
	z.row = row
	z.zombie_data = DataRegistry.get_zombie("basic")
	# ZombieBase resolves these scene children even with the test-only _ready().
	for child: Control in [ProgressBar.new(), ColorRect.new(), Label.new()]:
		child.name = "HealthBar" if child is ProgressBar else ("SpriteRect" if child is ColorRect else "Label")
		z.add_child(child)
	host.add_child(z)
	return z


static func _shot(host: Node2D, scene: PackedScene = PEA) -> ProjectileBase:
	var shot := scene.instantiate() as ProjectileBase
	shot.damage = 30.0
	shot.position = Vector2(0, 180)
	host.add_child(shot)
	shot.speed = 360.0
	shot.set_process(false)
	return shot
