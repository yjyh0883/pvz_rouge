extends RefCounted
class_name BossSignatureLateSkills

## 第 III 幕首领招牌技能（红眼双锤/小鬼抛射/白骨号令/永夜华尔兹）与共用召唤/鼓舞助手


static func execute_act3_skill(skill_id: String, zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> bool:
	match skill_id:
		"crimson_double_slam": _crimson_double_slam(zb, cfg, phase)
		"imp_barrage": _imp_barrage(zb, cfg, phase)
		"bone_banner_rally": _bone_banner_rally(zb, cfg, phase)
		"eclipse_waltz": _eclipse_waltz(zb, cfg, phase)
		_:
			return false
	return true


static func _crimson_double_slam(zb: ZombieBase, cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	Sfx.play("gargantuar_thump", 0.05, 0.0)
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 8.2 + float(phase), 0.30)
		FeedbackFX.spawn_ring_burst(parent, zb.position + Vector2(-24.0, 14.0), Color(1.0, 0.22, 0.18, 0.92), 138.0, 0.34)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -92.0), "红眼双锤!", Color(1.0, 0.28, 0.22), 18)
	var grid := zb._get_grid_manager()
	if grid == null:
		return
	var col_c := clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var base_dmg := (cfg.stomp_damage if cfg != null else 165.0) * (1.0 + float(phase - 1) * 0.25)
	for dr: int in [-1, 0, 1]:
		var r := zb.row + dr
		if r < 0 or r >= GridManager.ROWS:
			continue
		for dc: int in [-1, 0]:
			var c := col_c + dc
			if c < 0 or c >= GridManager.COLS:
				continue
			var tgt := grid.get_bite_target_at(r, c)
			if tgt != null and is_instance_valid(tgt) and bool(tgt.get("is_active")):
				var pd := tgt.get("plant_data") as PlantData
				var heavy := pd != null and pd.plant_id in ["wallnut", "tall_nut", "pumpkin", "spikerock"]
				var dmg := minf(float(tgt.get("max_effective_health")) * 0.55, base_dmg * 1.4) if heavy else base_dmg * 1.15
				tgt.call("take_damage", dmg, zb)


static func _imp_barrage(zb: ZombieBase, _cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	Sfx.play("imp_voice", 0.08, -2.0)
	if parent != null:
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -88.0), "小鬼抛射!", Color(1.0, 0.42, 0.28), 17)
	var count := 2 if phase >= 3 else 1
	var spawned := spawn_minions(zb, ["imp"], count, 0.55, -240.0)
	for imp: ZombieBase in spawned:
		var end_p := imp.position
		var start_p := zb.position + Vector2(-12.0, -56.0)
		imp.position = start_p
		var tw := imp.create_tween()
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(imp):
				imp.position = start_p.lerp(end_p, t) + Vector2(0.0, -sin(t * PI) * 84.0)
		, 0.0, 1.0, 0.52)


static func _bone_banner_rally(zb: ZombieBase, _cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	if parent != null:
		FeedbackFX.spawn_ring_burst(parent, zb.position, Color(0.36, 0.96, 0.98, 0.92), 140.0, 0.36)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -84.0), "白骨号令!", Color(0.45, 0.98, 1.0), 17)
	Sfx.play("dirt_rise", 0.05, -2.0)
	rally_nearby_zombies(zb, 340.0, 1.28 + float(phase - 1) * 0.06, 0.14, 3.4)
	spawn_minions(zb, ["baiguling_skull"], 2 if phase >= 3 else 1, 0.50)


static func _eclipse_waltz(zb: ZombieBase, _cfg: BossSkillConfig, phase: int) -> void:
	var parent := zb.get_parent()
	if parent != null:
		FeedbackFX.shake_node(parent as Node2D, 5.4, 0.24)
		FeedbackFX.spawn_ring_burst(parent, zb.position, Color(0.68, 0.56, 1.0, 0.92), 152.0, 0.36)
		FeedbackFX.spawn_floating_text(parent, zb.position + Vector2(0.0, -84.0), "永夜华尔兹!", Color(0.78, 0.66, 1.0), 17)
	Sfx.play("dancer_summon", 0.04, -2.0)
	rally_nearby_zombies(zb, 300.0, 1.25, 0.06, 2.8)
	spawn_minions(zb, ["backup_dancer", "night_sprinter"], 3 if phase >= 3 else 2, 0.45)


static func rally_nearby_zombies(zb: ZombieBase, radius: float, spd_mult: float, heal_ratio: float, dur: float) -> void:
	var tree := zb.get_tree()
	if tree == null:
		return
	for z_v in ZombieSpatialCache.get_near_rows(tree, zb.row, 1):
		var oz := z_v as ZombieBase
		if oz == null or not is_instance_valid(oz) or not oz.is_active or oz == zb:
			continue
		if oz.position.distance_to(zb.position) > radius:
			continue
		oz.speed_factors.set_factor("boss_rally", spd_mult)
		clear_speed_factor_later(oz, "boss_rally", dur)
		if heal_ratio > 0.0 and oz.zombie_data != null:
			var max_h := oz.zombie_data.max_health * oz.custom_hp_mult
			oz.current_health = minf(max_h, oz.current_health + max_h * heal_ratio)
			oz._update_health_bar()


static func spawn_minions(zb: ZombieBase, ids: Array, count: int, hp_ratio: float, base_dx: float = -72.0) -> Array[ZombieBase]:
	var out: Array[ZombieBase] = []
	var parent := zb.get_parent()
	var tree := zb.get_tree()
	if parent == null or tree == null or ids.is_empty():
		return out
	var dr := tree.root.get_node_or_null("DataRegistry")
	var eb := tree.root.get_node_or_null("EventBus")
	var spawner := tree.get_first_node_in_group("zombie_spawner")
	for i: int in range(count):
		var zid := str(ids[i % ids.size()])
		var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData if dr != null else null
		var ps_path := "res://scenes/zombies/%s.tscn" % zid
		if zd == null or not ResourceLoader.exists(ps_path):
			continue
		var ps := load(ps_path) as PackedScene
		if ps == null:
			continue
		var minion := ps.instantiate() as ZombieBase
		minion.custom_hp_mult = zb.custom_hp_mult * hp_ratio
		minion.custom_speed_mult = zb.custom_speed_mult
		minion.custom_dmg_mult = zb.custom_dmg_mult
		minion.setup(zd)
		var nr := clampi(zb.row + (i - 1) if count >= 2 else zb.row, 0, GridManager.ROWS - 1)
		var nx := clampf(zb.position.x + base_dx - float(i) * 38.0, GridManager.GRID_START_X + 70.0, 1180.0)
		minion.row = nr
		minion.position = Vector2(nx, GridManager.GRID_START_Y + float(nr) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
		parent.add_child(minion)
		if minion.anim_sprite != null and base_dx > -150.0:
			BodyShaderHelper.play_ground_rise(minion, minion.anim_sprite, minion.position.y + 34.0, 0.52)
		if spawner != null and spawner.get("total_spawn_count") != null:
			spawner.set("total_spawn_count", int(spawner.get("total_spawn_count")) + 1)
			spawner.set("spawned_count", int(spawner.get("spawned_count")) + 1)
		if eb != null:
			eb.emit_signal("zombie_spawned", minion)
		out.append(minion)
	return out


static func clear_speed_factor_later(zb: ZombieBase, key: String, dur: float) -> void:
	if zb.get_tree() == null:
		return
	var tw := zb.create_tween()
	tw.tween_interval(dur)
	tw.tween_callback(func() -> void:
		if is_instance_valid(zb):
			zb.speed_factors.clear_factor(key)
	)
