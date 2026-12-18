extends PlantBase
class_name Peashooter

## 射手植物基类（豌豆射手 / 双发射手 / 三线射手 / 小喷菇 / 寒冰射手）
## 支持连发、三线散射、近距射程限制、子弹时间专注加速与分层弧线集火追踪

const MUZZLE_OFFSETS := {
	"peashooter": Vector2(26.0, -10.0),
	"repeater": Vector2(28.0, -14.5),
	"snow_pea": Vector2(28.0, -14.5),
	"puff_shroom": Vector2(13.0, 23.0),
	"fume_shroom": Vector2(36.0, -5.0),
}
const THREEPEATER_HEAD_MUZZLES := {
	-1: Vector2(4.0, -25.0),
	0: Vector2(12.0, -12.0),
	1: Vector2(30.5, 7.0),
}

var projectile_scene: PackedScene
var is_focus_aiming: bool = false
var _shoot_tween: Tween = null


func _ready() -> void:
	super._ready()
	if plant_data != null:
		projectile_scene = load(plant_data.projectile_scene)
		attack_timer = get_effective_stat("attack_cooldown")


func _get_tactical() -> TacticalController:
	return get_tree().get_first_node_in_group("tactical_controller") as TacticalController


func _attack_process(delta: float) -> void:
	var tac := _get_tactical()
	_update_focus_state(tac)
	var eff_delta := delta * (tac.get_plant_speed_mult() if tac else 1.0) * BuildCombatEngine.get_bastion_back_speed_mult(self, _get_grid_manager())
	if not _has_zombies_in_row(tac):
		attack_timer = minf(attack_timer, 0.22)
		return

	attack_timer -= eff_delta
	if attack_timer <= 0.0:
		var burst := maxi(1, plant_data.shots_per_burst)
		if plant_data.plant_id == "repeater":
			if star_level >= 3:
				burst += 1
			if star_level >= 4 and randf() < 0.35:
				burst += 1
		elif star_level >= 4 and randf() < 0.25:
			burst += 1
		burst += BuildCombatEngine.roll_extra_shots()
		_shoot()
		for i in range(1, burst):
			_shoot_delayed_burst(0.14 * float(i))
		attack_timer = get_effective_stat("attack_cooldown")


func _get_target_rows() -> Array[int]:
	var rows: Array[int] = []
	if plant_data != null and plant_data.multi_lane:
		for dr: int in [-1, 0, 1]:
			var r: int = grid_pos.y + dr
			if r >= 0 and r < GridManager.ROWS:
				rows.append(r)
	else:
		rows.append(grid_pos.y)
	return rows


func _get_effective_range() -> float:
	var max_range: float = plant_data.attack_range if plant_data != null else 0.0
	if plant_data != null and plant_data.plant_id == "puff_shroom" and star_level >= 3 and max_range > 0.0:
		max_range *= 1.45
	return max_range * WeatherAdaptability.get_range_mult(self) if max_range > 0.0 else 0.0


func _is_focus_in_range(tac: TacticalController) -> bool:
	if tac == null:
		return false
	return FocusFireHelper.can_plant_support_focus(self, tac.get_focus_position(), tac.get_focus_row())


func _update_focus_state(tac: TacticalController) -> void:
	if anim_sprite != null:
		anim_sprite.flip_h = false
	is_focus_aiming = tac != null and tac.is_focus_active() and _is_focus_in_range(tac)


func get_muzzle_world_pos(lane_delta: int = 0) -> Vector2:
	var pid := plant_data.plant_id if plant_data != null else "peashooter"
	var local_off := Vector2(26.0, -10.0)
	if pid == "threepeater":
		local_off = THREEPEATER_HEAD_MUZZLES.get(clampi(lane_delta, -1, 1), THREEPEATER_HEAD_MUZZLES[0]) as Vector2
	elif MUZZLE_OFFSETS.has(pid):
		local_off = MUZZLE_OFFSETS[pid] as Vector2
	if anim_sprite == null:
		return position + local_off
	local_off *= anim_sprite.scale
	local_off = local_off.rotated(anim_sprite.rotation)
	return position + anim_sprite.position + local_off


func _play_shoot_mouth_fx(muzzle_pos: Vector2, aim_dir: Vector2, with_recoil: bool = true, focused: bool = false) -> void:
	var puff_col := Color(0.45, 0.85, 1.0) if (plant_data != null and plant_data.slow_effect > 0.0) else (Color(0.78, 0.48, 1.0) if (plant_data != null and plant_data.plant_id in ["puff_shroom", "fume_shroom"]) else Color(0.55, 1.0, 0.45))
	if focused:
		puff_col = puff_col.lerp(Color(1.0, 0.82, 0.28), 0.48)
	FeedbackFX.spawn_muzzle_puff(get_parent(), muzzle_pos, aim_dir, puff_col)
	if with_recoil and anim_sprite != null and is_inside_tree():
		var base_s := 1.06 + float(star_level - 1) * 0.04
		if _shoot_tween != null and _shoot_tween.is_valid():
			_shoot_tween.kill()
		anim_sprite.scale = Vector2(base_s * (1.18 if focused else 1.13), base_s * (0.85 if focused else 0.90))
		_shoot_tween = create_tween()
		_shoot_tween.tween_property(anim_sprite, "scale", Vector2(base_s, base_s), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _has_zombies_in_row(tac: TacticalController = null) -> bool:
	var max_range: float = _get_effective_range()
	if tac != null and tac.has_focus_enemies() and _is_focus_in_range(tac):
		return true
	var target_rows := _get_target_rows()
	var env := get_tree().get_first_node_in_group("environment_controller")
	for zombie in ZombieSpatialCache.get_in_rows(get_tree(), target_rows):
		if is_instance_valid(zombie) and zombie.is_active and zombie.has_method("get_row"):
			if zombie.get_row() in target_rows and zombie.position.x > position.x:
				if max_range <= 0.0 or (zombie.position.x - position.x) <= max_range:
					if WeatherAdaptability.can_plant_detect_zombie(self, zombie as Node2D, env):
						return true
	return false


func _shoot() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var dmg := get_effective_stat("attack_damage")
	var max_range: float = _get_effective_range()
	var slow: float = plant_data.slow_effect if plant_data != null else 0.0
	var parent_node := get_parent()
	if parent_node == null:
		return
	var shot_sfx := "shoot_ice" if slow > 0.0 else ("shoot_spore" if (plant_data != null and plant_data.plant_id == "puff_shroom") else "shoot_pea")
	Sfx.play(shot_sfx, 0.10, -6.0)

	var tac := _get_tactical()
	var use_focus: bool = tac != null and tac.has_focus_enemies() and _is_focus_in_range(tac)
	if use_focus:
		var target_row: int = tac.get_focus_row()
		var row_diff: int = target_row - grid_pos.y
		var head_delta: int = clampi(row_diff, -1, 1) if (plant_data != null and plant_data.plant_id == "threepeater") else 0
		var muzzle := get_muzzle_world_pos(head_delta)
		var fpos := tac.get_focus_position()
		var pea := projectile_scene.instantiate() as ProjectileBase
		pea.position = muzzle
		pea.damage = dmg * BrainTraitService.get_focus_dmg_mult()
		pea.row = grid_pos.y
		pea.slow_effect = slow
		if slow > 0.0:
			pea.slow_duration = 3.0 * WeatherAdaptability.get_slow_dur_mult(self)
		_apply_tier_projectile_traits(pea)
		CardInscriptionService.apply_to_projectile(self, pea)
		if max_range > 0.0 and max_range < 900.0:
			pea.max_travel = max_range + 45.0
		pea.set_focus_curve(tac.get_focus_target_node(), fpos, row_diff, Vector2.RIGHT)
		parent_node.add_child(pea)
		pea.play_muzzle_pop(Vector2.RIGHT)
		_play_shoot_mouth_fx(muzzle, Vector2.RIGHT, true, true)
		return

	var rows := _get_target_rows()
	for i in range(rows.size()):
		var target_row := rows[i]
		var muzzle := get_muzzle_world_pos(target_row - grid_pos.y)
		var pea := projectile_scene.instantiate() as ProjectileBase
		pea.position = muzzle
		pea.damage = dmg
		pea.row = target_row
		pea.slow_effect = slow
		if slow > 0.0:
			pea.slow_duration = 3.0 * WeatherAdaptability.get_slow_dur_mult(self)
		_apply_tier_projectile_traits(pea)
		if max_range > 0.0 and max_range < 900.0:
			pea.max_travel = max_range + 40.0
		var is_lob := plant_data != null and plant_data.lobbed_projectile
		var lob_z := _find_nearest_zombie_in_row(target_row, max_range) if is_lob else null
		if is_lob and lob_z != null:
			pea.set_lobbed_target(lob_z, lob_z.position)
		CardInscriptionService.apply_to_projectile(self, pea)
		parent_node.add_child(pea)
		pea.play_muzzle_pop(Vector2.RIGHT)
		_play_shoot_mouth_fx(muzzle, Vector2.RIGHT, i == 0)

		if not is_lob and target_row != grid_pos.y:
			var target_y := GridManager.GRID_START_Y + target_row * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5 - 10.0
			var tw := pea.create_tween()
			tw.tween_property(pea, "position:y", target_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _find_nearest_zombie_in_row(target_row: int, max_range: float) -> Node2D:
	var best: Node2D = null
	var best_x := 99999.0
	for zv in ZombieSpatialCache.get_in_row(get_tree(), target_row):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and not ZombieExtendedTraits.is_flying(z) and not ZombieExtendedTraits.is_underground(z) and z.has_method("get_row") and int(z.call("get_row")) == target_row and z.position.x > position.x:
			if (max_range <= 0.0 or (z.position.x - position.x) <= max_range) and z.position.x < best_x:
				best_x = z.position.x
				best = z
	return best


func _apply_tier_projectile_traits(pea: ProjectileBase) -> void:
	if plant_data == null or star_level < 3:
		return
	if Tier4BranchService.apply_projectile_traits(self, pea):
		return
	match plant_data.plant_id:
		"peashooter":
			pea.pierce_remaining = 2 if star_level >= 4 else 1
			pea.pierce_damage_mult = 0.80
		"puff_shroom":
			pea.pierce_remaining = 2 if star_level >= 4 else 1
		"threepeater":
			pea.splash_radius = 85.0 if star_level >= 4 else 70.0
			pea.splash_damage_ratio = 0.65 if star_level >= 4 else 0.45
		"snow_pea":
			pea.splash_radius = 105.0 if star_level >= 4 else 85.0
			pea.splash_damage_ratio = 0.55 if star_level >= 4 else 0.40
			pea.splash_slow = plant_data.slow_effect
			pea.slow_duration = (4.2 if star_level >= 4 else 3.0) * WeatherAdaptability.get_slow_dur_mult(self)


func _shoot_delayed_burst(delay: float = 0.14) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(_shoot)
