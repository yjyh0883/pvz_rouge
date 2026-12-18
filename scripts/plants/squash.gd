extends PlantBase
class_name Squash

## 窝瓜：50阳光高性价比定点压杀，跃起空中无敌，3阶连跳二次砸，4阶连跳全伤且击杀返阳

var is_jumping: bool = false
var _slam_count: int = 0


func take_damage(amount: float, attacker: Node = null) -> void:
	if is_jumping:
		return
	super.take_damage(amount, attacker)


func _attack_process(_delta: float) -> void:
	if is_jumping:
		return
	var target := _find_slam_target(115.0)
	if target != null:
		_launch_slam(target)


func _find_slam_target(fwd_px: float, back_px: float = 75.0) -> Node2D:
	var best: Node2D = null
	var best_dist := 1e9
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and not ZombieExtendedTraits.is_flying(z) and z.has_method("get_row") and int(z.call("get_row")) == grid_pos.y:
			var dx := z.position.x - position.x
			if dx >= -back_px and dx <= fwd_px and absf(dx) < best_dist:
				best_dist = absf(dx)
				best = z
	return best


func _launch_slam(target: Node2D) -> void:
	is_jumping = true
	_slam_count += 1
	z_index = 8
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
	var tpos := target.position if is_instance_valid(target) else position + Vector2(50.0, 0.0)
	var mid_pos := Vector2(lerpf(position.x, tpos.x, 0.55), minf(position.y, tpos.y) - 68.0)
	var land_pos := Vector2(tpos.x, position.y)
	Sfx.play("stamp_hit", 0.08, -4.0)
	var tw := create_tween()
	tw.tween_property(self, "position", mid_pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", land_pos, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_on_slam_impact)


func _on_slam_impact() -> void:
	if not is_active or not is_inside_tree():
		return
	var base_dmg := get_effective_stat("explosion_damage")
	if _slam_count >= 2:
		base_dmg *= (1.30 if star_level >= 4 else 0.75)
	var rng_px := plant_data.explosion_range if plant_data != null else 88.0
	var killed := 0
	var hit_boss: bool = false
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and not ZombieExtendedTraits.is_flying(z) and z.has_method("get_row") and int(z.call("get_row")) == grid_pos.y:
			if absf(z.position.x - position.x) <= rng_px:
				var boss_before: float = AshBossRefundService.boss_hp(z)
				z.call("take_damage", base_dmg, "trap")
				hit_boss = AshBossRefundService.was_hit(z, boss_before) or hit_boss
				if not is_instance_valid(z) or not bool(z.get("is_active")):
					killed += 1
	Sfx.play("stamp_hit", 0.05, 0.0)
	if get_parent() != null:
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.68, 0.96, 0.36, 0.90), rng_px * 0.95, 0.24)
		FeedbackFX.shake_node(get_parent(), 4.5, 0.18)
	var gm := get_tree().get_first_node_in_group("game_manager")
	BuildCombatEngine.on_ash_detonate(self, gm, killed, "area", base_dmg, rng_px, hit_boss)
	if star_level >= 4 and killed > 0:
		var sun_back := killed * 20
		var eb := get_tree().root.get_node_or_null("EventBus")
		if eb != null:
			eb.sun_collected.emit(sun_back)
		if get_parent() != null:
			FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -40), "+%d☀ 窝瓜连杀" % sun_back, Color(1.0, 0.92, 0.30), 14)

	if star_level >= 3 and _slam_count < 2:
		var nxt := _find_slam_target(140.0, 95.0)
		if nxt != null:
			_launch_slam(nxt)
			return
	BrainTraitService.on_ash_detonate(self)
	is_active = false
	var grid := _get_grid_manager()
	if grid != null:
		grid.remove_plant(grid_pos.y, grid_pos.x, self)
	queue_free()
