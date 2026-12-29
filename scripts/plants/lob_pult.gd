extends Peashooter
class_name LobPult

## 抛物线投石机植物（玉米投手 / 西瓜投手 / 冰瓜）：绕过铁门与斜坡，严格在 attack 第 2 帧弹臂扬顶时从投篮位置抛出

const FIRE_FRAME := 2
const FALLBACK_WINDUP_SEC := 0.38

var _butter_scene: PackedScene = null
var _kernel_scene: PackedScene = null
var _lob_pending: bool = false
var _lob_fallback_t: float = 0.0


func _ready() -> void:
	super._ready()
	if plant_data != null and plant_data.plant_id == "kernel_pult":
		_kernel_scene = projectile_scene
		if ResourceLoader.exists("res://scenes/projectile/butter.tscn"):
			_butter_scene = load("res://scenes/projectile/butter.tscn") as PackedScene


func _attack_process(delta: float) -> void:
	var tac := _get_tactical()
	_update_focus_state(tac)
	if _lob_pending:
		_lob_fallback_t -= delta
		var anim_ready := anim_sprite != null and anim_sprite.animation == "attack" and anim_sprite.frame >= FIRE_FRAME
		var anim_done := anim_sprite == null or anim_sprite.animation != "attack"
		if anim_ready or anim_done or _lob_fallback_t <= 0.0:
			_lob_pending = false
			_fire_lob_volley()
		return
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	if not _has_zombies_in_row(tac):
		attack_timer = minf(attack_timer, 0.22)
		return
	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		_begin_lob_attack()
		attack_timer = get_effective_stat("attack_cooldown")


func _begin_lob_attack() -> void:
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		var cd := maxf(0.55, get_effective_stat("attack_cooldown"))
		anim_sprite.speed_scale = clampf(1.5 / cd, 1.0, 1.8)
		anim_sprite.frame = 0
		anim_sprite.play("attack")
		if not anim_sprite.animation_finished.is_connected(_on_attack_anim_done):
			anim_sprite.animation_finished.connect(_on_attack_anim_done, CONNECT_ONE_SHOT)
		_lob_pending = true
		var heavy_i: float = HeavyEffortAnimHelper.play_lob_windup_strain(self)
		_lob_fallback_t = FALLBACK_WINDUP_SEC + 0.18 * heavy_i
	else:
		_fire_lob_volley()


func _shoot() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		if not anim_sprite.animation_finished.is_connected(_on_attack_anim_done):
			anim_sprite.animation_finished.connect(_on_attack_anim_done, CONNECT_ONE_SHOT)
	_fire_lob_volley()


func _fire_lob_volley() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	_spawn_single_lob(false)
	HeavyEffortAnimHelper.play_lob_release_heave(self)
	if plant_data == null:
		return
	var pid := plant_data.plant_id
	var extra := BuildCombatEngine.roll_extra_shots()
	if pid == "kernel_pult":
		var idx := 1
		if star_level >= 4:
			var tw := create_tween()
			tw.tween_interval(0.14)
			tw.tween_callback(func() -> void:
				if is_instance_valid(self) and is_active and is_inside_tree(): _spawn_single_lob(true)
			)
		for i in range(extra):
			var tw_e := create_tween()
			tw_e.tween_interval(0.16 * float(idx + i))
			tw_e.tween_callback(func() -> void:
				if is_instance_valid(self) and is_active and is_inside_tree(): _spawn_single_lob(true)
			)
	else:
		var fired_idx := 1
		if pid == "melon_pult" and star_level >= 4 and randf() < 0.28:
			var tw2 := create_tween()
			tw2.tween_interval(0.18)
			tw2.tween_callback(func() -> void:
				if is_instance_valid(self) and is_active and is_inside_tree(): _spawn_single_lob(false)
			)
			fired_idx += 1
		elif pid == "cabbage_pult" and star_level >= 4 and randf() < 0.30:
			var tw_c := create_tween()
			tw_c.tween_interval(0.18)
			tw_c.tween_callback(func() -> void:
				if is_instance_valid(self) and is_active and is_inside_tree(): _spawn_single_lob(false)
			)
			fired_idx += 1
		for _i in range(extra):
			if randf() < 0.50:
				var tw_a := create_tween()
				tw_a.tween_interval(0.18 * float(fired_idx))
				tw_a.tween_callback(func() -> void:
					if is_instance_valid(self) and is_active and is_inside_tree(): _spawn_single_lob(false)
				)
				fired_idx += 1


func _spawn_single_lob(force_kernel: bool) -> void:
	var parent_node := get_parent()
	if parent_node == null or plant_data == null:
		return
	var tac := _get_tactical()
	var use_focus := tac != null and tac.has_focus_enemies() and _is_focus_in_range(tac)
	var max_range := _get_effective_range()
	var target_row := tac.get_focus_row() if use_focus else grid_pos.y
	var target_z: Node2D = tac.get_focus_target_node() as Node2D if use_focus else _find_nearest_zombie_in_row(target_row, max_range)
	var target_pos := tac.get_focus_position() if use_focus else (target_z.position if target_z != null else position + Vector2(360.0, 0.0))
	if max_range > 0.0 and max_range < 900.0:
		target_pos.x = minf(target_pos.x, position.x + max_range)

	var pid := plant_data.plant_id
	var use_butter := false
	if pid == "kernel_pult" and not force_kernel and _butter_scene != null:
		var arch_b := float(BuildArchetypeService.get_active_profile(null).get("butter_chance", 0.0))
		var base_c := 0.45 if star_level >= 4 else (0.35 if star_level >= 3 else 0.25)
		use_butter = randf() < minf(0.75, base_c + arch_b * 0.5 + BiomeEnvCombatHooks.get_butter_bonus(self))

	var scene_to_use := _butter_scene if use_butter else projectile_scene
	if scene_to_use == null:
		return
	var proj := scene_to_use.instantiate() as ProjectileBase
	var muzzle := get_muzzle_world_pos(0)
	proj.position = muzzle
	proj.row = target_row
	var dmg := get_effective_stat("attack_damage") * (BrainTraitService.get_focus_dmg_mult() if use_focus else 1.0)
	if use_butter:
		dmg *= 2.0
		proj.stun_duration = 4.8 if star_level >= 4 else 4.0
		if star_level >= 3:
			proj.splash_radius = 65.0
			proj.splash_damage_ratio = 0.45
			proj.splash_stun_duration = 1.6
	elif pid == "melon_pult":
		proj.splash_radius = 135.0 if star_level >= 3 else 115.0
		proj.splash_damage_ratio = 0.60 if star_level >= 4 else (0.50 if star_level >= 3 else 0.325)
		if star_level >= 3:
			proj.armor_damage_mult = 1.25
	elif pid == "cabbage_pult" and star_level >= 3:
		proj.armor_damage_mult = 1.25
		var c_grid: GridManager = _get_grid_manager()
		if c_grid != null:
			var c_cell: Cell = c_grid.get_cell(grid_pos.y, grid_pos.x)
			if RoofLayoutHelper.is_roof_active(c_grid) or (c_cell != null and c_cell.terrain_type == TerrainRule.TerrainType.POWER_TILE):
				dmg *= 1.15
	elif pid == "winter_melon":
		proj.set_meta("element_frost", true)
		proj.splash_radius = 145.0 if star_level >= 3 else 125.0
		proj.splash_damage_ratio = 0.55 if star_level >= 4 else (0.45 if star_level >= 3 else 0.325)
		proj.slow_effect = plant_data.slow_effect if plant_data.slow_effect > 0.0 else 0.50
		proj.splash_slow = proj.slow_effect
		proj.slow_duration = 15.0 * WeatherAdaptability.get_slow_dur_mult(self)
		if star_level >= 3 and proj is LobProjectile:
			(proj as LobProjectile).bonus_vs_slowed_mult = 1.20
		if star_level >= 4 and randf() < 0.30:
			proj.stun_duration = 1.4
			proj.set_meta("stun_source", "winter_melon_freeze")
	proj.damage = dmg
	proj.damage_type_override = "lob"
	proj.set_lobbed_target(target_z, target_pos, 155.0)
	if use_focus:
		proj.modulate = Color(1.24, 0.96, 0.80, 1.0)
	CardInscriptionService.apply_to_projectile(self, proj)
	parent_node.add_child(proj)
	Sfx.play("lob_throw", 0.08, -5.0)
	_play_shoot_mouth_fx(muzzle, Vector2.RIGHT, false, use_focus)


func _on_attack_anim_done() -> void:
	if is_instance_valid(self) and anim_sprite != null:
		anim_sprite.speed_scale = 1.0
		if _shoot_tween == null or not _shoot_tween.is_valid():
			HeavyEffortAnimHelper.reset_strain_visual(self)
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")
