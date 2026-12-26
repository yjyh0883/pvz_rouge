extends PlantBase
class_name GiantWallNut



const ROLL_SPEED: = 190.0
const ROLL_HIT_X: = 58.0
const ROLL_EXIT_X: = 1140.0
const QUAKE_RADIUS_BASE: = 135.0
const QUAKE_RADIUS_T3: = 165.0
const TITAN_REGEN_INTERVAL: = 4.0
const BOWL_CRUSH_DMG: = 1800.0

var is_rolling: bool = false
var _roll_row: int = 0
var _hit_ids: Dictionary = {}
var _grid_detached: bool = false
var _shake_cd: float = 0.0
var _next_quake_ratio: float = 0.75
var _regen_timer: float = TITAN_REGEN_INTERVAL


func _ready() -> void :
	super._ready()
	_roll_row = grid_pos.y


func _setup_visuals() -> void :
	super._setup_visuals()
	_roll_row = grid_pos.y
	var is_bowl: = bool(get_meta("bowling_mode", false))
	if shadow_sprite != null:
		shadow_sprite.scale = Vector2(1.18, 1.05) if is_bowl else Vector2(2.42, 1.18)
		shadow_sprite.position = Vector2(0, 38) if is_bowl else Vector2(0, 44)
	if anim_sprite != null:
		if is_bowl:
			anim_sprite.position = Vector2(0, -6)
			anim_sprite.scale = Vector2(1.24, 1.18)
		else:
			anim_sprite.position = Vector2(0, -20)
			var sx: = 1.08 + float(star_level - 1) * 0.03
			var sy: = 1.02 + float(star_level - 1) * 0.025
			anim_sprite.scale = Vector2(sx, sy)
	if health_bar != null and not is_bowl:
		health_bar.position = Vector2(-68, -94)
		health_bar.size = Vector2(136, 10)


func _attack_process(delta: float) -> void :
	if _shake_cd > 0.0:
		_shake_cd = maxf(0.0, _shake_cd - delta)
	if is_rolling:
		_tick_rolling(delta)
		return
	if star_level >= 4 and current_health < max_effective_health:
		_regen_timer -= delta
		if _regen_timer <= 0.0:
			_regen_timer = TITAN_REGEN_INTERVAL
			current_health = minf(max_effective_health, current_health + max_effective_health * 0.05)
			_update_health_bar()
			refresh_damage_visuals()


func _tick_rolling(delta: float) -> void :
	position.x += ROLL_SPEED * delta
	for z_v in _query_row_zombies(_roll_row):
		var z: = z_v as Node2D
		if not _is_valid_crush_target(z, _roll_row):
			continue
		var zid: = z.get_instance_id()
		if _hit_ids.has(zid):
			continue
		if absf(z.position.x - position.x) <= ROLL_HIT_X:
			_hit_ids[zid] = true
			_crush_zombie(z)
	if position.x >= ROLL_EXIT_X:
		_finish_roll()


func take_damage(amount: float, attacker: Node = null) -> void :
	if is_rolling:
		return
	var eff_dmg: = amount
	if star_level >= 3:
		eff_dmg *= 0.85
	var cap_ratio: = 0.2 if star_level >= 4 else 0.25
	var cap: = max_effective_health * cap_ratio
	var capped: = false
	if eff_dmg > cap and max_effective_health > 0.0:
		eff_dmg = cap
		capped = true
	super.take_damage(eff_dmg, attacker)
	if not is_active:
		return
	if capped and get_parent() != null and _shake_cd <= 0.0:
		_shake_cd = 0.25
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -96), "泰坦限伤", Color(1.0, 0.88, 0.34), 14)
	if star_level >= 4 and attacker != null and is_instance_valid(attacker) and bool(attacker.get("is_active")):
		var dmg_pct: = float(StatPipeline.get_total_stats().get("damage_pct", 0.0))
		attacker.call("take_damage", 60.0 * (1.0 + dmg_pct), "normal")
		if is_instance_valid(attacker) and bool(attacker.get("is_active")) and attacker.has_method("apply_slow"):
			attacker.call("apply_slow", 0.3, 1.4)
	while _next_quake_ratio > 0.05 and max_effective_health > 0.0 and current_health <= max_effective_health * _next_quake_ratio:
		_next_quake_ratio -= 0.25
		_trigger_titan_quake()


func _trigger_titan_quake() -> void :
	if not is_inside_tree():
		return
	var rad: = QUAKE_RADIUS_T3 if star_level >= 3 else QUAKE_RADIUS_BASE
	var base_dmg: = get_effective_stat("attack_damage")
	if base_dmg <= 0.0:
		base_dmg = 280.0
	for oz_v in ZombieSpatialCache.get_near_rows(get_tree(), grid_pos.y, 1):
		var oz: = oz_v as Node2D
		if oz == null or not is_instance_valid(oz) or not bool(oz.get("is_active")):
			continue
		if oz.position.distance_to(position) <= rad:
			var is_b: = bool(oz.get("is_boss"))
			var armor_mult: = 1.4 if (star_level >= 3 and float(oz.get("current_armor_health")) > 0.0) else 1.0
			oz.position.x = minf(1220.0, oz.position.x + (14.0 if is_b else 38.0))
			oz.call("take_damage", base_dmg * armor_mult, "normal")
			if is_instance_valid(oz) and bool(oz.get("is_active")):
				BuildCombatEngine.apply_stun_to_zombie(oz, 1.0, "giant_wallnut")
	Sfx.play("bowling_impact", 0.08, -1.0)
	if get_parent():
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -104), "泰坦震荡!", Color(1.0, 0.84, 0.26), 16)
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.96, 0.76, 0.28, 0.9), rad * 0.85, 0.3)
	var gm: = get_tree().get_first_node_in_group("game_manager") as Node2D
	if gm:
		FeedbackFX.shake_node(gm, 5.8, 0.22)


func start_rolling() -> void :
	if is_rolling or not is_active:
		return
	is_rolling = true
	_roll_row = grid_pos.y
	_hit_ids.clear()
	_detach_from_grid()
	z_index = 6
	if health_bar: health_bar.visible = false
	if star_label: star_label.visible = false
	if _eco_badge: _eco_badge.visible = false
	if anim_sprite != null:
		tint_comp.clear_factor("damage", anim_sprite)
		anim_sprite.rotation = 0.0
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("roll"):
			anim_sprite.play("roll")
	if get_parent():
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -44), "巨岩滚压!", Color(1.0, 0.86, 0.3), 15)
	Sfx.play("bowling", 0.04, 0.0)


func _crush_zombie(z: Node2D) -> void :
	Sfx.play("bowling_impact", 0.08, 0.0)
	var base_dmg: = BOWL_CRUSH_DMG
	var is_boss: = bool(z.get("is_boss"))
	var dmg: = base_dmg * (1.35 if star_level >= 3 else 1.0) * (0.65 if is_boss else 1.0) * (1.4 if (star_level >= 3 and float(z.get("current_armor_health")) > 0.0) else 1.0)
	z.position.x = minf(1220.0, z.position.x + (18.0 if is_boss else 42.0))
	z.call("take_damage", dmg, "crush")
	if is_instance_valid(z) and bool(z.get("is_active")):
		BuildCombatEngine.apply_stun_to_zombie(z, 1.5 if star_level >= 3 else 0.9, "giant_wallnut")
	SecretSeedBowling.on_nut_hit(self, z)
	if get_parent():
		FeedbackFX.spawn_ring_burst(get_parent(), z.position, Color(0.92, 0.72, 0.3, 0.88), 78.0, 0.24)
	if _shake_cd <= 0.0 and is_inside_tree():
		_shake_cd = 0.14
		var gm: = get_tree().get_first_node_in_group("game_manager") as Node2D
		if gm:
			FeedbackFX.shake_node(gm, 4.8, 0.16)


func _finish_roll() -> void :
	if not is_active:
		return
	SecretSeedBowling.on_nut_finish(self)
	is_active = false
	queue_free()


func _detach_from_grid() -> void :
	if _grid_detached:
		return
	_grid_detached = true
	if is_inside_tree():
		var grid: = _get_grid_manager()
		if grid:
			grid.remove_plant(grid_pos.y, grid_pos.x, self)


func _is_valid_crush_target(z: Node2D, row: int) -> bool:
	if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
		return false
	if z.has_method("get_row") and int(z.call("get_row")) != row:
		return false
	var st_v: Variant = z.get("trait_state")
	if st_v is Dictionary:
		var st: = st_v as Dictionary
		if str(st.get("digger_phase", "")) == "tunnel" or bool(st.get("flying", false)):
			return false
	return true


func _query_row_zombies(row: int) -> Array:
	if not is_inside_tree():
		return []
	var cached: = ZombieSpatialCache.get_in_row(get_tree(), row)
	return cached if not cached.is_empty() else get_tree().get_nodes_in_group("zombies")
