extends PlantBase
class_name ExplodeONut



const ROLL_SPEED: = 270.0
const ROLL_HIT_X: = 46.0
const ROLL_EXIT_X: = 1120.0
const BURN_REFLECT_BASE: = 14.0
const EMBER_ZONE_DUR: = 4.0
const EMBER_TICK: = 0.5
const EMBER_RADIUS: = 110.0
const EMBER_TICK_DMG: = 45.0

var is_rolling: bool = false
var has_detonated: bool = false
var _roll_row: int = 0
var _pulse_time: float = 0.0
var _grid_detached: bool = false
var _charge_acc: float = 0.0
var _charge_stacks: int = 0


func _ready() -> void :
	super._ready()
	_roll_row = grid_pos.y


func _setup_visuals() -> void :
	super._setup_visuals()
	_roll_row = grid_pos.y


func _attack_process(delta: float) -> void :
	if has_detonated or bool(get_meta("glove_carried", false)):
		return
	if is_rolling:
		_tick_rolling(delta)
		return
	_pulse_time += delta
	if anim_sprite != null:
		var hp_ratio: = clampf(current_health / maxf(1.0, max_effective_health), 0.0, 1.0)
		var intensity: = lerpf(0.32, 0.1, hp_ratio)
		var pulse: = 0.5 + 0.5 * sin(_pulse_time * lerpf(9.0, 4.0, hp_ratio))
		tint_comp.set_factor("ember", Color(1.0 + intensity * pulse, 1.0 - 0.06 * pulse, 1.0 - 0.06 * pulse, 1.0), anim_sprite)


func start_rolling() -> void :
	if is_rolling or has_detonated or not is_active:
		return
	is_rolling = true
	_roll_row = grid_pos.y
	_detach_from_grid()
	z_index = 6
	if health_bar: health_bar.visible = false
	if star_label: star_label.visible = false
	if _eco_badge: _eco_badge.visible = false
	if anim_sprite != null:
		tint_comp.clear_factor("ember", anim_sprite)
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("roll"):
			anim_sprite.play("roll")
	Sfx.play("bowling", 0.05, -2.0)


func _tick_rolling(delta: float) -> void :
	position.x += ROLL_SPEED * delta
	for z_v in _query_row_zombies(_roll_row):
		var z: = z_v as Node2D
		if _is_valid_bowling_target(z, _roll_row) and absf(z.position.x - position.x) <= ROLL_HIT_X:
			_detonate()
			return
	if position.x >= ROLL_EXIT_X:
		is_active = false
		queue_free()


func take_damage(amount: float, attacker: Node = null) -> void :
	if is_rolling or has_detonated:
		return
	if star_level >= 3 and amount > 0.0:
		_charge_acc += amount
		while _charge_acc >= 600.0 and _charge_stacks < 3:
			_charge_acc -= 600.0
			_charge_stacks += 1
	super.take_damage(amount, attacker)
	if has_detonated or not is_active:
		return
	if attacker != null and is_instance_valid(attacker) and bool(attacker.get("is_active")) and attacker.has_method("take_damage"):
		var dmg_pct: = float(StatPipeline.get_total_stats().get("damage_pct", 0.0))
		attacker.call("take_damage", BURN_REFLECT_BASE * (1.0 + dmg_pct), "burn")


func detonate_on_ladder(zb: Node = null) -> void :
	if has_detonated or not is_active:
		return
	if zb != null and is_instance_valid(zb):
		zb.set("current_armor_health", 0.0)
		zb.set("armor_broken", true)
		var st_v: Variant = zb.get("trait_state")
		if st_v is Dictionary:
			(st_v as Dictionary)["ladder_placed"] = true
		var zd: Resource = zb.get("zombie_data") as Resource
		var spd_m: float = float(zb.get("custom_speed_mult"))
		zb.set("speed", 21.0 * spd_m)
		if zb.has_method("take_damage"):
			var dmg_pct: = float(StatPipeline.get_total_stats().get("damage_pct", 0.0))
			zb.call("take_damage", BURN_REFLECT_BASE * (1.0 + dmg_pct), "burn")
		if is_instance_valid(zb) and bool(zb.get("is_active")) and zd != null:
			var anim := zb.get("anim_sprite") as AnimatedSprite2D
			if anim != null:
				ZombieDamageVisuals.play_preserve_progress(anim, ZombieDamageVisuals.get_anim_name(zb, "eat_alt" if bool(zb.get("is_eating")) else "walk_alt"))
	Sfx.play("armor_break", 0.08)
	if get_parent():
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -44), "焚毁梯子!", Color(1.0, 0.48, 0.16), 15)


func die() -> void :
	if has_detonated:
		return
	var by_combat: = not _suppress_combat_death
	if by_combat and is_active:
		if not IZombieMode.is_active() and BrainTraitService.get_active_brain_id() == "masochist":
			var rt: = BrainTraitService.get_runtime()
			if rt != null:
				BrainTraitRuntimeFx.handle_masochist_plant_died(rt, self)
		_detonate()
		return
	super.die()


func _detonate() -> void :
	if has_detonated:
		return
	has_detonated = true
	is_active = false
	_detach_from_grid()
	Sfx.play("explosion", 0.05, 0.0)
	var base_r: = plant_data.explosion_range if plant_data != null else 165.0
	var charge_r_mult: = 1.0 + 0.1 * float(_charge_stacks)
	var charge_d_mult: = 1.0 + 0.12 * float(_charge_stacks)
	var dmg_range: = base_r * charge_r_mult * (1.35 if star_level >= 4 else (1.2 if star_level >= 3 else 1.0)) * SecretSeedBowling.get_explode_radius_mult()
	var dmg: = get_effective_stat("explosion_damage") * charge_d_mult
	var killed: = 0
	var hit_boss: = false
	for z_v in _query_area_zombies():
		var z: = z_v as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if position.distance_to(z.position) <= dmg_range:
			var boss_before: = AshBossRefundService.boss_hp(z)
			var is_boss: = bool(z.get("is_boss"))
			var ehp: = maxf(0.0, float(z.get("current_health"))) + maxf(0.0, float(z.get("current_armor_health")))
			var pct_bonus: = minf(2000.0, ehp * 0.05) if is_boss else (ehp * 0.14)
			var armor_mult: = 1.35 if (star_level >= 4 and float(z.get("current_armor_health")) > 0.0) else 1.0
			EarlyBossCombat.capped_hit(z, (dmg + pct_bonus) * armor_mult, "burn", 0.38)
			if bool(get_meta("bowling_mode", false)): SecretSeedBowling.on_nut_hit(self, z)
			hit_boss = AshBossRefundService.was_hit(z, boss_before) or hit_boss
			if not is_instance_valid(z) or not bool(z.get("is_active")):
				killed += 1
			elif star_level >= 3:
				BuildCombatEngine.apply_stun_to_zombie(z, 1.2, "explode_o_nut")

	var refund: = 25 if star_level >= 3 and not IZombieMode.is_active() and not bool(get_meta("bowling_mode", false)) else 0
	if refund > 0:
		EventBus.sun_collected.emit(refund)
		if get_parent():
			FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -30), "+%d☀" % refund, Color(1.0, 0.92, 0.35), 15)

	if star_level >= 4 and not bool(get_meta("bowling_mode", false)) and get_parent() != null:
		_spawn_ember_zone(get_parent(), position)

	_show_explosion_fx(dmg_range)
	if bool(get_meta("bowling_mode", false)): SecretSeedBowling.on_nut_finish(self)
	var env_ctrl: = get_tree().get_first_node_in_group("environment_controller")
	if env_ctrl and env_ctrl.has_method("dispel_fog"):
		env_ctrl.call("dispel_fog", 4.0)
	var gm: = get_tree().get_first_node_in_group("game_manager") as Node2D
	if not IZombieMode.is_active() and not bool(get_meta("bowling_mode", false)):
		BuildCombatEngine.on_ash_detonate(self, gm, killed, "area", dmg, dmg_range, hit_boss)
		BrainTraitService.on_ash_detonate(self)
		EndingBattleFX.on_ash_exploded(self, "area", dmg_range)
	if gm:
		FeedbackFX.shake_node(gm, 6.8, 0.26)
		FeedbackFX.spawn_ring_burst(gm, position, Color(1.0, 0.42, 0.14, 0.92), dmg_range * 0.85, 0.34)
	queue_free()


func _spawn_ember_zone(host: Node, origin: Vector2) -> void :
	var zone: = Node2D.new()
	zone.name = "EmberZone"
	zone.position = origin
	zone.z_index = -1
	host.add_child(zone)
	var disc: = Polygon2D.new()
	var pts: = PackedVector2Array()
	for i in range(18):
		var ang: = TAU * float(i) / 18.0
		pts.append(Vector2(cos(ang) * EMBER_RADIUS * 0.65, sin(ang) * EMBER_RADIUS * 0.42))
	disc.polygon = pts
	disc.color = Color(1.0, 0.36, 0.08, 0.34)
	zone.add_child(disc)
	var tw: = zone.create_tween()
	var ticks: = int(EMBER_ZONE_DUR / EMBER_TICK)
	for _i in range(ticks):
		tw.tween_interval(EMBER_TICK)
		tw.tween_callback( func() -> void :
			if not is_instance_valid(zone) or not zone.is_inside_tree():
				return
			for zv in zone.get_tree().get_nodes_in_group("zombies"):
				var z: = zv as Node2D
				if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(zone.position) <= EMBER_RADIUS:
					z.call("take_damage", EMBER_TICK_DMG, "burn")
		)
	tw.tween_property(disc, "modulate:a", 0.0, 0.25)
	tw.tween_callback(zone.queue_free)


func _detach_from_grid() -> void :
	if _grid_detached:
		return
	_grid_detached = true
	if is_inside_tree():
		var grid: = _get_grid_manager()
		if grid:
			grid.remove_plant(grid_pos.y, grid_pos.x, self)


func _is_valid_bowling_target(z: Node2D, row: int) -> bool:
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


func _query_area_zombies() -> Array:
	return get_tree().get_nodes_in_group("zombies") if is_inside_tree() else []


func _show_explosion_fx(radius: float) -> void :
	var p: = get_parent()
	if p == null:
		return
	var boom: = Sprite2D.new()
	boom.texture = VisualAssets.get_texture("res://assets/effects/boom.png")
	boom.position = position
	boom.z_index = 8
	var sc: = maxf(1.05, radius / 110.0)
	boom.scale = Vector2(sc * 0.42, sc * 0.42)
	p.add_child(boom)
	var tw: = boom.create_tween()
	tw.tween_property(boom, "scale", Vector2(sc * 1.28, sc * 1.28), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(boom, "modulate:a", 0.0, 0.36)
	tw.tween_callback(boom.queue_free)
