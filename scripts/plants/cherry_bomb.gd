extends PlantBase
class_name CherryBomb

## 一次性爆破植物（樱桃炸弹 / 火爆辣椒 / 寒冰菇）
## 放置后短暂蓄力并按 bomber_mode 触发范围爆破、整行烈焰（融化冰面）或全屏冰冻

var explosion_timer: float = 0.8
var has_exploded: bool = false


func _ready() -> void:
	super._ready()
	_start_flash_effect()


func _process(delta: float) -> void:
	if has_exploded:
		return
	explosion_timer -= delta
	if explosion_timer <= 0.0:
		_explode()


func _start_flash_effect() -> void:
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	if target == null:
		return
	var is_ice := plant_data != null and plant_data.bomber_mode == "global_freeze"
	var flash_col := Color(0.55, 1.15, 1.8, 1.0) if is_ice else Color(1.5, 0.55, 0.55, 1.0)
	var tween := create_tween().set_loops()
	tween.tween_property(target, "modulate", flash_col, 0.14)
	tween.tween_property(target, "modulate", Color.WHITE, 0.14)


func _explode() -> void:
	has_exploded = true
	var mode := plant_data.bomber_mode if plant_data != null else "area"
	var explosion_damage := get_effective_stat("explosion_damage")
	var zombies := get_tree().get_nodes_in_group("zombies")

	var refund_sun := 0
	var fog_dur := 3.5
	var killed_count := 0
	var hit_boss: bool = false
	var dmg_range := plant_data.explosion_range if plant_data != null else 150.0

	match mode:
		"row_flame":
			Sfx.play("jalapeno_flame", 0.04)
			var flame_mult := 1.50 if star_level >= 4 else (1.25 if star_level >= 3 else 1.0)
			if star_level >= 3:
				fog_dur = 7.0
				refund_sun = 50 if star_level >= 4 else 25
			for zombie in zombies:
				if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("get_row"):
					if ZombossBattleController.matches_row(zombie, grid_pos.y):
						if ZombossBattleController.is_zomboss(zombie) and not ZombossBattleController.is_head_exposed(zombie):
							continue
						var boss_before: float = AshBossRefundService.boss_hp(zombie)
						EarlyBossCombat.capped_hit(zombie,explosion_damage * flame_mult + _calc_pct_bonus(zombie),"burn",0.38)
						hit_boss = AshBossRefundService.was_hit(zombie, boss_before) or hit_boss
						if not is_instance_valid(zombie) or not zombie.is_active:
							killed_count += 1
			ZombossBattleController.on_row_flame(get_tree(), grid_pos.y)
			var grid_ref := _get_grid_manager()
			if grid_ref:
				grid_ref.melt_ice_in_row(grid_pos.y)
			var env_row := get_tree().get_first_node_in_group("environment_controller")
			if env_row and env_row.has_method("on_row_flame"):
				env_row.call("on_row_flame", grid_pos.y, star_level, grid_pos.x)
			_show_row_flame_effect()
		"global_freeze":
			Sfx.play("ice_freeze", 0.04)
			var stun_dur := 4.0 * WeatherAdaptability.get_slow_dur_mult(self)
			var slow_dur := (15.0 + float(star_level - 1) * 1.0) * WeatherAdaptability.get_slow_dur_mult(self)
			var ice_mult := 2.8 if star_level >= 4 else (2.0 if star_level >= 3 else 1.0)
			var slow_amt := plant_data.slow_effect if plant_data != null else 0.5
			for zombie in zombies:
				if is_instance_valid(zombie) and zombie.is_active:
					if ZombossBattleController.is_zomboss(zombie) and not ZombossBattleController.is_head_exposed(zombie):
						continue
					var boss_before: float = AshBossRefundService.boss_hp(zombie)
					zombie.take_damage(explosion_damage * ice_mult, "ice")
					hit_boss = AshBossRefundService.was_hit(zombie, boss_before) or hit_boss
					if is_instance_valid(zombie) and zombie.is_active:
						if zombie.has_method("apply_stun"):
							zombie.apply_stun(stun_dur, "ice_shroom")
						if zombie.has_method("apply_slow"):
							zombie.apply_slow(slow_amt, slow_dur)
							ElementStatusHelper.mark_cold(zombie)
					else:
						killed_count += 1
			ZombossBattleController.on_global_freeze(get_tree())
			_show_freeze_flash_effect()
		_:
			Sfx.play("cherry_boom", 0.05)
			var base_range := plant_data.explosion_range if plant_data != null else 150.0
			dmg_range = base_range * (1.55 if star_level >= 4 else (1.35 if star_level >= 3 else 1.0))
			if star_level >= 3:
				refund_sun = 50
			for zombie in zombies:
				if is_instance_valid(zombie) and zombie.is_active:
					var is_zb := ZombossBattleController.is_zomboss(zombie)
					if is_zb and not ZombossBattleController.is_head_exposed(zombie):
						continue
					if position.distance_to(zombie.position) <= dmg_range + (45.0 if is_zb else 0.0):
						var boss_before: float = AshBossRefundService.boss_hp(zombie)
						EarlyBossCombat.capped_hit(zombie,explosion_damage + _calc_pct_bonus(zombie),"burn",0.38)
						hit_boss = AshBossRefundService.was_hit(zombie, boss_before) or hit_boss
						if not is_instance_valid(zombie) or not zombie.is_active:
							killed_count += 1
			_show_explosion_effect(dmg_range)

	if refund_sun > 0 and not IZombieMode.is_active():
		EventBus.sun_collected.emit(refund_sun)
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -28), "+%d☀" % refund_sun, Color(1.0, 0.92, 0.35), 16)

	var env_ctrl := get_tree().get_first_node_in_group("environment_controller")
	if env_ctrl and env_ctrl.has_method("dispel_fog"):
		env_ctrl.call("dispel_fog", fog_dur)
	var gm := get_tree().get_first_node_in_group("game_manager") as Node2D
	if not IZombieMode.is_active():
		BuildCombatEngine.on_ash_detonate(self, gm, killed_count, mode, explosion_damage, dmg_range, hit_boss)
		BrainTraitService.on_ash_detonate(self)
		EndingBattleFX.on_ash_exploded(self, mode, dmg_range)
		BiomeEnvRuntime.on_ash_exploded(self, mode, dmg_range)
	if gm:
		FeedbackFX.shake_node(gm, 6.0, 0.22)
		FeedbackFX.spawn_ring_burst(gm, position, Color(0.55, 0.90, 1.0, 0.85) if mode == "global_freeze" else Color(1.0, 0.65, 0.25, 0.9), 115.0, 0.34)

	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x)
	queue_free()


func _calc_pct_bonus(z: Node) -> float:
	var ehp := maxf(0.0, float(z.get("current_health"))) + maxf(0.0, float(z.get("current_armor_health")))
	return minf(2500.0, ehp * 0.06) if bool(z.get("is_boss")) else (ehp * 0.18)


func _show_explosion_effect(explosion_range: float) -> void:
	var boom := Sprite2D.new()
	boom.texture = VisualAssets.get_texture("res://assets/effects/boom.png")
	boom.position = position
	var base_scale: float = maxf(1.0, explosion_range / 110.0)
	boom.scale = Vector2(base_scale * 0.4, base_scale * 0.4)
	get_parent().add_child(boom)

	var tween := boom.create_tween()
	tween.tween_property(boom, "scale", Vector2(base_scale * 1.25, base_scale * 1.25), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(boom, "modulate:a", 0.0, 0.35)
	tween.tween_callback(boom.queue_free)


func _show_row_flame_effect() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var row_y := GridManager.GRID_START_Y + grid_pos.y * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	var center_x := GridManager.GRID_START_X + GridManager.COLS * GridManager.CELL_SIZE.x * 0.5
	var frames := VisualAssets.get_effect_frames("jalapeno_explode", 14.0, false)
	var flame := AnimatedSprite2D.new()
	flame.sprite_frames = frames
	flame.position = Vector2(center_x, row_y - 12.0)
	flame.scale = Vector2(1.18, 0.92)
	flame.z_index = 6
	parent_node.add_child(flame)
	flame.play("play")
	var tw := flame.create_tween()
	tw.tween_interval(0.38)
	tw.tween_property(flame, "modulate:a", 0.0, 0.24)
	tw.tween_callback(flame.queue_free)
	FlameFXHelper.spawn_row_flame_burst(parent_node, grid_pos.y, star_level)


func _show_freeze_flash_effect() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var overlay := ColorRect.new()
	overlay.position = Vector2(-560.0, -360.0)
	overlay.size = Vector2(2400.0, 1440.0)
	overlay.color = Color(0.42, 0.80, 1.0, 0.42)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 8
	parent_node.add_child(overlay)
	var tw := overlay.create_tween()
	tw.tween_property(overlay, "color:a", 0.0, 0.55)
	tw.tween_callback(overlay.queue_free)
