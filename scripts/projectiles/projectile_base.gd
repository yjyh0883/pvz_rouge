extends Area2D
class_name ProjectileBase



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
var _use_bezier: bool = false
var _curve_start: Vector2 = Vector2.ZERO
var _curve_launch_dir: Vector2 = Vector2.RIGHT
var _curve_row_diff: int = 0
var _curve_t: float = 0.0
var _post_curve_dist: float = 0.0
var _trail_pts: Array[Vector2] = []

var pierce_remaining: int = 0
var pierce_damage_mult: float = 0.75
var armor_damage_mult: float = 1.0
var splash_radius: float = 0.0
var splash_damage_ratio: float = 0.0
var splash_slow: float = 0.0
var custom_dir: Vector2 = Vector2.ZERO
var damage_type_override: String = ""
var spin_speed: float = 0.0
var stun_duration: float = 0.0
var splash_stun_duration: float = 0.0
var is_lobbed: bool = false
var _lob: LobbedTrajectoryHelper = null
var _hit_ids: Array[int] = []

@onready var sprite_rect: ColorRect = get_node_or_null("SpriteRect") as ColorRect


func _ready() -> void :
	add_to_group("projectiles")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_setup_visual()


func _setup_visual() -> void :
	pass


func set_focus_curve(target_node: Node, target_pos: Vector2, row_diff: int = 0, launch_dir: Vector2 = Vector2.RIGHT) -> void :
	is_focused = true
	_use_bezier = true
	focus_target_node = target_node
	focus_target_pos = target_pos
	_curve_start = position
	_curve_row_diff = row_diff
	_curve_launch_dir = launch_dir.normalized() if launch_dir.length_squared() > 0.001 else Vector2.RIGHT
	_curve_t = 0.0
	_post_curve_dist = 0.0
	_move_dir = _curve_launch_dir
	_trail_pts.clear()
	_trail_pts.append(position)
	if spin_speed == 0.0:
		rotation = _curve_launch_dir.angle()
	modulate = Color(1.28, 0.96, 0.78, 1.0)


func set_focus_target(target_node: Node, target_pos: Vector2) -> void :
	set_focus_curve(target_node, target_pos, 0, Vector2.RIGHT)


func set_lobbed_target(target_node: Node, target_pos: Vector2, arc_height: float = 150.0) -> void :
	_lob = LobbedTrajectoryHelper.new()
	_lob.setup(position, target_node, target_pos, speed, arc_height)
	is_lobbed = true
	if damage_type_override == "":
		damage_type_override = "lob"


func bounce_by_umbrella() -> void :
	if is_lobbed and _lob != null:
		_lob.bounce_off_umbrella(position)


func _can_hit_focus_zombie(zombie: Node) -> bool:
	if not is_focused:
		return true
	if focus_target_node != null and is_instance_valid(focus_target_node) and bool(focus_target_node.get("is_active")):
		if _use_bezier and _curve_t < 0.82 and zombie != focus_target_node:
			return false
	return true


func play_muzzle_pop(aim_dir: Vector2) -> void :
	z_index = 3
	if spin_speed == 0.0 and aim_dir.length_squared() > 0.001:
		rotation = aim_dir.angle()
	var base_scale: = scale
	scale = base_scale * 0.45
	var tw: = create_tween()
	tw.tween_property(self, "scale", base_scale * 1.08, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", base_scale, 0.05)


func _process(delta: float) -> void :
	if is_queued_for_deletion():
		return
	var segment_start: Vector2 = global_position
	var traveled_before: float = _traveled
	var tac: = get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	var eff_delta: = delta * (tac.get_plant_speed_mult() if tac else 1.0)
	var env_w: = get_tree().get_first_node_in_group("environment_controller")
	var wind_m: = (float(env_w.call("get_projectile_wind_mult", damage_type_override == "fume" or is_focused)) if (env_w != null and env_w.has_method("get_projectile_wind_mult")) else 1.0) * ZombieMechanicTraits.get_projectile_speed_mult(self)
	if spin_speed != 0.0:
		rotation += spin_speed * eff_delta
	if is_lobbed and _lob != null:
		_lob.tick_projectile(self, eff_delta * wind_m)
		return
	if is_focused: wind_m = maxf(1.0, wind_m)
	if is_focused:
		if focus_target_node != null and is_instance_valid(focus_target_node) and focus_target_node.is_active and not IZombiePotionCombat.is_cloaked(focus_target_node):
			focus_target_pos = focus_target_node.position
		var step_v: = Vector2.ZERO
		if _use_bezier and _curve_t < 1.0:
			var arc_len: float = maxf(80.0, _curve_start.distance_to(focus_target_pos) * 1.12)
			_curve_t = minf(1.0, _curve_t + (speed * 1.25 * eff_delta * wind_m) / arc_len)
			var ctrl: = FocusFireHelper.build_curve_controls(_curve_start, focus_target_pos, _curve_row_diff, _curve_launch_dir)
			var next_pos: = FocusFireHelper.eval_cubic_bezier(ctrl["p0"], ctrl["p1"], ctrl["p2"], ctrl["p3"], _curve_t)
			step_v = next_pos - position
			if step_v.length_squared() > 0.01:
				_move_dir = step_v.normalized()
				if spin_speed == 0.0:
					rotation = _move_dir.angle()
			position = next_pos
		else:
			if focus_target_node != null and is_instance_valid(focus_target_node) and focus_target_node.is_active and not IZombiePotionCombat.is_cloaked(focus_target_node):
				var to_t: = focus_target_pos - position
				if to_t.length_squared() > 4.0:
					_move_dir = _move_dir.lerp(to_t.normalized(), minf(1.0, eff_delta * 10.0)).normalized()
					if spin_speed == 0.0:
						rotation = _move_dir.angle()
			step_v = _move_dir * (speed * 1.25 * eff_delta * wind_m)
			position += step_v
			_post_curve_dist += step_v.length()
		_traveled += step_v.length()
		if _curve_row_diff == 0 and _curve_launch_dir.x > 0.0 and is_zero_approx(_curve_launch_dir.y) and (MarshalBarricadeIntercept.try_hit(self, segment_start, traveled_before) or GraveCombatHelper.try_intercept(self, segment_start, traveled_before)):
			return
		if _trail_pts.is_empty() or _trail_pts[_trail_pts.size() - 1].distance_to(position) >= 7.0:
			_trail_pts.append(position)
			if _trail_pts.size() > 6:
				_trail_pts.remove_at(0)
		queue_redraw()
		for zombie in ZombieSpatialCache.get_all(get_tree()):
			if is_instance_valid(zombie) and zombie.is_active and not (zombie.get_instance_id() in _hit_ids) and ZombieExtendedTraits.can_projectile_hit_zombie(self, zombie):
				if zombie == focus_target_node and zombie.position.distance_to(position) < 36.0:
					_hit_zombie(zombie)
					if pierce_remaining <= 0:
						return
				elif _can_hit_focus_zombie(zombie) and zombie.position.distance_to(position) < 26.0:
					_hit_zombie(zombie)
					if pierce_remaining <= 0:
						return
		if _use_bezier and _curve_t >= 1.0 and _post_curve_dist > 180.0:
			queue_free()
			return
	elif custom_dir != Vector2.ZERO:
		var step_d: = custom_dir.normalized() * (speed * eff_delta * wind_m)
		position += step_d
		if custom_dir.x < 0.0 and is_zero_approx(custom_dir.y): RoofLayoutHelper.sync_straight_projectile_y(self, get_tree().get_first_node_in_group("grid_manager"), segment_start.x)
		_traveled += step_d.length()
		if custom_dir.x > 0.0 and is_zero_approx(custom_dir.y) and (MarshalBarricadeIntercept.try_hit(self, segment_start, traveled_before) or GraveCombatHelper.try_intercept(self, segment_start, traveled_before)):
			return
		for zombie in ZombieSpatialCache.get_all(get_tree()):
			if is_instance_valid(zombie) and zombie.is_active and not (zombie.get_instance_id() in _hit_ids) and ZombieExtendedTraits.can_projectile_hit_zombie(self, zombie):
				if zombie.position.distance_to(position) < 28.0:
					_hit_zombie(zombie)
					if pierce_remaining <= 0:
						return
	else:
		var step: = speed * eff_delta * wind_m
		var prev_x: float = position.x; position.x += step
		if RoofLayoutHelper.is_roof_active(get_tree().get_first_node_in_group("grid_manager")): RoofLayoutHelper.sync_straight_projectile_y(self, get_tree().get_first_node_in_group("grid_manager"), prev_x)
		if HeavyBallisticHelper.step_straight(self, eff_delta * wind_m): return
		_traveled += absf(step)
		if MarshalBarricadeIntercept.try_hit(self, segment_start, traveled_before, true) or GraveCombatHelper.try_intercept(self, segment_start, traveled_before, true):
			return
		BiomeEnvCombatHooks.on_projectile_step(self, segment_start); if ZombiePansidongFx.try_intercept_projectile(self): queue_free(); return
		for zombie in ZombieSpatialCache.get_in_row(get_tree(), row):
			if is_instance_valid(zombie) and zombie.is_active and ZombossBattleController.matches_row(zombie, row) and not (zombie.get_instance_id() in _hit_ids) and ZombieExtendedTraits.can_projectile_hit_zombie(self, zombie):
				if absf(zombie.position.x - position.x) < (56.0 if ZombossBattleController.is_zomboss(zombie) else 28.0):
					_hit_zombie(zombie)
					if pierce_remaining <= 0:
						return

	if (max_travel > 0.0 and _traveled >= max_travel) or position.x > 1400 or position.x < -100 or position.y < -80 or position.y > 800:
		HeavyBallisticHelper.on_range_expired(self); queue_free()


func _on_body_entered(body: Node) -> void :
	if body.is_in_group("zombies") and _can_hit_focus_zombie(body) and ZombieExtendedTraits.can_projectile_hit_zombie(self, body):
		_hit_zombie(body)


func _on_area_entered(area: Area2D) -> void :
	if area.is_in_group("zombies") and _can_hit_focus_zombie(area) and ZombieExtendedTraits.can_projectile_hit_zombie(self, area):
		_hit_zombie(area)


func _draw() -> void :
	if is_lobbed and _lob != null: _lob.draw_shadow(self, position, rotation);return
	if has_meta("_heavy_ballistic"): HeavyBallisticHelper.draw_shadow(self);return
	if not is_focused: return
	var col: = Color(1.0, 0.56, 0.18) if damage_type_override == "burn" else (Color(0.45, 0.88, 1.0) if slow_effect > 0.0 else Color(1.0, 0.84, 0.34))
	for i in range(_trail_pts.size()):
		var t: float = float(i + 1) / float(maxi(1, _trail_pts.size()))
		var lp: = to_local(_trail_pts[i])
		draw_circle(lp, lerpf(2.2, 5.4, t), Color(col.r, col.g, col.b, t * 0.48))
	if _use_bezier:
		var ground_world: = (_curve_start + Vector2(0.0, 32.0)).lerp(focus_target_pos + Vector2(0.0, 26.0), _curve_t)
		var g_local: = to_local(ground_world)
		var height_d: = clampf(absf(ground_world.y - position.y), 0.0, 90.0)
		var sh_rx: float = lerpf(8.5, 4.5, height_d / 90.0)
		var sh_ry: float = sh_rx * 0.44
		var sh_pts: = PackedVector2Array()
		for i in range(14):
			var a: float = float(i) * TAU / 14.0
			sh_pts.append(g_local + Vector2(cos(a) * sh_rx, sin(a) * sh_ry).rotated( - rotation))
		draw_colored_polygon(sh_pts, Color(0.04, 0.06, 0.04, lerpf(0.32, 0.14, height_d / 90.0)))


func _hit_zombie(zombie: Node) -> void :
	if is_queued_for_deletion() or not is_instance_valid(zombie) or not zombie.is_active:
		return
	var zid: = zombie.get_instance_id()
	if zid in _hit_ids or ZombieMechanicTraits.on_projectile_hit_check(self, zombie):
		return
	_hit_ids.append(zid)
	var is_gold: = bool(get_meta("gold_bullet", false))
	var crit_ov: = StatPipeline.get_crit_overflow(WeatherTrinketHelper.get_target_crit_bonus(zombie) + float(get_meta("bonus_crit", 0.0)))
	var is_crit: = is_gold or bool(get_meta("heavy_guaranteed_crit", false)) or StatPipeline.roll_crit(WeatherTrinketHelper.get_target_crit_bonus(zombie) + float(get_meta("bonus_crit", 0.0)))
	var final_dmg: = damage * ((1.0 if is_gold else BrainTraitService.get_crit_dmg_mult(is_crit)) + (PowerCurseItemEffects.get_overdrive_crit_dmg_bonus(crit_ov) if is_crit else 0.0) + (float(get_meta("bonus_crit_dmg", 0.0)) if is_crit else 0.0)) * WeatherTrinketHelper.get_projectile_wind_dmg_mult(self) * DlcItemEffects.get_amber_lure_dmg_mult(self, zombie) * TacticalItemCombat.get_rangefinder_dmg_mult(self)
	var sb: = float(get_meta("slowed_bonus_mult", 1.0))
	if sb > 1.0 and (bool(zombie.get("is_slowed")) or bool(zombie.get("is_stunned"))): final_dmg *= sb
	if armor_damage_mult > 1.0 and float(zombie.get("current_armor_health")) > 0.0:
		final_dmg *= armor_damage_mult
	if _hit_ids.size() > 1: final_dmg *= ZombieAffix.get_secondary_dmg_mult(zombie)
	var dtype: = damage_type_override if damage_type_override != "" else ("ice" if slow_effect > 0.0 else "normal")
	TacticalItemCombat.prepare_rangefinder_hit(self, zombie)
	ElementStatusHelper.deal_projectile_hit(self, zombie, final_dmg, dtype, true)
	if is_gold and not has_meta("gold_bullet_paid"): set_meta("gold_bullet_paid", true);PowerCurseItemEffects.on_gold_bullet_hit(zombie)
	if is_crit: BrainTraitService.on_crit_hit(self, zombie);UnlockService.add_stat("total_crits", 1, false);PowerCurseItemEffects.on_crit_overdrive(self, zombie, final_dmg, crit_ov);BiomeEnvCombatHooks.on_projectile_crit(self)
	if not _is_pos_hidden_in_fog(zombie.position):
		_spawn_damage_popup(zombie.position + Vector2(0, -45), int(round(final_dmg)), is_crit, is_crit and crit_ov > 0.0)
		var spark_col: = Color(0.45, 0.85, 1.0) if slow_effect > 0.0 else (Color(0.85, 0.55, 1.0) if (max_travel > 0.0 or dtype == "fume") else Color(0.55, 1.0, 0.45))
		FeedbackFX.spawn_hit_spark(get_parent(), position, Color(1.0, 0.92, 0.25) if is_crit else spark_col)
	if slow_effect > 0 and is_instance_valid(zombie) and zombie.is_active:
		zombie.apply_slow(slow_effect, slow_duration)
		if ElementStatusHelper.is_frost_projectile(self): ElementStatusHelper.mark_cold(zombie)
	if stun_duration > 0.0 and is_instance_valid(zombie) and zombie.is_active:
		zombie.apply_stun(stun_duration, "butter")
	BuildCombatEngine.on_projectile_hit(self, zombie, final_dmg, is_crit)
	if splash_radius > 0.0 and splash_damage_ratio > 0.0:
		_apply_splash(zombie, dtype)
	if pierce_remaining > 0:
		pierce_remaining -= 1
		damage *= pierce_damage_mult
		return
	queue_free()


func _apply_splash(primary_zombie: Node, dtype: String) -> void :
	var s_dmg: = damage * splash_damage_ratio
	var row_span: = maxi(1, ceili(splash_radius / GridManager.CELL_SIZE.y))
	for z in ZombieSpatialCache.get_near_rows(get_tree(), row, row_span):
		if is_instance_valid(z) and z.is_active and z != primary_zombie:
			if z.position.distance_to(position) <= splash_radius:
				ElementStatusHelper.deal_projectile_hit(self, z, s_dmg * ZombieAffix.get_secondary_dmg_mult(z), dtype, false)
				if splash_slow > 0.0 and is_instance_valid(z) and z.is_active:
					z.apply_slow(splash_slow, slow_duration)
					if ElementStatusHelper.is_frost_projectile(self): ElementStatusHelper.mark_cold(z)
				if splash_stun_duration > 0.0 and is_instance_valid(z) and z.is_active:
					z.apply_stun(splash_stun_duration, "butter")
	if not _is_pos_hidden_in_fog(position):
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.45, 0.85, 1.0, 0.75) if splash_slow > 0.0 else Color(0.65, 1.0, 0.45, 0.75), splash_radius * 0.65, 0.2)


func _is_pos_hidden_in_fog(world_pos: Vector2) -> bool:
	var tree: = get_tree()
	var env: = tree.get_first_node_in_group("environment_controller") if tree != null else null
	return env != null and env.has_method("is_pos_hidden_in_fog") and bool(env.call("is_pos_hidden_in_fog", world_pos))


func _spawn_damage_popup(pos: Vector2, dmg_val: int, is_crit: bool, is_super_crit: bool = false) -> void :
	BattleToastHelper.spawn_damage_popup(get_parent(), pos, dmg_val, is_crit, is_super_crit)
