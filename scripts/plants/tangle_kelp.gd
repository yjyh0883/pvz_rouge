extends PlantBase
class_name TangleKelp

## 缠绕海草：仅限水域种植，将靠近的单只僵尸拖入水底消灭（首领改为重创）

var has_grabbed: bool = false
var _grab_range: float = 105.0


func _ready() -> void:
	super._ready()
	if shadow_sprite:
		shadow_sprite.visible = false
	if plant_data != null and plant_data.attack_range > 0.0:
		_grab_range = plant_data.attack_range
	attack_timer = 0.08


func _attack_process(delta: float) -> void:
	if has_grabbed or not is_active:
		return
	attack_timer -= delta
	if attack_timer > 0.0:
		return
	attack_timer = 0.1
	var target: Node2D = _find_target()
	if target != null:
		_grab(target)


func _find_target() -> Node2D:
	var best: Node2D = null
	var best_d: float = _grab_range
	for zv in ZombieSpatialCache.get_in_row(get_tree(), grid_pos.y):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if ZombieExtendedTraits.is_flying(z) or ZombieExtendedTraits.is_underground(z):
			continue
		var d: float = absf(z.position.x - position.x)
		if d <= best_d:
			best_d = d
			best = z
	return best


func _grab(target: Node2D) -> void:
	has_grabbed = true
	var dmg: float = get_effective_stat("explosion_damage")
	if dmg <= 0.0:
		dmg = 1800.0
	var is_boss: bool = bool(target.get("is_boss"))
	if is_boss:
		EarlyBossCombat.capped_hit(target, dmg, "trap", EarlyBossCombat.ASH_CAP)
	else:
		target.call("take_damage", maxf(dmg, float(target.get("current_health")) + float(target.get("current_armor_health")) + 999.0), "trap")
	if star_level >= 3 and not IZombieMode.is_active():
		EventBus.sun_collected.emit(15)
	if get_parent() != null:
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.28, 0.72, 0.96, 0.85), 54.0, 0.34)
	Sfx.play("water_splash", 0.08, -2.0)
	var grid := _get_grid_manager()
	if grid != null:
		grid.remove_plant(grid_pos.y, grid_pos.x, self)
	queue_free()
