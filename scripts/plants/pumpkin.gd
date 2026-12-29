extends PlantBase
class_name Pumpkin

## 南瓜头：不占主植物格的 shell 护盾壳，优先承受僵尸啃咬与冰雹，支持双层前后壳视觉

var _back_shell: Sprite2D = null
var _regen_timer: float = 4.0


func _ready() -> void:
	super._ready()
	set_process(star_level >= 4)


func _shell_scale() -> Vector2:
	return Vector2(1.10 + float(star_level - 1) * 0.02, 0.82)


func _setup_visuals() -> void:
	if _back_shell == null and ResourceLoader.exists("res://assets/plants/pumpkin/back.png"):
		_back_shell = Sprite2D.new()
		_back_shell.name = "BackShell"
		_back_shell.texture = VisualAssets.get_texture("res://assets/plants/pumpkin/back.png")
		_back_shell.z_as_relative = false
		_back_shell.z_index = -1
		_back_shell.position = Vector2(0, 2)
		_back_shell.scale = _shell_scale()
		add_child(_back_shell)
	if _back_shell != null and is_imitater_copy:
		BodyShaderHelper.apply_imitater_shader(_back_shell)
	super._setup_visuals()
	if shadow_sprite != null:
		shadow_sprite.z_as_relative = false
		shadow_sprite.z_index = -3
		shadow_sprite.position = Vector2(0, 26)
		shadow_sprite.scale = Vector2(1.05, 0.72)
	if health_bar != null:
		health_bar.position = Vector2(-28, 36)
	if star_label != null:
		star_label.position = Vector2(-34, 24)


func _play_plant_pop() -> void:
	var target := _shell_scale()
	var targets: Array[Node2D] = []
	if anim_sprite != null:
		targets.append(anim_sprite)
	if _back_shell != null:
		targets.append(_back_shell)
	if targets.is_empty():
		return
	var tween := create_tween()
	tween.set_parallel(true)
	for node in targets:
		node.scale = target * 0.65
		tween.tween_property(node, "scale", target * 1.08, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain()
	tween.set_parallel(true)
	for node in targets:
		tween.tween_property(node, "scale", target, 0.10)


func _attack_process(delta: float) -> void:
	if star_level < 4 or current_health >= max_effective_health:
		return
	_regen_timer -= delta
	if _regen_timer <= 0.0:
		_regen_timer = 4.0
		current_health = minf(max_effective_health, current_health + max_effective_health * 0.06)
		_update_health_bar()
		refresh_damage_visuals()


func take_damage(amount: float, attacker: Node = null) -> void:
	super.take_damage(amount, attacker)
	if health_bar != null:
		health_bar.position = Vector2(-28, 36)
	if star_level >= 3 and is_active and attacker != null and is_instance_valid(attacker) and bool(attacker.get("is_active")):
		var dmg_pct := float(StatPipeline.get_total_stats().get("damage_pct", 0.0))
		var thorn_dmg := (55.0 if star_level >= 4 else 32.0) * (1.0 + dmg_pct) * (imitater_bonus_mult if is_imitater_copy else 1.0)
		attacker.call("take_damage", thorn_dmg, "normal")


func die() -> void:
	if is_active and star_level >= 4 and current_health <= 0.0 and is_inside_tree():
		var now_ms := BattleClock.now_ms()
		for zv in get_tree().get_nodes_in_group("zombies"):
			var z := zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(position) <= 120.0:
				ZombieCCResistanceService.apply_knockback(z, 36.0, "regular", 1180.0)
				if now_ms - int(z.get_meta("pumpkin_stun_icd_ms", -99999)) >= 3000:
					z.set_meta("pumpkin_stun_icd_ms", now_ms)
					z.call("apply_stun", 1.0, "pumpkin_burst")
		if get_parent() != null:
			FeedbackFX.spawn_ring_burst(get_parent(), position, Color(1.0, 0.72, 0.24, 0.85), 110.0, 0.26)
			FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -36), "护壳震爆", Color(1.0, 0.82, 0.30), 14)
	super.die()
