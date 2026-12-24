extends RefCounted
class_name BossSignatureSkills

## 9 位专属首领差异化强化与招牌技能执行器（零 Autoload 静态引用，兼容无头单测）

const SUMMON_CLASS_SKILLS: Array[String] = ["summon_squad", "spotlight_encore", "imp_barrage", "eclipse_waltz"]
const REPOSITION_CLASS_SKILLS: Array[String] = ["shockwave_stomp", "elemental_barrage", "blitz_charge", "siege_volley", "disco_flash", "glacial_trail", "silk_bind_matrix", "music_box_pulse", "crimson_double_slam", "bone_shatter"]


static func is_summon_class(skill_id: String) -> bool:
	return skill_id in SUMMON_CLASS_SKILLS


static func is_reposition_class(skill_id: String) -> bool:
	return skill_id in REPOSITION_CLASS_SKILLS


static func apply_boss_body_upgrade(zb: ZombieBase, cfg: BossSkillConfig) -> void:
	if zb == null or cfg == null:
		return
	match cfg.crown_style:
		"iron_red_eye":
			zb.set_meta("red_eye_boss", true)
			zb.speed_factors.set_factor("red_eye_boss", 1.15)
			zb.tint_comp.set_factor("boss_red_eye", Color(1.16, 0.88, 0.84, 1.0), zb.anim_sprite)
		"jester_bell":
			zb.set_meta("jester_boss", true)
			zb.trait_state["jack_disarmed"] = true
			zb.trait_state["opening"] = false
		"bone_horn":
			zb.set_meta("bone_marshal_boss", true)


static func execute_signature_skill(_ctrl: Node, skill_id: String, zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> bool:
	if zb == null or not is_instance_valid(zb) or not zb.is_active:
		return true
	match skill_id:
		"blitz_charge": _blitz_charge(zb, cfg, phase)
		"siege_volley": _siege_volley(zb, cfg, phase)
		"spotlight_encore": _spotlight_encore(zb, cfg, phase)
		"disco_flash": _disco_flash(zb, cfg, phase)
		"glacial_trail": _glacial_trail(zb, cfg, phase)
		"silk_bind_matrix": _silk_bind_matrix(zb, cfg, phase)
		"music_box_pulse": _music_box_pulse(zb, cfg, phase)
		_:
			return BossSignatureLateSkills.execute_act3_skill(skill_id, zb, cfg, phase)
	return true


static func _blitz_charge(zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	var from_pos := zb.position
	var dash_dx := 78.0 + float(phase - 1) * 14.0
	zb.position.x = maxf(260.0, zb.position.x - dash_dx)
	BossFxChoreographer.on_step_dash(zb, from_pos, zb.position, Color(1.0, 0.34, 0.22))
	zb.speed_factors.set_factor("boss_blitz", 1.35)
	BossSignatureLateSkills.clear_speed_factor_later(zb, "boss_blitz", 1.4)
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 5.5 + float(phase), 0.22)
		FeedbackFX.spawn_ring_burst(parent, zb.position, Color(1.0, 0.34, 0.24, 0.90), 96.0, 0.28)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -82.0), "狂锋冲锋!", Color(1.0, 0.38, 0.26), 17)
	Sfx.play("zomboni_crush", 0.08, -2.0)
	var grid := zb._get_grid_manager()
	if grid == null:
		return
	var hit := _find_nearest_row_plant(zb, grid, 125.0)
	if hit != null:
		var dmg := (cfg.stomp_damage if cfg != null else 115.0) * (1.0 + float(phase - 1) * 0.20)
		hit.call("take_damage", dmg, zb)
		BossCinematicDirector.on_plant_hit(zb, hit, not is_instance_valid(hit) or not bool(hit.get("is_active")), Color(1.0, 0.34, 0.22))


static func _siege_volley(zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	var col := cfg.accent_color if cfg != null else Color(1.0, 0.62, 0.18)
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 4.8, 0.20)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -84.0), "炎篮齐射!", col, 17)
	Sfx.play("gargantuar_thump", 0.08, -3.0)
	var grid := zb._get_grid_manager()
	if grid == null:
		return
	var occupied := grid.get_occupied_cells()
	if occupied.is_empty():
		return
	occupied.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ca := a as Cell
		var cb := b as Cell
		if ca == null or cb == null:
			return false
		return ca.grid_pos.x < cb.grid_pos.x
	)
	var count := mini(3 if phase >= 3 else 2, occupied.size())
	var tele_cells: Array = zb.trait_state.get("_boss_telegraph_cells", []) as Array
	var pick_cells: Array[Cell] = []
	for tc_v in tele_cells:
		var tc := tc_v as Vector2i
		var cc := grid.get_cell(tc.y, tc.x)
		if cc != null and cc.is_occupied: pick_cells.append(cc)
	for oc_v in occupied:
		if pick_cells.size() >= count: break
		if not (oc_v in pick_cells): pick_cells.append(oc_v as Cell)
	var dmg := (80.0 + float(phase - 1) * 28.0) * zb.custom_dmg_mult
	for i: int in range(mini(count, pick_cells.size())):
		var cell := pick_cells[i]
		if cell == null:
			continue
		var target := grid.get_bite_target_at(cell.grid_pos.y, cell.grid_pos.x)
		if target == null or not is_instance_valid(target) or not bool(target.get("is_active")):
			continue
		var flip_sign := -1.0 if (zb.anim_sprite != null and zb.anim_sprite.flip_h) else 1.0
		var launch_off := Vector2(77.0 * flip_sign, -68.0) * zb.scale
		var ball := ZombieBasketball.new()
		ball.setup(zb.position + launch_off, (target as Node2D).position, cell.grid_pos, dmg)
		if parent != null:
			parent.add_child(ball)


static func _spotlight_encore(zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	var dancer_id := "disco_backup_dancer" if (zb.zombie_data != null and zb.zombie_data.zombie_id == "disco_dancing") else "backup_dancer"
	if parent != null:
		FeedbackFX.spawn_ring_burst(parent, zb.position, cfg.accent_color if cfg != null else Color(0.95, 0.42, 1.0), 120.0, 0.36)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -84.0), "聚光安可!", Color(0.98, 0.56, 1.0), 17)
	Sfx.play("dancer_summon", 0.05, -2.0)
	BossSignatureLateSkills.rally_nearby_zombies(zb, 280.0, 1.24, 0.08, 3.0)
	var n := 3 if phase >= 3 else 2
	BossSignatureLateSkills.spawn_minions(zb, [dancer_id], n, 0.42)


static func _disco_flash(zb: ZombieBase, _cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 4.2, 0.18)
		FeedbackFX.spawn_ring_burst(parent, zb.position, Color(0.98, 0.52, 1.0, 0.90), 148.0, 0.34)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -82.0), "炫彩闪耀!", Color(1.0, 0.72, 0.96), 16)
	var grid := zb._get_grid_manager()
	if grid == null:
		return
	var delay_s := (1.1 + float(phase - 1) * 0.25) * DlcItemEffects.get_delay_resist_mult()
	for p_v in grid.get_all_plants():
		var p := p_v as Node2D
		if p != null and is_instance_valid(p) and bool(p.get("is_active")) and p.position.distance_to(zb.position) <= 210.0:
			p.set("attack_timer", float(p.get("attack_timer")) + delay_s)
			if p.has_method("take_damage"):
				p.call("take_damage", 32.0 + float(phase - 1) * 14.0, zb)


static func _glacial_trail(zb: ZombieBase, _cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 5.2, 0.22)
		FeedbackFX.spawn_ring_burst(parent, zb.position, Color(0.42, 0.88, 1.0, 0.92), 118.0, 0.32)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -84.0), "极寒冰道!", Color(0.55, 0.94, 1.0), 17)
	Sfx.play("zomboni_engine", 0.04, -2.0)
	var grid := zb._get_grid_manager()
	if grid == null:
		return
	var cur_col := clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var reach := 3 if phase >= 3 else 2
	for dc: int in range(reach):
		var c := clampi(cur_col - dc, 2, GridManager.COLS - 1)
		var cell := grid.get_cell(zb.row, c)
		if cell != null and not cell.is_occupied and cell.terrain_type == TerrainRule.TerrainType.GRASS:
			cell.set_terrain_type(TerrainRule.TerrainType.ICE)
		var tgt := grid.get_bite_target_at(zb.row, c)
		if tgt != null and is_instance_valid(tgt) and bool(tgt.get("is_active")):
			tgt.call("take_damage", 60.0 + float(phase - 1) * 20.0, zb)
			BossCinematicDirector.on_plant_hit(zb, tgt as Node2D, not is_instance_valid(tgt) or not bool(tgt.get("is_active")), Color(0.42, 0.88, 1.0))


static func _silk_bind_matrix(zb: ZombieBase, _cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	if parent != null:
		FeedbackFX.spawn_ring_burst(parent, zb.position, Color(0.76, 0.36, 0.96, 0.90), 115.0, 0.34)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -84.0), "千丝缚阵!", Color(0.88, 0.60, 1.0), 17)
	var grid := zb._get_grid_manager()
	if grid == null:
		return
	var plants: Array = grid.get_all_plants()
	if plants.is_empty():
		return
	plants.shuffle()
	var picks := mini(3 if phase >= 3 else 2, plants.size())
	var picked: Array[Node2D] = []
	for tc_v in (zb.trait_state.get("_boss_telegraph_cells", []) as Array):
		var tc := tc_v as Vector2i
		var tp := grid.get_bite_target_at(tc.y, tc.x) as Node2D
		if tp != null and is_instance_valid(tp) and bool(tp.get("is_active")) and not (tp in picked):
			picked.append(tp)
	for pv in plants:
		if picked.size() >= picks: break
		if pv is Node2D and not (pv in picked): picked.append(pv as Node2D)
	var delay_s := 1.65 * DlcItemEffects.get_delay_resist_mult()
	for p: Node2D in picked:
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		p.set("attack_timer", float(p.get("attack_timer")) + delay_s)
		if p.has_method("take_damage"):
			p.call("take_damage", 42.0 + float(phase - 1) * 16.0, zb)
			BossCinematicDirector.on_plant_hit(zb, p, not is_instance_valid(p) or not bool(p.get("is_active")), Color(0.82, 0.44, 1.0))
		if ZombieQueenVisuals.is_queen(zb) and is_instance_valid(p): ZombieAttackFX.spawn_silk_shot(zb, p, true)
		if is_instance_valid(p): BossFxChoreographer.on_queen_silk_bind(zb, p)
		if parent != null:
			FeedbackFX.spawn_ring_burst(parent, p.position + Vector2(0.0, -10.0), Color(0.82, 0.56, 1.0, 0.88), 54.0, 0.30)


static func _music_box_pulse(zb: ZombieBase, _cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	Sfx.play("jack_open", 0.05, -2.0)
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 6.2 + float(phase) * 0.6, 0.24)
		FeedbackFX.spawn_ring_burst(parent, zb.position, Color(1.0, 0.36, 0.56, 0.92), 165.0, 0.34)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -84.0), "魔音震爆!", Color(1.0, 0.48, 0.68), 17)
	zb.speed_factors.set_factor("boss_jester", 1.24)
	BossSignatureLateSkills.clear_speed_factor_later(zb, "boss_jester", 1.6)
	var grid := zb._get_grid_manager()
	if grid == null:
		return
	var dmg := 85.0 + float(phase - 1) * 30.0
	for p_v in grid.get_all_plants():
		var p := p_v as Node2D
		if p != null and is_instance_valid(p) and bool(p.get("is_active")) and p.position.distance_to(zb.position) <= 170.0:
			p.call("take_damage", dmg, zb)
			BossCinematicDirector.on_plant_hit(zb, p, not is_instance_valid(p) or not bool(p.get("is_active")), Color(1.0, 0.36, 0.56))


static func _find_nearest_row_plant(zb: ZombieBase, grid: GridManager, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_dx := max_dist
	for p_v in grid.get_plants_in_row(zb.row):
		var p := p_v as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var d := absf(p.position.x - zb.position.x)
		if d < best_dx:
			best_dx = d; best = p
	return best
