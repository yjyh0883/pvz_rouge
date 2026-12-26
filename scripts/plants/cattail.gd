extends PlantBase
class_name Cattail

## 猫尾草（香蒲）：对齐原版 PvZ1 单发全图追踪尖刺（飞行气球绝对优先、最左优先、完全破雾、前后全向）

const FIRE_FRAME := 4
const FALLBACK_WINDUP_SEC := 0.42

var projectile_scene: PackedScene = null
var _shoot_tween: Tween = null
var _volley_count: int = 0
var _attack_pending: bool = false
var _attack_fallback_t: float = 0.0
var _pending_extra_t3: bool = false


func _ready() -> void:
	super._ready()
	if plant_data != null and plant_data.projectile_scene != "":
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = get_effective_stat("attack_cooldown") * 0.5


func _get_tactical() -> TacticalController:
	return get_tree().get_first_node_in_group("tactical_controller") as TacticalController


static func is_valid_target(z: Node2D, excluded_ids: Array[int] = []) -> bool:
	if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
		return false
	if z.get_instance_id() in excluded_ids:
		return false
	if z.position.x > ZombieBase.OFF_BATTLEFIELD_X and not ZombossBattleController.is_zomboss(z):
		return false
	if ZombieExtendedTraits.is_underground(z):
		return false
	if ZombiePansidongRappler.is_high_telegraph(z):
		return false
	if IZombiePotionCombat.is_cloaked(z):
		return false
	if ZombossBattleController.is_zomboss(z) and not ZombossBattleController.is_head_exposed(z):
		return false
	return true


static func select_best_target(tree: SceneTree, origin: Vector2, excluded_ids: Array[int] = []) -> Node2D:
	if tree == null:
		return null
	var best_air: Node2D = null
	var best_air_x := INF
	var best_air_d2 := INF
	var best_ground: Node2D = null
	var best_ground_x := INF
	var best_ground_d2 := INF
	for zv in ZombieSpatialCache.get_all(tree):
		var z := zv as Node2D
		if not is_valid_target(z, excluded_ids):
			continue
		var zx := z.position.x
		var d2 := origin.distance_squared_to(z.position)
		if ZombieExtendedTraits.is_flying(z):
			if zx < best_air_x - 2.0 or (absf(zx - best_air_x) <= 2.0 and d2 < best_air_d2):
				best_air = z
				best_air_x = zx
				best_air_d2 = d2
		else:
			if zx < best_ground_x - 2.0 or (absf(zx - best_ground_x) <= 2.0 and d2 < best_ground_d2):
				best_ground = z
				best_ground_x = zx
				best_ground_d2 = d2
	return best_air if best_air != null else best_ground


func get_muzzle_world_pos(_lane_delta: int = 0) -> Vector2:
	var sp_pos := anim_sprite.position if anim_sprite != null else Vector2(0.0, 2.0)
	var sp_sc := anim_sprite.scale if anim_sprite != null else Vector2.ONE
	var local_off := Peashooter.MUZZLE_OFFSETS.get("cattail", Vector2(-10.0, -22.0)) as Vector2
	return position + sp_pos + local_off * sp_sc


func _attack_process(delta: float) -> void:
	var tac := _get_tactical()
	if _attack_pending:
		_attack_fallback_t -= delta
		var anim_ready := anim_sprite != null and anim_sprite.animation == "attack" and anim_sprite.frame >= FIRE_FRAME
		var anim_done := anim_sprite == null or anim_sprite.animation != "attack"
		if anim_ready or anim_done or _attack_fallback_t <= 0.0:
			_attack_pending = false
			var target_now := _pick_target(tac)
			if target_now != null:
				var is_tac_focus := tac != null and tac.has_focus_enemies() and target_now == tac.get_focus_target_node()
				_fire_spike(target_now, is_tac_focus, _pending_extra_t3)
				var extra_anim := BuildCombatEngine.roll_extra_shots()
				if extra_anim > 0:
					_schedule_extra_spikes(extra_anim)
		return
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	var target := _pick_target(tac)
	if target == null:
		attack_timer = minf(attack_timer, 0.2)
		return
	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		_volley_count += 1
		var is_bonus_t3 := star_level >= 3 and _volley_count % 3 == 0
		_begin_cattail_attack(1, is_bonus_t3, target, tac)
		attack_timer = get_effective_stat("attack_cooldown")


func _begin_cattail_attack(_shots: int = 1, extra_t3: bool = false, target: Node2D = null, tac: TacticalController = null) -> void:
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.speed_scale = 1.25
		anim_sprite.frame = 0
		anim_sprite.play("attack")
		if not anim_sprite.animation_finished.is_connected(_on_attack_anim_done):
			anim_sprite.animation_finished.connect(_on_attack_anim_done, CONNECT_ONE_SHOT)
		_attack_pending = true
		_attack_fallback_t = FALLBACK_WINDUP_SEC
		_pending_extra_t3 = extra_t3
	elif target != null:
		var is_tac_focus := tac != null and tac.has_focus_enemies() and target == tac.get_focus_target_node()
		_fire_spike(target, is_tac_focus, extra_t3)
		var extra_fb := BuildCombatEngine.roll_extra_shots()
		if extra_fb > 0:
			_schedule_extra_spikes(extra_fb)


func _schedule_extra_spikes(extra: int) -> void:
	for i in range(extra):
		var tw := create_tween()
		tw.tween_interval(0.14 * float(i + 1))
		tw.tween_callback(func() -> void:
			if not is_instance_valid(self) or not is_active or not is_inside_tree():
				return
			var tac_n := _get_tactical()
			var t_n := _pick_target(tac_n)
			if t_n != null:
				var is_f := tac_n != null and tac_n.has_focus_enemies() and t_n == tac_n.get_focus_target_node()
				_fire_spike(t_n, is_f, false)
		)


func _on_attack_anim_done() -> void:
	if is_instance_valid(self) and anim_sprite != null:
		anim_sprite.speed_scale = 1.0
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")


func _pick_target(tac: TacticalController) -> Node2D:
	if tac != null and tac.has_focus_enemies():
		var ft := tac.get_focus_target_node() as Node2D
		if is_valid_target(ft):
			return ft
	return select_best_target(get_tree(), position)


func _fire_spike(target: Node2D, is_tac_focus: bool, is_bonus: bool = false) -> void:
	if not is_active or projectile_scene == null or target == null or not is_inside_tree():
		return
	var parent_node := get_parent()
	if parent_node == null:
		return
	var muzzle := get_muzzle_world_pos(0)
	var dx_sign := 1.0 if target.position.x >= muzzle.x else -1.0
	var launch_dir := Vector2(0.28 * dx_sign, -0.96).normalized()
	var spike := projectile_scene.instantiate() as ProjectileBase
	spike.position = muzzle
	var dmg := get_effective_stat("attack_damage")
	if is_tac_focus:
		dmg *= BrainTraitService.get_focus_dmg_mult()
	if is_bonus:
		dmg *= 1.25
		spike.armor_damage_mult = maxf(spike.armor_damage_mult, 1.35)
		if ZombieExtendedTraits.is_flying(target):
			dmg *= 1.35
		spike.scale *= 1.15
	spike.damage = dmg
	spike.row = grid_pos.y
	spike.set_meta("source_plant_id", get_instance_id())
	spike.set_meta("bonus_crit", float(spike.get_meta("bonus_crit", 0.0)) + BiomeEnvCombatHooks.get_plant_crit_bonus(self))
	if "wet_bonus_4star" in spike:
		spike.set("wet_bonus_4star", star_level >= 4)
	if spike is CattailSpike:
		(spike as CattailSpike).setup_homing(target, launch_dir, is_tac_focus)
	else:
		var t_row := int(target.call("get_row")) if target.has_method("get_row") else grid_pos.y
		spike.set_focus_curve(target, target.position, t_row - grid_pos.y, launch_dir)
	CardInscriptionService.apply_to_projectile(self, spike)
	parent_node.add_child(spike)
	spike.play_muzzle_pop(launch_dir)
	Sfx.play("shoot_pea", 0.1, -5.0)
	FeedbackFX.spawn_muzzle_puff(parent_node, muzzle, launch_dir, Color(1.0, 0.56, 0.42))
	if anim_sprite != null:
		var base_s := 1.06 + float(star_level - 1) * 0.04
		if _shoot_tween != null and _shoot_tween.is_valid():
			_shoot_tween.kill()
		anim_sprite.scale = Vector2(base_s * 1.12, base_s * 0.9)
		_shoot_tween = create_tween()
		_shoot_tween.tween_property(anim_sprite, "scale", Vector2(base_s, base_s), 0.11)
