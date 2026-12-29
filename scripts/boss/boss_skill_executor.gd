extends RefCounted
class_name BossSkillExecutor

## Boss 三大核心技能执行器（召唤小队 / 震荡践踏 / 元素飞弹+保护伞联动）

const FINAL_WAVE_COMBO_LOCK_MS := 4000
const DEFAULT_ROTATION: Array[String] = ["summon_squad", "shockwave_stomp", "elemental_barrage"]


static func is_skill_blocked_by_final_wave_guard(next_skill: String, last_skill: String, elapsed_ms: int, in_final_two_waves: bool) -> bool:
	if not in_final_two_waves or last_skill == "" or elapsed_ms >= FINAL_WAVE_COMBO_LOCK_MS:
		return false
	var next_repo := BossSignatureSkills.is_reposition_class(next_skill)
	var last_repo := BossSignatureSkills.is_reposition_class(last_skill)
	var next_sum := BossSignatureSkills.is_summon_class(next_skill)
	var last_sum := BossSignatureSkills.is_summon_class(last_skill)
	return (next_sum and last_repo) or (next_repo and last_sum)


static func pick_next_skill(cursor: int, cfg: BossSkillConfig = null) -> String:
	var pool: Array[String] = cfg.skill_rotation if (cfg != null and not cfg.skill_rotation.is_empty()) else DEFAULT_ROTATION
	return pool[cursor % pool.size()]


static func execute_skill(ctrl: Node, skill_id: String, zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> void:
	if zb == null or not is_instance_valid(zb) or not zb.is_active:
		return
	if ZombieBoneLord.is_lord(zb) or ZombieRedEyeTyrant.is_tyrant(zb) or ZombossBattleController.is_zomboss(zb): return # Bespoke Boss owns its own combat loop.
	ZombieQueenVisuals.impact(zb, skill_id)
	if BoneMarshalBattle.is_marshal(zb):
		var sid := BoneMarshalBattle.normalize_skill(zb, skill_id)
		ZombieMarshalVisuals.impact(zb, sid)
		BoneMarshalBattle.ensure(zb).execute(sid, phase)
		return
	if BossSignatureSkills.execute_signature_skill(ctrl, skill_id, zb, cfg, phase):
		return
	match skill_id:
		"summon_squad":
			_skill_summon_squad(zb, cfg, phase)
		"shockwave_stomp":
			_skill_shockwave_stomp(zb, cfg, phase)
		_:
			_skill_elemental_barrage(ctrl, zb, cfg, phase)


static func _skill_summon_squad(zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	if parent == null:
		return
	var ids := cfg.summon_zombie_ids if (cfg != null and not cfg.summon_zombie_ids.is_empty()) else ["imp", "cone"]
	var count := 3 if (phase >= 3 or BossPatrolHelper.is_strong_push(zb)) else 2
	var live_sum := BossPatrolHelper.count_owned_summons(zb)
	count = mini(count, maxi(0, BossPatrolHelper.MAX_SUMMONS_PER_BOSS - live_sum))
	if count <= 0:
		return
	var spawner := zb.get_tree().get_first_node_in_group("zombie_spawner")
	var sp_hp_cap: float = float(spawner.get("hp_mult")) * 0.85 if (spawner != null and spawner.get("hp_mult") != null) else (zb.custom_hp_mult * 0.45)
	var spawned := 0
	var spawned_pos: Array[Vector2] = []
	var keep_authored := ZombieQueenVisuals.is_queen(zb) or (cfg != null and cfg.profile_id.begins_with("spider_queen"))
	for i: int in range(count):
		var raw_id := str(ids[i % ids.size()])
		var zid := raw_id if keep_authored else ZombieNaturalPool.resolve_id(raw_id)
		var zd := DataRegistry.get_zombie(zid)
		var ps_path := "res://scenes/zombies/%s.tscn" % zid
		if zd == null or not ResourceLoader.exists(ps_path):
			continue
		var ps := load(ps_path) as PackedScene
		if ps == null:
			continue
		var minion := ps.instantiate() as ZombieBase
		minion.custom_hp_mult = minf(zb.custom_hp_mult * 0.45, sp_hp_cap)
		minion.custom_speed_mult = zb.custom_speed_mult
		minion.custom_dmg_mult = zb.custom_dmg_mult
		minion.set_meta("boss_summon_owner", zb.get_instance_id())
		minion.set_meta("boss_summon_no_farm", true)
		minion.setup(zd)
		var nr := clampi(zb.row + (i - 1), 0, GridManager.ROWS - 1)
		var nx := clampf(zb.position.x - 70.0 - float(i) * 42.0, 420.0, 1180.0)
		minion.row = nr
		minion.position = Vector2(nx, GridManager.GRID_START_Y + float(nr) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
		parent.add_child(minion)
		if minion.anim_sprite != null:
			BodyShaderHelper.play_ground_rise(minion, minion.anim_sprite, minion.position.y + 34.0, 0.55)
		if spawner != null and spawner.get("total_spawn_count") != null:
			spawner.set("total_spawn_count", int(spawner.get("total_spawn_count")) + 1)
			spawner.set("spawned_count", int(spawner.get("spawned_count")) + 1)
		EventBus.zombie_spawned.emit(minion)
		spawned_pos.append(minion.position)
		spawned += 1
	if spawned > 0:
		BossFxChoreographer.on_boss_summon(zb, spawned_pos, cfg)
		Sfx.play("dirt_rise", 0.05, -2.0)


static func _skill_shockwave_stomp(zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	var grid := zb._get_grid_manager()
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 7.0 + float(phase), 0.26)
		FeedbackFX.spawn_ring_burst(parent, zb.position, Color(1.0, 0.46, 0.22, 0.90), 125.0, 0.34)
	Sfx.play("zomboni_crush", 0.05, -1.0)
	if grid == null:
		return
	var col_center := clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var dmg := (cfg.stomp_damage if cfg != null else 120.0) * (1.0 + float(phase - 1) * 0.25)
	for dr: int in [-1, 0, 1]:
		var r := zb.row + dr
		if r < 0 or r >= GridManager.ROWS:
			continue
		for dc: int in [-2, -1, 0]:
			var c := col_center + dc
			if c < 0 or c >= GridManager.COLS:
				continue
			var target := grid.get_bite_target_at(r, c)
			if target != null and is_instance_valid(target) and bool(target.get("is_active")):
				zb.set_meta("_is_ranged_attack", true); target.call("take_damage", dmg, zb)
				if is_instance_valid(zb): zb.remove_meta("_is_ranged_attack")
				BossCinematicDirector.on_plant_hit(zb, target as Node2D, not is_instance_valid(target) or not bool(target.get("is_active")), Color(1.0, 0.48, 0.22))


static func _skill_elemental_barrage(_ctrl: Node, zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	var grid := zb._get_grid_manager()
	var mode := cfg.element_mode if cfg != null else "fire"
	var col := Color(0.45, 0.88, 1.0) if mode == "ice" else (Color(0.75, 0.52, 1.0) if mode == "grave" else Color(1.0, 0.48, 0.18))
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 5.2, 0.20)
	Sfx.play("boss_boulder", 0.05, -2.0)
	if grid == null:
		return
	var occupied := grid.get_occupied_cells()
	if occupied.is_empty():
		return
	var picks := mini(2 if phase >= 3 else 1, occupied.size())
	var target_cells: Array[Vector2i] = []
	for tc_v in (zb.trait_state.get("_boss_telegraph_cells", []) as Array):
		var tc := tc_v as Vector2i
		var c_chk := grid.get_cell(tc.y, tc.x)
		if c_chk != null and c_chk.is_occupied and is_instance_valid(c_chk.current_plant):
			target_cells.append(tc)
	if target_cells.size() < picks:
		occupied.shuffle()
		for oc_v in occupied:
			if target_cells.size() >= picks: break
			var gp := (oc_v as Cell).grid_pos
			if not (gp in target_cells): target_cells.append(gp)
	for gpos: Vector2i in target_cells:
		var wpos := grid.grid_to_world(gpos.y, gpos.x)
		var umbrella := _find_nearby_umbrella(grid, gpos)
		if umbrella != null:
			umbrella.call("on_hail_intercepted", wpos)
			BossCinematicDirector.on_counter_parry(parent, wpos, gpos, "伞盾反弹!")
			continue
		var target := grid.get_bite_target_at(gpos.y, gpos.x)
		if target != null and is_instance_valid(target) and bool(target.get("is_active")):
			zb.set_meta("_is_ranged_attack", true); target.call("take_damage", 95.0 + float(phase - 1) * 35.0, zb)
			if is_instance_valid(zb): zb.remove_meta("_is_ranged_attack")
			BossCinematicDirector.on_plant_hit(zb, target as Node2D, not is_instance_valid(target) or not bool(target.get("is_active")), col)
		if parent != null:
			BossFxChoreographer.on_barrage_strike(zb, wpos, col)
			FeedbackFX.spawn_ring_burst(parent, wpos, col, 64.0, 0.28)
			if mode == "grave" and ZombieQueenVisuals.is_queen(zb): ZombieQueenVisuals.spawn_grave_visual(parent, wpos, col)


static func _find_nearby_umbrella(grid: GridManager, gpos: Vector2i) -> Node:
	for dr: int in range(-1, 2):
		for dc: int in range(-1, 2):
			var c := grid.get_cell(gpos.y + dr, gpos.x + dc)
			if c != null and c.is_occupied and is_instance_valid(c.current_plant):
				var pd := c.current_plant.get("plant_data") as PlantData
				if pd != null and pd.plant_id == "umbrella_leaf" and bool(c.current_plant.get("is_active")):
					return c.current_plant
	return null
