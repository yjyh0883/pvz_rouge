extends PlantBase
class_name PotatoMine

## 土豆地雷：埋地蓄力后破土，踩踏触发高爆，3阶缩时返阳，4阶极速破土+眩晕

var is_armed: bool = false
var arm_timer: float = 15.0


func get_arm_duration() -> float:
	return 4.0 if star_level >= 4 else (7.0 if star_level >= 3 else 15.0)


func _ready() -> void:
	super._ready()
	arm_timer = get_arm_duration()


func _setup_visuals() -> void:
	super._setup_visuals()
	z_index = 0
	if anim_sprite != null and anim_sprite.sprite_frames != null:
		if not is_armed and anim_sprite.sprite_frames.has_animation("init"):
			anim_sprite.play("init")
		elif anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")


func setup_for_izombie() -> void:
	is_armed = true
	arm_timer = 0.0
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
		anim_sprite.play("idle")


func _attack_process(delta: float) -> void:
	if bool(get_meta("glove_carried", false)) or eco_status == "submerged":
		return
	if not is_armed:
		var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController
		arm_timer -= delta * (tac.get_plant_speed_mult() if tac != null else 1.0)
		if arm_timer <= 0.0:
			_arm()
		return
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("get_row") and not ZombieExtendedTraits.is_flying(zombie) and not ZombiePansidongRappler.is_airborne(zombie):
			if zombie.get_row() == grid_pos.y and absf(zombie.position.x - position.x) <= 58.0:
				_detonate()
				return


func _arm() -> void:
	is_armed = true
	if anim_sprite != null:
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")
		var ts := anim_sprite.scale
		var tw := create_tween()
		tw.tween_property(anim_sprite, "scale", ts * 1.25, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(anim_sprite, "scale", ts, 0.12)


func _detonate() -> void:
	if not is_active:
		return
	is_active = false
	Sfx.play("potato_boom", 0.05)
	var base_r := plant_data.explosion_range if plant_data != null else 115.0
	var dmg_range := base_r * (1.50 if star_level >= 4 else (1.35 if star_level >= 3 else 1.0))
	var dmg := get_effective_stat("explosion_damage")
	var killed := 0
	var hit_boss: bool = false
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and zombie.is_active and position.distance_to(zombie.position) <= dmg_range:
			var boss_before: float = AshBossRefundService.boss_hp(zombie)
			EarlyBossCombat.capped_hit(zombie,dmg,"burn",0.38)
			hit_boss = AshBossRefundService.was_hit(zombie, boss_before) or hit_boss
			if not is_instance_valid(zombie) or not zombie.is_active:
				killed += 1
			elif star_level >= 4 and zombie.has_method("apply_stun"):
				zombie.apply_stun(2.2, "potato_mine")
	var refund := 0 if IZombieMode.is_active() else (35 if star_level >= 4 else (20 if star_level >= 3 else 0))
	if refund > 0:
		EventBus.sun_collected.emit(refund)
		if get_parent():
			FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -28), "+%d☀" % refund, Color(1.0, 0.92, 0.35), 15)
	_spawn_explode_fx(dmg_range)
	var env_ctrl := get_tree().get_first_node_in_group("environment_controller")
	if env_ctrl and env_ctrl.has_method("dispel_fog"):
		env_ctrl.call("dispel_fog", 3.0)
	var gm := get_tree().get_first_node_in_group("game_manager") as Node2D
	if not IZombieMode.is_active():
		BuildCombatEngine.on_ash_detonate(self, gm, killed, "area", dmg, dmg_range, hit_boss)
		BrainTraitService.on_ash_detonate(self)
	if gm:
		FeedbackFX.shake_node(gm, 5.5, 0.22)
		FeedbackFX.spawn_ring_burst(gm, position, Color(1.0, 0.65, 0.22, 0.9), 95.0, 0.30)
	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x)
	queue_free()


func _spawn_explode_fx(rad: float) -> void:
	var p := get_parent()
	if p == null:
		return
	var fx_tex := VisualAssets.get_texture("res://assets/effects/potato_mine_explode/frame_00.png")
	if fx_tex == null:
		fx_tex = VisualAssets.get_texture("res://assets/effects/boom.png")
	if fx_tex != null:
		var sp := Sprite2D.new()
		sp.texture = fx_tex; sp.position = position; sp.z_index = 8
		var sc := maxf(0.95, rad / 110.0)
		sp.scale = Vector2(sc * 0.45, sc * 0.45)
		p.add_child(sp)
		var tw := sp.create_tween()
		tw.tween_property(sp, "scale", Vector2(sc * 1.15, sc * 1.15), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "modulate:a", 0.0, 0.32)
		tw.tween_callback(sp.queue_free)
