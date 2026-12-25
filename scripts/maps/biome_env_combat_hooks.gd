extends RefCounted
class_name BiomeEnvCombatHooks

## 三大主题天气/节日的植物、子弹与僵尸战斗查询钩子（零 Autoload 静态引用）


static func get_rt(node_or_tree: Variant) -> BiomeEnvRuntime:
	var tree: SceneTree = null
	if node_or_tree is SceneTree: tree = node_or_tree as SceneTree
	elif node_or_tree is Node and (node_or_tree as Node).is_inside_tree(): tree = (node_or_tree as Node).get_tree()
	else: tree = Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("biome_env_runtime") as BiomeEnvRuntime if tree != null else null


static func get_plant_stat_mult(plant: Node, stat: String) -> float:
	var rt := get_rt(plant)
	if rt == null or plant == null: return 1.0
	var pd := plant.get("plant_data") as PlantData
	if pd == null: return 1.0
	var pri := rt.get_env_primary(); var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var now_ms := BattleClock.now_ms(); var m := 1.0
	if stat in ["attack_damage", "explosion_damage"]:
		if pri == "silk_miasma" and BiomeEnvCatalog.plant_has_tag(pd, "mushroom"): m *= 1.12
		elif pri == "bone_gale" and (BiomeEnvCatalog.plant_has_tag(pd, "mushroom") or BiomeEnvCatalog.plant_has_tag(pd, "pierce")): m *= 1.20
		if rt.festival.festival_id == "firecracker_fest" and rt.festival.is_active:
			if BiomeEnvCatalog.plant_has_tag(pd, "flame"): m *= 1.25
			elif BiomeEnvCatalog.plant_has_tag(pd, "frost"): m *= 0.88
		if now_ms < int(plant.get_meta("_soul_aura_until", 0)): m *= 1.0 + 0.15 * float(int(plant.get_meta("_soul_aura_stacks", 0)))
	elif stat == "attack_cooldown":
		if pri == "silk_miasma":
			if BiomeEnvCatalog.plant_has_tag(pd, "mushroom"): m /= 1.18
			var efx := plant.get_tree().get_first_node_in_group("ending_battle_fx")
			var web_hit := efx != null and (efx.get("webbed_cells") as Dictionary).has(gp)
			if not web_hit and rt.weather.is_cell_bound(gp): m *= 1.30
		elif pri == "osmanthus_mist" and (BiomeEnvCatalog.plant_has_tag(pd, "lobbed") or BiomeEnvCatalog.plant_has_tag(pd, "solar") or BiomeEnvCatalog.plant_has_tag(pd, "hardy")): m /= 1.14
		if rt.festival.is_on_loom_row(gp.y): m /= 1.20
		if rt.festival.festival_id == "soul_lantern" and rt.festival.is_active and not BiomeEnvCatalog.plant_has_tag(pd, "mushroom"):
			if rt.festival.find_illuminator_near(rt.game_manager.get("grid_manager") as GridManager, (plant as Node2D).position) == null: m *= 1.12
		if now_ms < int(plant.get_meta("_soul_aura_until", 0)): m /= (1.0 + 0.12 * float(int(plant.get_meta("_soul_aura_stacks", 0))))
	elif stat == "sun_production":
		if pri == "bone_gale" and pd.plant_id in ["sunflower", "marigold"]: m *= 0.82
		elif pri == "osmanthus_mist" and BiomeEnvCatalog.plant_has_tag(pd, "solar"): m *= 1.14
	return m


static func get_sun_interval_mult(plant: Node) -> float:
	var rt := get_rt(plant)
	if rt == null or plant == null: return 1.0
	var pri := rt.get_env_primary()
	if pri == "silk_miasma" and BiomeEnvCatalog.plant_has_tag(plant.get("plant_data"), "solar"): return 1.15
	return (1.0 / 1.14) if (pri == "osmanthus_mist" and BiomeEnvCatalog.plant_has_tag(plant.get("plant_data"), "solar")) else 1.0


static func get_grow_speed_mult(plant: Node) -> float:
	var rt := get_rt(plant)
	var pd := plant.get("plant_data") as PlantData if plant != null else null
	return 1.25 if (rt != null and rt.get_env_primary() == "bone_gale" and pd != null and pd.plant_id == "sun_shroom") else 1.0


static func get_slow_dur_mult(plant: Node) -> float:
	var rt := get_rt(plant)
	if rt == null or plant == null or not BiomeEnvCatalog.plant_has_tag(plant.get("plant_data"), "frost"): return 1.0
	if rt.get_env_primary() == "osmanthus_mist": return 1.22
	return 0.82 if (rt.festival.festival_id == "silk_loom" and rt.festival.is_active) else 1.0


static func get_torch_fire_mult(plant: Node) -> float:
	var rt := get_rt(plant)
	return 0.85 if (rt != null and rt.get_env_primary() == "osmanthus_mist") else 1.0


static func get_card_cooldown_mult(pd: PlantData) -> float:
	var rt := get_rt(null)
	return 0.82 if (rt != null and pd != null and rt.festival.festival_id == "firecracker_fest" and rt.festival.is_active and BiomeEnvCatalog.plant_has_tag(pd, "flame")) else 1.0


static func get_plant_crit_bonus(plant: Node) -> float:
	var rt := get_rt(plant)
	var pd := plant.get("plant_data") as PlantData if plant != null else null
	return 0.10 if (rt != null and rt.get_env_primary() == "bone_gale" and (BiomeEnvCatalog.plant_has_tag(pd, "mushroom") or BiomeEnvCatalog.plant_has_tag(pd, "pierce"))) else 0.0


static func get_butter_bonus(plant: Node) -> float:
	var rt := get_rt(plant)
	return 0.10 if (rt != null and rt.get_env_primary() == "osmanthus_mist") else 0.0


static func get_umbrella_dr_mult(plant: Node) -> float:
	var rt := get_rt(plant)
	if rt == null or plant == null or rt.get_env_primary() != "osmanthus_mist": return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var grid := rt.game_manager.get("grid_manager") as GridManager if rt.game_manager != null else null
	return 0.80 if (grid != null and EcoAuraHelper.find_covering_umbrella(grid, gp.y, gp.x) != null) else 1.0


static func is_plant_startled(plant: Node) -> bool:
	return plant != null and BattleClock.now_ms() < int(plant.get_meta("_fc_startle_until", 0))


static func on_projectile_step(proj: Node2D, seg_start: Vector2) -> void:
	var rt := get_rt(proj)
	if rt != null: rt.weather.on_projectile_step(rt, proj, seg_start)


static func on_projectile_crit(proj: Node) -> void:
	var rt := get_rt(proj)
	if rt == null or not rt.festival.is_active or rt.festival.festival_id != "silk_loom": return
	var sid := int(proj.get_meta("source_plant_id", 0))
	var src := instance_from_id(sid) as Node if sid != 0 else null
	if src != null and is_instance_valid(src): trigger_loom_link(rt, src)


static func on_plant_sun_produced(plant: Node) -> void:
	var rt := get_rt(plant)
	if rt != null and rt.festival.is_active and rt.festival.festival_id == "silk_loom": trigger_loom_link(rt, plant)


static func trigger_loom_link(rt: BiomeEnvRuntime, src: Node) -> void:
	var gp: Vector2i = src.get("grid_pos") as Vector2i
	var grid := rt.game_manager.get("grid_manager") as GridManager if (rt.festival.is_on_loom_row(gp.y) and rt.game_manager != null) else null
	if grid == null: return
	for pv in grid.get_plants_in_row(gp.y):
		var p := pv as Node
		if p == null or p == src or not is_instance_valid(p) or not bool(p.get("is_active")) or randf() >= 0.25: continue
		var base_cd := float(p.call("get_effective_stat", "attack_cooldown")) if p.has_method("get_effective_stat") else 1.5
		if p.get("attack_timer") != null and float(p.get("attack_timer")) > base_cd * 0.5:
			if int(p.get_meta("_loom_red_cycle", 0)) < BattleClock.now_ms():
				p.set("attack_timer", maxf(base_cd * 0.5, float(p.get("attack_timer")) - 0.6))
				p.set_meta("_loom_red_cycle", BattleClock.now_ms() + int(base_cd * 500.0))
		elif p.get("sun_timer") != null and float(p.get("sun_timer")) > 2.0 and int(p.get_meta("_loom_sun_cycle", 0)) < BattleClock.now_ms():
			p.set("sun_timer", maxf(1.5, float(p.get("sun_timer")) - 0.6))
			p.set_meta("_loom_sun_cycle", BattleClock.now_ms() + 4000)


static func on_defender_bitten(plant: Node, amount: float) -> void:
	var rt := get_rt(plant)
	if rt == null or not rt.festival.is_active or rt.festival.festival_id != "silk_loom": return
	if bool(plant.get_meta("_no_conduct", false)) or not BiomeEnvCatalog.is_defender_plant(plant): return
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var grid := rt.game_manager.get("grid_manager") as GridManager if (rt.festival.is_on_loom_row(gp.y) and rt.game_manager != null) else null
	if grid == null: return
	var best: Node = null; var best_dx := 999
	for col in range(GridManager.COLS):
		if col == gp.x: continue
		var cell := grid.get_cell(gp.y, col)
		if cell == null: continue
		var cand := cell.shell_plant if (cell.shell_plant != null and is_instance_valid(cell.shell_plant)) else cell.current_plant
		if cand != null and is_instance_valid(cand) and bool(cand.get("is_active")) and absi(col - gp.x) < best_dx:
			best_dx = absi(col - gp.x); best = cand
	if best != null:
		best.set_meta("_no_conduct", true); best.call("take_damage", amount * 0.12, null)
		if is_instance_valid(best): best.remove_meta("_no_conduct")


static func get_plant_bite_taken_mult(plant: Node) -> float:
	var rt := get_rt(plant)
	var grid := rt.game_manager.get("grid_manager") as GridManager if (rt != null and rt.festival.is_active and rt.festival.festival_id == "soul_lantern" and rt.game_manager != null) else null
	if grid == null: return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := grid.get_cell(gp.y + dy, gp.x + dx)
			if c != null and c.terrain_type == TerrainRule.TerrainType.GRAVE: return 1.15
	return 1.0


static func modify_zombie_damage(zb: ZombieBase, amount: float, dtype: String) -> float:
	var rt := get_rt(zb)
	if rt == null or zb == null or zb.zombie_data == null: return amount
	var pri := rt.get_env_primary(); var m := 1.0
	if pri == "silk_miasma" and (dtype in ["burn", "fire", "ash", "explosion"]): m *= 1.25
	elif pri == "bone_gale" and not ("baiguling" in zb.zombie_data.theme_tags) and zb.zombie_data.is_armored and (dtype in ["fume", "burn", "fire", "explosion", "spike", "trap"]): m *= 1.25
	if BattleClock.now_ms() < int(zb.get_meta("_silk_vuln_until", 0)): m *= 1.20
	amount *= m
	if rt.festival.festival_id == "silk_loom" and rt.festival.is_active:
		var sh := float(zb.get_meta("_loom_silk_shield", 0.0))
		if sh > 0.0:
			var sm := 1.30 if dtype in ["lob", "fume"] else 1.0
			if amount * sm < sh: zb.set_meta("_loom_silk_shield", sh - amount * sm); return 0.0
			zb.set_meta("_loom_silk_shield", 0.0); zb.set_meta("_silk_vuln_until", BattleClock.now_ms() + 4000); zb.apply_stun(1.6, "silk_break")
			return maxf(0.0, amount - sh / sm)
	return amount


static func on_before_bite(zb: ZombieBase, plant: Node) -> bool:
	var rt := get_rt(zb)
	if rt == null or zb == null or plant == null or zb.is_boss or not rt.festival.is_active or rt.festival.festival_id != "silk_loom": return false
	if float(zb.get_meta("_loom_silk_shield", 0.0)) <= 0.0 or bool(zb.get_meta("_loom_swapped", false)) or not BiomeEnvCatalog.is_defender_plant(plant): return false
	var target_row := -1
	for r in rt.festival.loom_rows:
		if r != zb.row: target_row = r; break
	if target_row < 0: return false
	zb.set_meta("_loom_silk_shield", 0.0); zb.set_meta("_loom_swapped", true)
	var grid := rt.game_manager.get("grid_manager") as GridManager if rt.game_manager != null else null
	zb.row = target_row; zb.position.y = grid.grid_to_world(target_row, 4).y if grid != null else zb.position.y + float(target_row - zb.row) * 90.0
	ZombieSpatialCache.invalidate(); return true


static func get_zombie_slow_mult(zb: ZombieBase) -> float:
	var rt := get_rt(zb)
	if rt == null or zb == null or zb.zombie_data == null or BattleClock.now_ms() < int(zb.get_meta("_bell_strip_until", 0)): return 1.0
	var pri := rt.get_env_primary()
	if pri == "silk_miasma" and ("pansidong" in zb.zombie_data.theme_tags): return 0.75
	return 1.20 if (pri == "osmanthus_mist" and (zb.zombie_data.zombie_id == "garden_lantern" or zb.zombie_data.is_armored)) else 1.0


static func get_zombie_bite_cd_mult(zb: ZombieBase) -> float:
	var rt := get_rt(zb)
	if rt == null or zb == null or zb.zombie_data == null: return 1.0
	var m := (1.0 / 1.25) if BattleClock.now_ms() < int(zb.get_meta("_soul_frenzy_until", 0)) else 1.0
	return m / 1.18 if (rt.festival.festival_id == "firecracker_fest" and rt.festival.is_active and (("chinese_garden" in zb.zombie_data.theme_tags) or zb.zombie_data.is_armored)) else m


static func try_dodge_straight_projectile(proj: Node, zb: Node) -> bool:
	var rt := get_rt(zb)
	if rt == null or rt.get_env_primary() != "osmanthus_mist" or proj == null or zb == null: return false
	var zd := zb.get("zombie_data") as ZombieData
	if zd == null or not (zd.zombie_id in BiomeEnvCatalog.GARDEN_AGILITY_IDS): return false
	if bool(proj.get("is_lobbed")) or float(proj.get("max_travel")) > 0.0 or str(proj.get("damage_type_override")) in ["fume", "lob", "burn", "trap", "spike", "electric"]: return false
	if randf() < 0.18:
		if zb.get_parent() != null and DisplayServer.get_name() != "headless":
			FeedbackFX.spawn_floating_text(zb.get_parent(), (zb as Node2D).position + Vector2(0, -56), "闪避!", Color(0.98, 0.90, 0.50), 14)
		proj.queue_free(); return true
	return false


static func get_taiji_share_ratio(zb: Node) -> float:
	var rt := get_rt(zb); return 0.42 if (rt != null and rt.get_env_primary() == "osmanthus_mist") else 0.35

static func get_tanghulu_tick_mult(plant: Node) -> float:
	var rt := get_rt(plant); return 0.45 if (rt != null and rt.get_env_primary() == "osmanthus_mist") else 0.55

static func should_fire_breather_fizzle(zb: Node) -> bool:
	var rt := get_rt(zb); return rt != null and rt.get_env_primary() == "osmanthus_mist" and randf() < 0.40

static func get_face_swap_rate_mult(zb: Node) -> float:
	var rt := get_rt(zb); return 1.333 if (rt != null and rt.festival.festival_id == "firecracker_fest" and rt.festival.is_active) else 1.0

static func get_bone_acolyte_extra_chain(zb: Node) -> int:
	var rt := get_rt(zb); return 1 if (rt != null and rt.get_env_primary() == "bone_gale") else 0

static func get_pansidong_spawn_cd_mult(zb: Node) -> float:
	var rt := get_rt(zb); return 0.80 if (rt != null and rt.get_env_primary() == "silk_miasma") else 1.0
