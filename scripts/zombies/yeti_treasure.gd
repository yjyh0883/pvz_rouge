extends ZombieBase
class_name YetiTreasure

## 宝藏雪人（唯一战内金币宝箱怪）：分段掉金，推进至中线或超时后转身右逃；不啃食、逃脱不扣生命

var is_fleeing: bool = false
var _alive_time: float = 0.0
var _drop_66_done: bool = false
var _drop_33_done: bool = false
var _tag_lbl: Label = null
var _coin_scene: PackedScene = null


func _setup_visuals() -> void:
	super._setup_visuals()
	is_golden = true
	if anim_sprite:
		anim_sprite.modulate = _get_base_tint()
	if _tag_lbl == null:
		_tag_lbl = Label.new()
		_tag_lbl.position = Vector2(-46, -90)
		_tag_lbl.size = Vector2(92, 18)
		_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tag_lbl.text = "💰宝藏雪人"
		_tag_lbl.add_theme_font_size_override("font_size", 11)
		_tag_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.25))
		_tag_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.02))
		_tag_lbl.add_theme_constant_override("outline_size", 3)
		add_child(_tag_lbl)
	var gm := get_tree().get_first_node_in_group("game_manager")
	if gm and gm.get("hud") != null and gm.get("hud").has_method("show_toast"):
		gm.get("hud").show_toast("❄ 宝藏雪人出没！趁它逃跑前集火抢夺金币！", Color(1.0, 0.88, 0.25))
	Sfx.play("yeti_alert", 0.03)


func _check_plant_collision() -> void:
	pass


func _process_movement(delta: float) -> void:
	_alive_time += delta
	var eff_spd := speed * (1.25 if is_fleeing else 1.0)
	if is_slowed:
		eff_spd *= (1.0 - slow_amount)
	var grid := _get_grid_manager()
	if grid:
		var col := clampi(int((position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
		eff_spd *= TerrainRule.get_zombie_speed_mult(grid.get_terrain_at(row, col))

	if not is_fleeing:
		position.x -= eff_spd * delta
		var flee_x := GridManager.GRID_START_X + 3.2 * GridManager.CELL_SIZE.x
		if position.x <= flee_x or _alive_time >= 18.0:
			_start_fleeing()
	else:
		position.x += eff_spd * delta
		if position.x >= 1360.0:
			_escape()


func _start_fleeing() -> void:
	if is_fleeing:
		return
	is_fleeing = true
	if anim_sprite:
		anim_sprite.flip_h = true
	if _tag_lbl:
		_tag_lbl.text = "💰逃跑中!"
	Sfx.play("yeti_flee", 0.04)
	if get_parent() and not is_hidden_in_fog():
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -64), "雪人逃跑了!", Color(1.0, 0.72, 0.25), 15)


func _escape() -> void:
	if not is_active:
		return
	is_active = false
	remove_from_group("zombies")
	var gm := get_tree().get_first_node_in_group("game_manager")
	if gm and gm.get("hud") != null and gm.get("hud").has_method("show_toast"):
		gm.get("hud").show_toast("❄ 宝藏雪人带着剩余金币逃跑了！", Color(0.75, 0.90, 1.0))
	queue_free()


func take_damage(amount: float, damage_type: String = "normal") -> void:
	super.take_damage(amount, damage_type)
	if not is_active or zombie_data == null:
		return
	var max_hp := zombie_data.max_health * custom_hp_mult
	if max_hp <= 0.0:
		return
	if not TravelRunService.is_active(RunData) and EconomyService.get_wave_yeti_kills() >= 2:
		return
	var ratio := current_health / max_hp
	if not _drop_66_done and ratio <= 0.66:
		_drop_66_done = true
		_spawn_gold_coin(6)
	if not _drop_33_done and ratio <= 0.33:
		_drop_33_done = true
		_spawn_gold_coin(8)


func die() -> void:
	if not is_active:
		return
	var total_drop := EconomyService.claim_yeti_kill_gold(RunData.current_wave, RunData.current_act, TravelRunService.is_active(RunData))
	var part1 := total_drop / 3
	var part2 := total_drop / 3
	var part3 := total_drop - part1 - part2
	for amt in [part1, part2, part3]:
		if amt > 0:
			_spawn_gold_coin(amt)
	if get_parent() and not is_hidden_in_fog():
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(1.0, 0.88, 0.25, 0.95), 76.0, 0.32)
	super.die()


func _spawn_gold_coin(amount: int) -> void:
	if get_parent() == null:
		return
	if _coin_scene == null:
		_coin_scene = load("res://scenes/effects/gold_coin.tscn")
	if _coin_scene:
		var c := _coin_scene.instantiate() as GoldCoin
		c.gold_amount = amount
		c.is_from_yeti = true
		c.position = position + Vector2(randf_range(-16, 16), -28.0)
		get_parent().add_child(c)
		Sfx.play("gold_drop", 0.10, -2.0)
