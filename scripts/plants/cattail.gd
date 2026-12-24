extends PlantBase
class_name Cattail



const FIRE_FRAME := 4
const FALLBACK_WINDUP_SEC := 0.42

var projectile_scene: PackedScene = null
var _shoot_tween: Tween = null
var _volley_count: int = 0
var _attack_pending: bool = false
var _attack_fallback_t: float = 0.0
var _pending_shots: int = 2
var _pending_extra_t3: bool = false


func _ready() -> void :
	super._ready()
	if plant_data != null and plant_data.projectile_scene != "":
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = get_effective_stat("attack_cooldown") * 0.5


func _get_tactical() -> TacticalController:
	return get_tree().get_first_node_in_group("tactical_controller") as TacticalController


func _attack_process(delta: float) -> void :
	var tac: = _get_tactical()
	if _attack_pending:
		_attack_fallback_t -= delta
		var anim_ready: = anim_sprite != null and anim_sprite.animation == "attack" and anim_sprite.frame >= FIRE_FRAME
		var anim_done: = anim_sprite == null or anim_sprite.animation != "attack"
		if anim_ready or anim_done or _attack_fallback_t <= 0.0:
			_attack_pending = false
			var target_now: = _pick_target(tac)
			if target_now != null:
				_fire_spike(target_now, tac != null and tac.has_focus_enemies() and target_now == tac.get_focus_target_node(), false)
				for i in range(1, _pending_shots):
					var is_bonus: = _pending_extra_t3 and i == 2
					var tw: = create_tween()
					tw.tween_interval(0.14 * float(i))
					tw.tween_callback(_fire_delayed.bind(tac, is_bonus))
		return
	var eff_delta: = delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	var target: = _pick_target(tac)
	if target == null:
		attack_timer = minf(attack_timer, 0.2)
		return
	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		_volley_count += 1
		var extra_t3: = star_level >= 3 and _volley_count % 3 == 0
		var shots: = 2 + (1 if extra_t3 else 0) + BuildCombatEngine.roll_extra_shots()
		_begin_cattail_attack(shots, extra_t3, target, tac)
		attack_timer = get_effective_stat("attack_cooldown")


func _begin_cattail_attack(shots: int, extra_t3: bool, target: Node2D, tac: TacticalController) -> void :
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.speed_scale = 1.25
		anim_sprite.frame = 0
		anim_sprite.play("attack")
		if not anim_sprite.animation_finished.is_connected(_on_attack_anim_done):
			anim_sprite.animation_finished.connect(_on_attack_anim_done, CONNECT_ONE_SHOT)
		_attack_pending = true
		_attack_fallback_t = FALLBACK_WINDUP_SEC
		_pending_shots = shots
		_pending_extra_t3 = extra_t3
	else:
		_fire_spike(target, tac != null and tac.has_focus_enemies() and target == tac.get_focus_target_node(), false)
		for i in range(1, shots):
			var is_bonus: = extra_t3 and i == 2
			var tw: = create_tween()
			tw.tween_interval(0.14 * float(i))
			tw.tween_callback(_fire_delayed.bind(tac, is_bonus))


func _on_attack_anim_done() -> void :
	if is_instance_valid(self) and anim_sprite != null:
		anim_sprite.speed_scale = 1.0
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")


func _fire_delayed(tac: TacticalController, is_bonus: bool = false) -> void :
	if not is_active or not is_inside_tree():
		return
	var target: = _pick_target(tac)
	if target != null:
		_fire_spike(target, tac != null and tac.has_focus_enemies() and target == tac.get_focus_target_node(), is_bonus)


func _pick_target(tac: TacticalController) -> Node2D:
	if tac != null and tac.has_focus_enemies():
		var ft: = tac.get_focus_target_node() as Node2D
		if ft != null and is_instance_valid(ft) and bool(ft.get("is_active")):
			return ft
	var env: = get_tree().get_first_node_in_group("environment_controller")
	var best: Node2D = null
	var best_score: = 1000000000.0
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z: = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or ZombieExtendedTraits.is_underground(z) or IZombiePotionCombat.is_cloaked(z) or (ZombossBattleController.is_zomboss(z) and not ZombossBattleController.is_head_exposed(z)):
			continue
		if not ZombieExtendedTraits.is_flying(z) and env != null and env.has_method("get_fog_visibility_at"):
			if float(env.call("get_fog_visibility_at", z.position)) < 0.2:
				continue
		var fly_prio: = -220.0 if ZombieExtendedTraits.is_flying(z) else 0.0
		var score: = z.position.x + fly_prio - (60.0 if float(z.get("current_armor_health")) > 0.0 else 0.0)
		if score < best_score:
			best_score = score
			best = z
	return best


func _fire_spike(target: Node2D, is_tac_focus: bool, is_bonus: bool = false) -> void :
	if not is_active or projectile_scene == null or target == null or not is_inside_tree():
		return
	var parent_node: = get_parent()
	if parent_node == null:
		return
	var sp_pos: = anim_sprite.position if anim_sprite != null else Vector2(0.0, 2.0)
	var sp_sc: = anim_sprite.scale if anim_sprite != null else Vector2.ONE
	var local_off: = Peashooter.MUZZLE_OFFSETS.get("cattail", Vector2(-10.0, -22.0)) as Vector2
	var muzzle: = position + sp_pos + local_off * sp_sc
	var launch_dir: = Vector2(0.38, -0.92)
	var spike: = projectile_scene.instantiate() as ProjectileBase
	spike.position = muzzle
	var dmg: = get_effective_stat("attack_damage")
	if is_tac_focus:
		dmg *= BrainTraitService.get_focus_dmg_mult()
	if is_bonus:
		spike.armor_damage_mult = maxf(spike.armor_damage_mult, 1.35)
		if ZombieExtendedTraits.is_flying(target):
			dmg *= 1.35
	spike.damage = dmg
	spike.row = grid_pos.y
	if "wet_bonus_4star" in spike:
		spike.set("wet_bonus_4star", star_level >= 4)
	var t_row: = int(target.call("get_row")) if target.has_method("get_row") else grid_pos.y
	spike.set_focus_curve(target, target.position, t_row - grid_pos.y, launch_dir)
	CardInscriptionService.apply_to_projectile(self, spike)
	parent_node.add_child(spike)
	spike.play_muzzle_pop(launch_dir)
	Sfx.play("shoot_pea", 0.1, -5.0)
	FeedbackFX.spawn_muzzle_puff(parent_node, muzzle, launch_dir, Color(1.0, 0.56, 0.42))
	if anim_sprite != null:
		var base_s: = 1.06 + float(star_level - 1) * 0.04
		if _shoot_tween != null and _shoot_tween.is_valid():
			_shoot_tween.kill()
		anim_sprite.scale = Vector2(base_s * 1.12, base_s * 0.9)
		_shoot_tween = create_tween()
		_shoot_tween.tween_property(anim_sprite, "scale", Vector2(base_s, base_s), 0.11)
