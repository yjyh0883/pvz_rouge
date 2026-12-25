extends RefCounted
class_name ZombiePansidongTraits

## 盘丝洞 9 怪特色机制（蛛丝怕火 + 蛛母裹茧铺网 + 背卵火烤防孵/破茧双孵 + 空降盗贼 + 纺锤捕弹帘 + 盾卫反震 + 灯巫护体 + 小鬼换道）

const WALL_PLANT_IDS: Array[String] = ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "explode_o_nut"]

static func get_damage_mult(zb: ZombieBase) -> float:
	return 0.75 if (zb != null and float(zb.trait_state.get("lantern_buff_t", 0.0)) > 0.0) else 1.0

static func modify_incoming_damage(zb: ZombieBase, amount: float, damage_type: String) -> Variant:
	if zb == null or zb.zombie_data == null or zb.current_armor_health <= 0.0: return null
	var tr: String = zb.zombie_data.trait_id
	if tr == "guard_shield":
		if damage_type in ["trap", "burn", "fume", "lob"]: return {"armor_dmg": 0.0, "hp_dmg": amount}
		var gh: int = int(zb.trait_state.get("guard_hits", 0)) + 1
		zb.trait_state["guard_hits"] = gh
		if gh % 5 == 0: _guard_silk_counter(zb)
		return {"armor_dmg": amount * 0.8, "hp_dmg": 0.0}
	if tr == "cocoon_burst":
		if damage_type == "burn":
			zb.trait_state["cocoon_roasted"] = true
			return {"armor_dmg": amount * 1.5, "hp_dmg": 0.0}
		var max_a: float = zb.zombie_data.armor_health * zb.custom_hp_mult
		var rem_a: float = zb.current_armor_health - amount
		if max_a > 0.0 and rem_a > 0.0 and rem_a <= max_a * 0.5 and not bool(zb.trait_state.get("cocoon_half_spawned", false)):
			zb.trait_state["cocoon_half_spawned"] = true
			_spawn_minion_row(zb, "pansidong_spiderling", 0.55, 1.05, -36.0, zb.row)
			if zb.get_parent() != null and not zb.is_hidden_in_fog():
				FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -16), Color(0.92, 0.82, 0.52, 0.84), 46.0, 0.28)
		return {"armor_dmg": amount, "hp_dmg": 0.0}
	return null

static func _guard_silk_counter(zb: ZombieBase) -> void:
	var tgt: Node2D = ZombieDlcTraits.find_plant_ahead(zb, 320.0, 8.0)
	if tgt == null: return
	if tgt.has_method("take_damage"): tgt.call("take_damage", 20.0 * zb.custom_dmg_mult, zb)
	if is_instance_valid(tgt) and bool(tgt.get("is_active")): tgt.set("attack_timer", float(tgt.get("attack_timer")) + 0.6)
	ZombieAttackFX.spawn_silk_shot(zb, tgt, false)

static func adjust_slow_amount(zb: ZombieBase, amount: float) -> Variant:
	if zb == null or zb.zombie_data == null: return null
	if float(zb.trait_state.get("lantern_buff_t", 0.0)) > 0.0: return 0.0
	var tr: String = zb.zombie_data.trait_id
	if tr in ["silk_stride", "queen_web"]: return amount * 0.5
	if tr == "spider_dart": return amount * 0.65
	return null

static func on_spawn(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null: return
	match zb.zombie_data.trait_id:
		"queen_web": zb.trait_state["queen_web_cd"] = 3.0
		"silk_spit": zb.trait_state["spinner_cd"] = 2.0
		"lantern_hex": zb.trait_state["shaman_cd"] = 3.0; zb.trait_state["shaman_wisps"] = 0
		"rappler_swing": ZombiePansidongRappler.on_spawn(zb)

static func on_before_bite(_zb: ZombieBase, _plant: Node) -> Variant: return null

static func on_blover_gust(zb: ZombieBase) -> bool:
	return ZombiePansidongRappler.on_blover_gust(zb) if (zb != null and zb.zombie_data != null and zb.zombie_data.trait_id == "rappler_swing") else false

static func on_damaged(zb: ZombieBase, _hp_dmg: float, damage_type: String) -> void:
	if zb == null or zb.zombie_data == null: return
	if damage_type == "burn":
		if zb.get_tree() != null: ZombiePansidongFx.burn_around(zb.get_tree(), zb.position, 130.0)
		if zb.zombie_data.trait_id == "rappler_swing": ZombiePansidongRappler.on_burn_hit(zb)
	if zb.zombie_data.trait_id == "queen_web" and not bool(zb.trait_state.get("queen_half_eggs", false)):
		var max_hp: float = zb.zombie_data.max_health * zb.custom_hp_mult
		if zb.current_health > 0.0 and zb.current_health <= max_hp * 0.5 and zb.get_parent() != null:
			zb.trait_state["queen_half_eggs"] = true
			var grid: GridManager = zb._get_grid_manager()
			for dr in [-1, 1]:
				var nr: int = zb.row + dr
				if nr < 0 or nr >= GridManager.ROWS: continue
				var ey: float = grid.grid_to_world(nr, 4).y if grid != null else zb.position.y + float(dr) * 90.0
				ZombiePansidongFx.spawn_egg(zb.get_parent(), Vector2(clampf(zb.position.x - 40.0, 200.0, 1100.0), ey), nr, 1, 2.5, zb.custom_hp_mult, zb.custom_speed_mult, zb.custom_dmg_mult)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -64), "产卵!", Color(0.92, 0.64, 1.0), 16)

static func process_state(zb: ZombieBase, delta: float) -> Variant:
	if zb == null or zb.zombie_data == null or not zb.is_active: return null
	var bt: float = float(zb.trait_state.get("lantern_buff_t", 0.0))
	if bt > 0.0:
		bt = maxf(0.0, bt - delta); zb.trait_state["lantern_buff_t"] = bt
		if bt <= 0.0: zb.tint_comp.clear_factor("lantern_buff", zb.anim_sprite)
	if zb.zombie_data.zombie_id.begins_with("pansidong_") and zb.get_tree() != null:
		var on_web: bool = ZombiePansidongFx.is_pos_on_web(zb.get_tree(), zb.global_position)
		if bool(zb.trait_state.get("on_web_boost", false)) != on_web:
			zb.trait_state["on_web_boost"] = on_web
			zb.speed_factors.set_factor("web_boost", 1.30 if on_web else 1.0); zb._sync_anim_speed()
	match zb.zombie_data.trait_id:
		"queen_web": return _process_queen_web(zb, delta)
		"silk_spit": return _process_silk_spit(zb, delta)
		"lantern_hex": return _process_lantern_hex(zb, delta)
		"rappler_swing": return ZombiePansidongRappler.process_state(zb, delta)
		"spider_dart": return _process_spider_dart(zb, delta)
	return null

static func _process_spider_dart(zb: ZombieBase, delta: float) -> bool:
	if bool(zb.trait_state.get("lane_swapped", false)) or not zb.is_eating or zb.current_target == null or not is_instance_valid(zb.current_target):
		zb.trait_state["wall_bite_t"] = 0.0; return false
	var pd: PlantData = zb.current_target.get("plant_data") as PlantData
	if pd == null or not (pd.plant_id in WALL_PLANT_IDS):
		zb.trait_state["wall_bite_t"] = 0.0; return false
	var wt: float = float(zb.trait_state.get("wall_bite_t", 0.0)) + delta
	zb.trait_state["wall_bite_t"] = wt
	if wt < 1.2: return false
	var cands: Array[int] = []
	for dr in [-1, 1]:
		if zb.row + dr >= 0 and zb.row + dr < GridManager.ROWS: cands.append(zb.row + dr)
	if cands.is_empty(): return false
	var grid: GridManager = zb._get_grid_manager()
	var new_row: int = cands[randi() % cands.size()]
	var new_y: float = grid.grid_to_world(new_row, 4).y if grid != null else (zb.position.y + float(new_row - zb.row) * 90.0)
	zb.trait_state["lane_swapped"] = true; zb._stop_eating(); zb.row = new_row; ZombieSpatialCache.invalidate()
	if not zb.is_inside_tree() or DisplayServer.get_name() == "headless": zb.position.y = new_y
	else: zb.create_tween().tween_property(zb, "position:y", new_y, 0.35)
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.76, 0.48, 0.98, 0.80), 34.0, 0.24)
	return false

static func _process_queen_web(zb: ZombieBase, delta: float) -> bool:
	if zb.is_eating or zb.position.x > 1220.0: return false
	var cd: float = float(zb.trait_state.get("queen_web_cd", 3.0)) - delta
	zb.trait_state["queen_web_cd"] = cd
	if cd > 0.0: return false
	var grid: GridManager = zb._get_grid_manager()
	if grid == null: return false
	var targets: Array[Node2D] = []
	for pv in grid.get_plants_in_row(zb.row):
		var p: Node2D = pv as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		var pd: PlantData = p.get("plant_data") as PlantData
		if pd != null and pd.plant_type == "trap": continue
		var dx: float = zb.position.x - p.position.x
		if dx >= 8.0 and dx <= 260.0:
			targets.append(p)
			if targets.size() >= 2: break
	if targets.is_empty(): zb.trait_state["queen_web_cd"] = 0.8; return false
	zb.trait_state["queen_web_cd"] = 6.5 * BiomeEnvCombatHooks.get_pansidong_spawn_cd_mult(zb)
	if not bool(zb.trait_state.get("queen_fsm_cast", false)): ZombieQueenVisuals.impact(zb, "silk_bind_matrix")
	for t in targets:
		t.set("attack_timer", float(t.get("attack_timer")) + 1.6)
		ZombiePansidongFx.wrap_plant(t, 4.5)
		var gp: Vector2i = t.get("grid_pos") as Vector2i
		ZombiePansidongFx.apply_web_tile(grid.get_cell(gp.y, gp.x), 10.0)
		ZombieAttackFX.spawn_silk_shot(zb, t, true)
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_floating_text(zb.get_parent(), targets[0].position + Vector2(0, -48), "千丝缚阵!", Color(0.88, 0.62, 1.0), 15)
	return false

static func _process_silk_spit(zb: ZombieBase, delta: float) -> bool:
	if zb.is_eating or zb.position.x > 1220.0: return false
	var cd: float = float(zb.trait_state.get("spinner_cd", 2.0)) - delta
	zb.trait_state["spinner_cd"] = cd
	if cd > 0.0: return false
	var target: Node2D = ZombieDlcTraits.find_plant_ahead(zb, 260.0, 8.0)
	if target == null: zb.trait_state["spinner_cd"] = 0.8; return false
	zb.trait_state["spinner_cd"] = 5.5
	if target.has_method("take_damage"): target.call("take_damage", 35.0 * zb.custom_dmg_mult, zb)
	if is_instance_valid(target) and bool(target.get("is_active")): target.set("attack_timer", float(target.get("attack_timer")) + 1.2)
	ZombieAttackFX.spawn_silk_shot(zb, target, false)
	if zb.get_parent() != null: ZombiePansidongFx.spawn_curtain(zb.get_parent(), zb.position + Vector2(-72.0, 0.0), zb.row, 3)
	return false

static func _process_lantern_hex(zb: ZombieBase, delta: float) -> bool:
	if zb.is_eating or zb.position.x > 1220.0: return false
	var cd: float = float(zb.trait_state.get("shaman_cd", 3.0)) - delta
	zb.trait_state["shaman_cd"] = cd
	if cd > 0.0: return false
	var tree: SceneTree = zb.get_tree()
	if tree == null: return false
	var healed_allies: Array[Node2D] = []
	for z_v in ZombieSpatialCache.get_near_rows(tree, zb.row, 1):
		var oz: ZombieBase = z_v as ZombieBase
		if oz == null or not is_instance_valid(oz) or not oz.is_active or oz == zb or oz.zombie_data == null or absf(oz.position.x - zb.position.x) > 240.0: continue
		var max_hp: float = oz.zombie_data.max_health * oz.custom_hp_mult
		var max_arm: float = oz.zombie_data.armor_health * oz.custom_hp_mult
		var did: bool = false
		if oz.current_health < max_hp: oz.current_health = minf(max_hp, oz.current_health + maxf(80.0, (max_hp - oz.current_health) * 0.15)); did = true
		if oz.current_armor_health > 0.0 and oz.current_armor_health < max_arm: oz.current_armor_health = minf(max_arm, oz.current_armor_health + maxf(80.0, (max_arm - oz.current_armor_health) * 0.15)); did = true
		if did:
			oz.trait_state["lantern_buff_t"] = 2.5
			oz.tint_comp.set_factor("lantern_buff", Color(1.16, 1.04, 0.72), oz.anim_sprite)
			oz._update_health_bar(); healed_allies.append(oz)
			if healed_allies.size() >= 2: break
	var wisps: int = int(zb.trait_state.get("shaman_wisps", 0))
	var wisp_node: Node2D = null
	if healed_allies.is_empty() and not ZombieShamanLantern.has_active_for(tree, zb):
		wisp_node = ZombieShamanLantern.spawn_wisp(zb)
		if wisp_node != null: zb.trait_state["shaman_wisps"] = wisps + 1
	if healed_allies.is_empty() and wisp_node == null: zb.trait_state["shaman_cd"] = 1.5; return false
	zb.trait_state["shaman_cd"] = 5.5
	ZombieAttackFX.spawn_shaman_cast(zb, healed_allies, wisp_node)
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -60), "引魂幽灯!" if wisp_node != null else "幽灯护体!", Color(1.0, 0.78, 0.36), 15)
	return false

static func on_armor_broken(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null: return
	var tr: String = zb.zombie_data.trait_id
	if tr == "web_hat":
		var wt: Node2D = ZombieDlcTraits.find_plant_ahead(zb, 145.0, 0.0)
		var grid: GridManager = zb._get_grid_manager()
		if wt != null:
			wt.set("attack_timer", float(wt.get("attack_timer")) + 1.2)
			if grid != null:
				var gp: Vector2i = wt.get("grid_pos") as Vector2i
				ZombiePansidongFx.apply_web_tile(grid.get_cell(gp.y, gp.x), 5.0)
		elif grid != null:
			ZombiePansidongFx.apply_web_tile(grid.get_cell(zb.row, clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)), 5.0)
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), (wt.position if wt != null else zb.position) + Vector2(0, -14), Color(0.74, 0.48, 0.94, 0.86), 52.0, 0.3)
	elif tr == "cocoon_burst":
		if zb._last_damage_type == "burn" or bool(zb.trait_state.get("cocoon_roasted", false)):
			if zb.get_parent() != null and not zb.is_hidden_in_fog():
				FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -16), Color(1.0, 0.46, 0.16, 0.92), 68.0, 0.34)
				FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -58), "焚巢!", Color(1.0, 0.56, 0.20), 16)
			return
		var cgrid: GridManager = zb._get_grid_manager()
		if cgrid != null:
			for p_v in cgrid.get_plants_in_row(zb.row):
				var p: Node2D = p_v as Node2D
				if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
				var pd: PlantData = p.get("plant_data") as PlantData
				if pd != null and pd.plant_type == "trap": continue
				if zb.position.x - p.position.x > 0.0 and zb.position.x - p.position.x <= 130.0: p.set("attack_timer", float(p.get("attack_timer")) + 0.8)
		_spawn_minion_row(zb, "pansidong_spiderling", 0.55, 1.05, -42.0, zb.row)
		_spawn_minion_row(zb, "pansidong_spiderling", 0.55, 1.05, -24.0, zb.row - 1 if zb.row > 0 else mini(GridManager.ROWS - 1, zb.row + 1))
		zb.speed_factors.set_factor("cocoon_light", 1.45); zb._sync_anim_speed()
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -16), Color(0.92, 0.82, 0.5, 0.88), 64.0, 0.34)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -58), "破茧涌出!", Color(1.0, 0.88, 0.56), 16)

static func on_death(zb: ZombieBase, _grid: GridManager) -> void:
	if zb == null or zb.zombie_data == null: return
	var tr: String = zb.zombie_data.trait_id
	if tr == "rappler_swing": ZombiePansidongRappler.on_death(zb)
	elif tr == "cocoon_burst" and not zb.armor_broken and zb._last_damage_type != "burn" and not bool(zb.trait_state.get("cocoon_roasted", false)) and zb.get_parent() != null:
		ZombiePansidongFx.spawn_egg(zb.get_parent(), zb.position, zb.row, 2, 2.5, zb.custom_hp_mult, zb.custom_speed_mult, zb.custom_dmg_mult)
	elif tr == "lantern_hex" and zb.get_tree() != null:
		ZombieShamanLantern.extinguish_for(zb)
		for zv in ZombieSpatialCache.get_near_rows(zb.get_tree(), zb.row, 1):
			var oz: ZombieBase = zv as ZombieBase
			if oz != null and is_instance_valid(oz) and oz != zb and oz.position.distance_to(zb.position) <= 240.0:
				oz.trait_state["lantern_buff_t"] = 0.0; oz.tint_comp.clear_factor("lantern_buff", oz.anim_sprite)

static func _spawn_minion_row(zb: ZombieBase, minion_id: String, hp_mult: float, spd_mult: float, dx: float, target_row: int) -> ZombieBase:
	var tree: SceneTree = zb.get_tree(); var parent: Node = zb.get_parent()
	if tree == null or parent == null: return null
	var root: Node = tree.root; var dr: Node = root.get_node_or_null("DataRegistry")
	var use_id: String = ZombieNaturalPool.resolve_id(minion_id)
	var zd: ZombieData = dr.call("get_zombie", use_id) as ZombieData if (dr and dr.has_method("get_zombie")) else null
	if zd == null and use_id != "imp":
		use_id = "imp"; zd = dr.call("get_zombie", "imp") as ZombieData if (dr and dr.has_method("get_zombie")) else null
	var ps_path: String = "res://scenes/zombies/%s.tscn" % use_id
	if zd == null or not ResourceLoader.exists(ps_path): return null
	var ps: PackedScene = load(ps_path) as PackedScene
	if ps == null: return null
	var grid: GridManager = zb._get_grid_manager()
	var minion: ZombieBase = ps.instantiate() as ZombieBase
	minion.custom_hp_mult = zb.custom_hp_mult * hp_mult; minion.custom_speed_mult = zb.custom_speed_mult * spd_mult; minion.custom_dmg_mult = zb.custom_dmg_mult
	minion.setup(zd); minion.row = target_row
	minion.position = Vector2(clampf(zb.position.x + dx, 120.0, 1180.0), grid.grid_to_world(target_row, 4).y if (grid != null and target_row != zb.row) else zb.position.y)
	parent.add_child(minion)
	var spawner: Node = tree.get_first_node_in_group("zombie_spawner")
	if spawner != null and spawner.get("total_spawn_count") != null:
		spawner.set("total_spawn_count", int(spawner.get("total_spawn_count")) + 1)
		spawner.set("spawned_count", int(spawner.get("spawned_count")) + 1)
	var eb: Node = root.get_node_or_null("EventBus")
	if eb != null: eb.emit_signal("zombie_spawned", minion)
	return minion
