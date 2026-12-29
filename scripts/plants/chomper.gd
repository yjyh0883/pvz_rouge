extends PlantBase
class_name Chomper

## 大嘴花：吞噬普通僵尸并消化；对首领/冰车改为咬伤定身；3/4阶大幅缩冷并消化回血产阳

var is_chewing: bool = false
var chew_timer: float = 0.0
var _last_grant_heal: bool = false
var _last_grant_sun: bool = false


func _setup_visuals() -> void:
	super._setup_visuals()
	if anim_sprite != null:
		anim_sprite.position = Vector2(0.0, -16.0)


func take_damage(amount: float, attacker: Node = null) -> void:
	var chew_mult := 0.50 if star_level >= 4 else (0.55 if star_level >= 3 else 0.60)
	super.take_damage(amount * chew_mult if is_chewing else amount, attacker)


func _attack_process(delta: float) -> void:
	var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0)
	if is_chewing:
		chew_timer -= eff_delta
		if chew_timer <= 0.0:
			_finish_chewing()
		return

	var target := _find_closest_target()
	if target != null:
		_chomp(target)


func _find_closest_target() -> Node2D:
	var best: Node2D = null
	var best_x := 99999.0
	var max_r := plant_data.attack_range if plant_data != null else 135.0
	for z_v in get_tree().get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or ZombieExtendedTraits.is_flying(z) or ZombieExtendedTraits.is_underground(z):
			continue
		if z.has_method("get_row") and int(z.call("get_row")) == grid_pos.y:
			if z.position.x >= position.x - 18.0 and z.position.x <= position.x + max_r:
				if z.position.x < best_x:
					best_x = z.position.x
					best = z
	return best


func _chomp(target: Node2D) -> void:
	Sfx.play("chomper_bite", 0.06, 0.0)
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
	var base_cd := get_effective_stat("attack_cooldown")
	var cd_scale := 0.50 if star_level >= 4 else (0.65 if star_level >= 3 else 1.0)
	var is_huge := ZombieCCResistanceCatalog.is_unswallowable(target)
	if is_huge:
		var was_boss: bool = bool(target.get("is_boss"))
		var was_nf: bool = BossControlService.is_non_farm_summon(target)
		var bite_dmg := get_effective_stat("attack_damage")
		target.call("take_damage", bite_dmg, "normal")
		var killed: bool = not is_instance_valid(target) or not bool(target.get("is_active"))
		if not killed and target.has_method("apply_stun"):
			target.call("apply_stun", 1.2, "chomp")
		_last_grant_heal = killed and not was_boss
		_last_grant_sun = killed and not was_boss and not was_nf
		chew_timer = 1.8 * cd_scale
	else:
		var is_nf: bool = BossControlService.is_non_farm_summon(target)
		_swallow_target(target)
		_last_grant_heal = true
		_last_grant_sun = not is_nf
		chew_timer = maxf(2.5, base_cd * cd_scale)
		if star_level >= 4:
			_bite_splash(target)

	is_chewing = true
	var digest_delay := 0.64
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("attack"):
		var sf := anim_sprite.sprite_frames
		digest_delay = maxf(0.45, float(sf.get_frame_count("attack")) / maxf(1.0, sf.get_animation_speed("attack")))
	var tw := create_tween()
	tw.tween_interval(digest_delay)
	tw.tween_callback(func() -> void:
		if is_instance_valid(self) and is_chewing and anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("digest"):
			anim_sprite.play("digest")
	)


func _swallow_target(target: Node2D) -> void:
	var arm_b := float(target.get("current_armor_health"))
	var hp_b := maxf(0.0, float(target.get("current_health")))
	_spawn_swallow_fx(target)
	target.set("current_armor_health", 0.0)
	target.set("current_health", 0.0)
	target.set("_last_damage_type", "swallow")
	BattleMetricsService.record_damage(target, arm_b, hp_b, "swallow", false)
	if target.has_method("die"):
		target.call("die")


func _spawn_swallow_fx(target: Node2D) -> void:
	var parent := get_parent()
	if parent == null or not is_instance_valid(target):
		return
	if target.has_method("is_hidden_in_fog") and bool(target.call("is_hidden_in_fog")):
		return
	var z_anim := target.get("anim_sprite") as AnimatedSprite2D
	if z_anim == null or z_anim.sprite_frames == null or not z_anim.sprite_frames.has_animation(z_anim.animation):
		return
	var tex := z_anim.sprite_frames.get_frame_texture(z_anim.animation, z_anim.frame)
	if tex == null:
		return
	var ghost := Sprite2D.new()
	ghost.name = "ChomperSwallowFx"
	ghost.texture = tex
	ghost.flip_h = z_anim.flip_h
	ghost.modulate = z_anim.modulate
	ghost.z_index = maxi(1, z_index)
	var base_pos := target.position + z_anim.position * target.scale
	var base_sc := z_anim.scale * target.scale
	ghost.position = base_pos
	ghost.scale = base_sc
	parent.add_child(ghost)
	var mouth_pos := position + Vector2(26.0, -14.0)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "position", base_pos.lerp(mouth_pos, 0.25) + Vector2(0.0, -8.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ghost, "rotation", -0.18, 0.16)
	tw.tween_property(ghost, "position", mouth_pos, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ghost, "scale", base_sc * 0.18, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ghost, "rotation", -0.62, 0.30)
	tw.parallel().tween_property(ghost, "modulate:a", 0.0, 0.26).set_delay(0.06)
	tw.tween_callback(ghost.queue_free)


func _bite_splash(primary: Node2D) -> void:
	var dmg := get_effective_stat("attack_damage") * 0.9
	for z_v in get_tree().get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z != null and is_instance_valid(z) and z != primary and bool(z.get("is_active")):
			if z.position.distance_to(position) <= 95.0:
				z.call("take_damage", dmg, "normal")


func _finish_chewing() -> void:
	is_chewing = false
	Sfx.play("chomper_gulp", 0.05, -2.0)
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
		anim_sprite.play("idle")
	if star_level >= 3:
		if _last_grant_heal:
			var heal_pct := 0.45 if star_level >= 4 else 0.30
			current_health = minf(max_effective_health, current_health + max_effective_health * heal_pct)
			refresh_damage_visuals()
			_update_health_bar()
		if _last_grant_sun and not IZombieMode.is_active():
			var sun_gain := 35 if star_level >= 4 else 25
			EventBus.sun_collected.emit(sun_gain)
			if get_parent():
				FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -36), "+%d☀" % sun_gain, Color(1.0, 0.92, 0.35), 14)
	_last_grant_heal = false
	_last_grant_sun = false
