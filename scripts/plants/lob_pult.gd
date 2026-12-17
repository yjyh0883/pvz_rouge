extends Peashooter
class_name LobPult

## 抛物线投石机植物（玉米投手 / 西瓜投手 / 冰瓜）：绕过铁门与斜坡，支持黄油定身与冰瓜重溅射减速

var _butter_scene: PackedScene = null
var _kernel_scene: PackedScene = null


func _ready() -> void:
	super._ready()
	if plant_data != null and plant_data.plant_id == "kernel_pult":
		_kernel_scene = projectile_scene
		if ResourceLoader.exists("res://scenes/projectile/butter.tscn"):
			_butter_scene = load("res://scenes/projectile/butter.tscn") as PackedScene


func _shoot() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		if not anim_sprite.animation_finished.is_connected(_on_attack_anim_done):
			anim_sprite.animation_finished.connect(_on_attack_anim_done, CONNECT_ONE_SHOT)
	_spawn_single_lob(false)
	if plant_data != null:
		if plant_data.plant_id == "kernel_pult" and star_level >= 4:
			var tw := create_tween()
			tw.tween_interval(0.14)
			tw.tween_callback(func() -> void:
				if is_active and is_inside_tree(): _spawn_single_lob(true)
			)
		elif plant_data.plant_id == "melon_pult" and star_level >= 4 and randf() < 0.28:
			var tw2 := create_tween()
			tw2.tween_interval(0.18)
			tw2.tween_callback(func() -> void:
				if is_active and is_inside_tree(): _spawn_single_lob(false)
			)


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

	var pid := plant_data.plant_id
	var use_butter := false
	if pid == "kernel_pult" and not force_kernel and _butter_scene != null:
		var arch_b := float(BuildArchetypeService.get_active_profile(null).get("butter_chance", 0.0))
		var base_c := 0.45 if star_level >= 4 else (0.35 if star_level >= 3 else 0.25)
		use_butter = randf() < minf(0.75, base_c + arch_b * 0.5)

	var scene_to_use := _butter_scene if use_butter else projectile_scene
	if scene_to_use == null:
		return
	var proj := scene_to_use.instantiate() as ProjectileBase
	var muzzle := get_muzzle_world_pos(0) + Vector2(-4.0, -18.0)
	proj.position = muzzle
	proj.row = target_row
	var dmg := get_effective_stat("attack_damage") * (BrainTraitService.get_focus_dmg_mult() if use_focus else 1.0)
	if use_butter:
		dmg *= 2.0
		proj.stun_duration = 3.4 if star_level >= 4 else 2.6
		if star_level >= 3:
			proj.splash_radius = 65.0
			proj.splash_damage_ratio = 0.45
			proj.splash_stun_duration = 1.6
	elif pid == "melon_pult":
		proj.splash_radius = 135.0 if star_level >= 3 else 115.0
		proj.splash_damage_ratio = 0.75 if star_level >= 4 else (0.65 if star_level >= 3 else 0.50)
		if star_level >= 3:
			proj.armor_damage_mult = 1.25
	elif pid == "winter_melon":
		proj.splash_radius = 145.0 if star_level >= 3 else 125.0
		proj.splash_damage_ratio = 0.68 if star_level >= 3 else 0.55
		proj.slow_effect = plant_data.slow_effect if plant_data.slow_effect > 0.0 else 0.50
		proj.splash_slow = proj.slow_effect
		proj.slow_duration = 4.0 * WeatherAdaptability.get_slow_dur_mult(self)
		if star_level >= 3 and proj is LobProjectile:
			(proj as LobProjectile).bonus_vs_slowed_mult = 1.20
		if star_level >= 4 and randf() < 0.30:
			proj.stun_duration = 1.4
	proj.damage = dmg
	proj.damage_type_override = "lob"
	proj.set_lobbed_target(target_z, target_pos, 155.0)
	if use_focus:
		proj.modulate = Color(1.24, 0.96, 0.80, 1.0)
	CardInscriptionService.apply_to_projectile(self, proj)
	parent_node.add_child(proj)
	Sfx.play("shoot_ice" if pid == "winter_melon" else "shoot_pea", 0.08, -5.0)
	_play_shoot_mouth_fx(muzzle, Vector2.RIGHT, not force_kernel, use_focus)


func _on_attack_anim_done() -> void:
	if is_instance_valid(self) and anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
		anim_sprite.play("idle")
