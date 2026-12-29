extends PlantBase
class_name Garlic

## 大蒜：被啃咬后将可改道僵尸强制改道至相邻行；不可改道或被碾压时仍施加单体易伤补偿；4阶存活受击释放范围腐毒


func _is_valid_close_contact(attacker: Node) -> bool:
	if attacker == null or not is_instance_valid(attacker):
		return false
	if bool(attacker.get_meta("_is_ranged_attack", false)):
		return false
	if bool(attacker.get_meta("_is_real_bite", false)) or bool(attacker.get_meta("_is_melee_crush", false)):
		return true
	if not (attacker is Node2D):
		return false
	if ZombieExtendedTraits.is_flying(attacker) or ZombieExtendedTraits.is_underground(attacker):
		return false
	var ctrl: Node = attacker.get_node_or_null("BossFsmController")
	if ctrl != null and ctrl.has_method("get_state_id") and str(ctrl.call("get_state_id")) == "skill_cast":
		return false
	var att_row: int = int(attacker.call("get_row")) if attacker.has_method("get_row") else int(attacker.get("row"))
	return att_row == grid_pos.y and absf((attacker as Node2D).position.x - position.x) <= 85.0


func _apply_garlic_vuln(zb: Node, is_blocked: bool) -> void:
	var mult: float = 1.18 if star_level >= 3 else (1.12 if is_blocked else 1.0)
	if mult <= 1.0:
		return
	var dur_ms: int = 6000 if star_level >= 4 else (4000 if star_level >= 3 else 3000)
	ZombieCCResistanceService.apply_vuln_slot(zb, "garlic", mult, dur_ms)


func take_damage(amount: float, attacker: Node = null) -> void:
	var was_active: bool = is_active
	super.take_damage(amount, attacker)
	if not was_active or attacker == null or not is_instance_valid(attacker):
		return
	if not _is_valid_close_contact(attacker):
		return
	var blocked: bool = ZombieCCResistanceService.is_garlic_divert_blocked(attacker)
	if blocked:
		_apply_garlic_vuln(attacker, true)
		if is_active and star_level >= 4 and is_inside_tree():
			_release_toxic_cloud()
		return
	if is_active:
		divert_zombie(attacker)
		if star_level >= 4 and is_inside_tree():
			_release_toxic_cloud()
	elif star_level >= 3:
		_apply_garlic_vuln(attacker, false)


func divert_zombie(attacker: Node) -> bool:
	if not (attacker is Node2D) or not is_instance_valid(attacker) or not bool(attacker.get("is_active")):
		return false
	if ZombieCCResistanceService.is_garlic_divert_blocked(attacker):
		_apply_garlic_vuln(attacker, true)
		return false
	if bool(attacker.get_meta("garlic_shifting", false)):
		return false
	var zb := attacker as Node2D
	var cur_row: int = int(zb.call("get_row")) if zb.has_method("get_row") else int(zb.get("row"))
	var cands: Array[int] = []
	var grid := get_tree().get_first_node_in_group("grid_manager") as GridManager
	var zd: ZombieData = zb.get("zombie_data") as ZombieData
	var aff: String = zd.lane_affinity if zd != null else "land"
	var flying: bool = bool(zb.get("is_flying")) if zb.get("is_flying") != null else false
	var allow_water: bool = flying or aff in ["water", "both"] or (zd != null and zd.zombie_id in ["duck_tube", "dolphin_rider", "balloon", "canal_harpooner"])
	for nr in [cur_row - 1, cur_row + 1]:
		if nr < 0 or nr >= GridManager.ROWS:
			continue
		if not allow_water and grid != null and grid.get_terrain_at(nr, 0) == TerrainRule.TerrainType.WATER:
			continue
		cands.append(nr)
	if cands.is_empty():
		return false
	var new_row := cands[randi() % cands.size()]
	zb.set_meta("garlic_shifting", true)
	zb.set("row", new_row)
	ZombieSpatialCache.invalidate()
	if zb.has_method("_stop_eating"):
		zb.call("_stop_eating")
	if star_level >= 3:
		_apply_garlic_vuln(zb, false)
	var target_y := GridManager.GRID_START_Y + float(new_row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	var tw := zb.create_tween()
	tw.tween_property(zb, "position:y", target_y, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(zb): zb.set_meta("garlic_shifting", false)
	)
	Sfx.play("garlic_yuck", 0.06, -1.0)
	DuoSynergyService.on_garlic_divert(zb, get_parent())
	return true


func _release_toxic_cloud() -> void:
	if get_parent() != null:
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.62, 0.92, 0.32, 0.75), 115.0, 0.25)
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(position) <= 125.0:
			z.call("take_damage", 45.0, "fume")
			if is_instance_valid(z) and bool(z.get("is_active")) and z.has_method("apply_slow"):
				z.call("apply_slow", 0.30, 2.5, "poison")
