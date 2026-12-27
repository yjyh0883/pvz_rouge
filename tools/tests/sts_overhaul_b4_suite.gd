extends RefCounted
class_name StsOverhaulB4Suite

## Batch 4 触发器饰品专项回归：阳光消耗反刷/ICD、正交相邻拓扑、旗帜波与战术联动、战死/局域计数/升阶奖励


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- STS-B4. 触发器饰品专项回归 ----------")
	await _test_b4_1_sun_spent_and_anti_exploit(r)
	await _test_b4_2_spatial_adjacency(r)
	await _test_b4_3_flag_wave_and_tactical(r)
	await _test_b4_4_death_shot_and_upgrade(r)
	TriggerItemEffects.reset_wave_counters()
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame


static func _spawn_plant(gm: GameManager, pid: String, row: int, col: int) -> PlantBase:
	var dr: Node = gm.get_node("/root/DataRegistry")
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var ps: PackedScene = load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	if pd == null or ps == null:
		return null
	var p: PlantBase = ps.instantiate() as PlantBase
	p.setup(pd, 1, 0, 0)
	if not gm.grid_manager.place_plant(p, row, col):
		p.queue_free()
		return null
	gm.add_child(p)
	return p


static func _spawn_zombie(gm: GameManager, zid: String, pos: Vector2, row: int) -> ZombieBase:
	var dr: Node = gm.get_node("/root/DataRegistry")
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var sc_name: String = "bucket" if zid == "buckethead" else zid
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % sc_name) as PackedScene
	if zd == null or ps == null:
		return null
	var z: ZombieBase = ps.instantiate() as ZombieBase
	z.zombie_data = zd
	z.position = pos
	z.custom_hp_mult = 1.0
	z.set_meta("row", row)
	gm.add_child(z)
	z.row = row
	return z


static func _test_b4_1_sun_spent_and_anti_exploit(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "puff_shroom"], "day_frontyard", "normal", 94001)
	rd.call("add_item", "fast_roots")
	rd.call("add_item", "pressure_nozzle")
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "B4-1: 游戏场景启动失败")
		return
	TriggerItemEffects.reset_wave_counters()
	BattleClock.reset()
	gm.current_sun = 1000
	var spd_base: float = float(StatPipeline.get_total_stats()["attack_speed_pct"])

	# 1) 0费小喷菇连种10次不得累积进度或触发
	var puff_pd: PlantData = dr.call("get_plant", "puff_shroom") as PlantData
	var zero_ok: bool = true
	for _i: int in range(10):
		var pf: PlantBase = _spawn_plant(gm, "puff_shroom", 2, 1)
		if pf == null:
			zero_ok = false
			break
		var res0: Dictionary = TriggerItemEffects.on_plant_placed(gm, pf, puff_pd, Vector2i(1, 2), 0, rd)
		if not res0.is_empty():
			zero_ok = false
		TriggerItemEffects.on_plant_shoveled(gm, pf, Vector2i(1, 2), 0)
		gm.grid_manager.remove_plant(2, 1, pf)
		pf.queue_free()
	zero_ok = zero_ok and TriggerItemEffects.get_sun_spent_acc("fast_roots") == 0 and TriggerItemEffects.get_sun_spent_acc("pressure_nozzle") == 0

	# 2) 50费向日葵急铲连刷10次：进度被倒扣归零且永不触发
	var sf_pd: PlantData = dr.call("get_plant", "sunflower") as PlantData
	var shovel_block_ok: bool = true
	for _j: int in range(10):
		var sf: PlantBase = _spawn_plant(gm, "sunflower", 2, 2)
		if sf == null:
			shovel_block_ok = false
			break
		var res_s: Dictionary = TriggerItemEffects.on_plant_placed(gm, sf, sf_pd, Vector2i(2, 2), 50, rd)
		if not res_s.is_empty():
			shovel_block_ok = false
		TriggerItemEffects.on_plant_shoveled(gm, sf, Vector2i(2, 2), 0)
		gm.grid_manager.remove_plant(2, 2, sf)
		sf.queue_free()
	shovel_block_ok = shovel_block_ok and TriggerItemEffects.get_sun_spent_acc("fast_roots") == 0 and TriggerItemEffects.get_sun_spent_acc("pressure_nozzle") == 0

	# 3) 正常实耗 225 -> fast_roots；再耗 25 -> pressure_nozzle 同行伤害/减速/击退，异行不受影响
	var z_same: ZombieBase = _spawn_zombie(gm, "bucket", Vector2(700.0, gm.grid_manager.grid_to_world(2, 6).y), 2)
	var z_other: ZombieBase = _spawn_zombie(gm, "bucket", Vector2(700.0, gm.grid_manager.grid_to_world(0, 6).y), 0)
	var same_hp0: float = z_same.current_health + z_same.current_armor_health
	var same_x0: float = z_same.position.x
	var other_hp0: float = z_other.current_health + z_other.current_armor_health

	var p1: PlantBase = _spawn_plant(gm, "peashooter", 2, 3)
	var sun_before: int = gm.current_sun
	var res1: Dictionary = TriggerItemEffects.on_plant_placed(gm, p1, p1.plant_data, Vector2i(3, 2), 225, rd)
	var fast_ok: bool = bool(res1.get("fast_roots", false)) and not bool(res1.get("pressure_nozzle", false)) and gm.current_sun == sun_before + 25
	var spd_after: float = float(StatPipeline.get_total_stats()["attack_speed_pct"])
	fast_ok = fast_ok and absf((spd_after - spd_base) - 0.18) < 0.005

	var p2: PlantBase = _spawn_plant(gm, "sunflower", 2, 4)
	var res2: Dictionary = TriggerItemEffects.on_plant_placed(gm, p2, p2.plant_data, Vector2i(4, 2), 25, rd)
	var same_hp1: float = z_same.current_health + z_same.current_armor_health
	var other_hp1: float = z_other.current_health + z_other.current_armor_health
	var nozzle_ok: bool = bool(res2.get("pressure_nozzle", false)) and same_hp1 < same_hp0 - 50.0 and z_same.is_slowed and z_same.position.x > same_x0 + 10.0 and is_equal_approx(other_hp1, other_hp0)

	# 4) 4s ICD 内再次实耗 250 不重复触发；推进 4.1s 后再次实耗恢复触发
	var p3: PlantBase = _spawn_plant(gm, "peashooter", 2, 5)
	var res_icd: Dictionary = TriggerItemEffects.on_plant_placed(gm, p3, p3.plant_data, Vector2i(5, 2), 250, rd)
	var icd_block_ok: bool = not bool(res_icd.get("fast_roots", false)) and not bool(res_icd.get("pressure_nozzle", false))
	BattleClock.tick(4.1)
	var p4: PlantBase = _spawn_plant(gm, "peashooter", 2, 6)
	var res_after: Dictionary = TriggerItemEffects.on_plant_placed(gm, p4, p4.plant_data, Vector2i(6, 2), 250, rd)
	var icd_release_ok: bool = bool(res_after.get("pressure_nozzle", false))

	await r.call("_free_game", gm)
	_ok(r, zero_ok and shovel_block_ok and fast_ok and nozzle_ok and icd_block_ok and icd_release_ok,
		"B4-1: 实耗阳光触发器(速生根须/高压喷嘴)防0费/急铲刷触发与4s ICD正常",
		"zero=%s shv=%s fast=%s noz=%s icd=%s rel=%s" % [str(zero_ok), str(shovel_block_ok), str(fast_ok), str(nozzle_ok), str(icd_block_ok), str(icd_release_ok)])


static func _test_b4_2_spatial_adjacency(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "wallnut", "sunflower"], "day_frontyard", "normal", 94002)
	rd.call("add_item", "iron_pot")
	rd.call("add_item", "seed_pouch")
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "B4-2: 游戏场景启动失败")
		return
	TriggerItemEffects.reset_wave_counters()
	var pea: PlantBase = _spawn_plant(gm, "peashooter", 2, 2)
	var base_dmg: float = pea.get_effective_stat("attack_damage")
	var base_cd: float = pea.get_effective_stat("attack_cooldown")

	# 对角线放置坚果：不应触发正交加成
	var diag_nut: PlantBase = _spawn_plant(gm, "wallnut", 1, 1)
	var diag_ok: bool = is_equal_approx(pea.get_effective_stat("attack_damage"), base_dmg) and is_equal_approx(TriggerItemEffects.get_bite_taken_mult(pea), 1.0)
	gm.grid_manager.remove_plant(1, 1, diag_nut)
	diag_nut.queue_free()

	# 正交右侧放坚果：触发 iron_pot 伤+16%、速+8%、受啃0.85x
	var nut: PlantBase = _spawn_plant(gm, "wallnut", 2, 3)
	var pot_dmg_ok: bool = absf(pea.get_effective_stat("attack_damage") / base_dmg - 1.16) < 0.01
	var pot_cd_ok: bool = absf(base_cd / pea.get_effective_stat("attack_cooldown") - 1.08) < 0.01
	var pot_bite_ok: bool = is_equal_approx(TriggerItemEffects.get_bite_taken_mult(pea), 0.85)
	gm.grid_manager.remove_plant(2, 3, nut)
	nut.queue_free()
	var pot_revert_ok: bool = is_equal_approx(pea.get_effective_stat("attack_damage"), base_dmg) and is_equal_approx(TriggerItemEffects.get_bite_taken_mult(pea), 1.0)

	# seed_pouch：向日葵单独 vs 正交邻接豌豆射手
	var sf: PlantBase = _spawn_plant(gm, "sunflower", 4, 4)
	var solo_sun: float = sf.get_effective_stat("sun_production")
	gm.grid_manager.remove_plant(4, 4, sf)
	sf.queue_free()

	var sf_adj: PlantBase = _spawn_plant(gm, "sunflower", 2, 1)
	var pouch_pea_ok: bool = absf(base_cd / pea.get_effective_stat("attack_cooldown") - 1.12) < 0.01
	var pouch_sun_ok: bool = absf(sf_adj.get_effective_stat("sun_production") / solo_sun - 1.12) < 0.01
	gm.grid_manager.remove_plant(2, 1, sf_adj)
	sf_adj.queue_free()
	var pouch_revert_ok: bool = is_equal_approx(pea.get_effective_stat("attack_cooldown"), base_cd)

	await r.call("_free_game", gm)
	_ok(r, diag_ok and pot_dmg_ok and pot_cd_ok and pot_bite_ok and pot_revert_ok and pouch_pea_ok and pouch_sun_ok and pouch_revert_ok,
		"B4-2: 正交相邻拓扑(铁皮花盆/扩展种子袋)生效且移除后即时还原",
		"diag=%s pot=%s/%s/%s/%s pouch=%s/%s/%s b_dmg=%.2f b_cd=%.3f" % [str(diag_ok), str(pot_dmg_ok), str(pot_cd_ok), str(pot_bite_ok), str(pot_revert_ok), str(pouch_pea_ok), str(pouch_sun_ok), str(pouch_revert_ok), base_dmg, base_cd])


static func _test_b4_3_flag_wave_and_tactical(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 94003)
	rd.call("add_item", "lucky_clover")
	rd.call("add_item", "dave_toolbox")
	rd.call("add_item", "tactical_rack")
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "B4-3: 游戏场景启动失败")
		return
	TriggerItemEffects.reset_wave_counters()
	BattleClock.reset()
	gm.current_sun = 100
	rd.set("gold", 50)
	var pea: PlantBase = _spawn_plant(gm, "peashooter", 2, 2)
	pea.current_health = pea.max_effective_health * 0.50
	var hp_before: float = pea.current_health
	var card: PlantCard = null
	if gm.hud != null and gm.hud.get("plant_cards") is Array and not (gm.hud.get("plant_cards") as Array).is_empty():
		card = (gm.hud.get("plant_cards") as Array)[0] as PlantCard
		card.is_on_cooldown = true
		card.cooldown_remaining = 8.0
		card.total_cooldown = 8.0
	gm.tactical_controller.glove_cd = 6.0
	gm.tactical_controller.bt_cd = 8.0
	var crit_before: float = float(StatPipeline.get_total_stats()["crit_chance"])
	var dmg_before: float = float(StatPipeline.get_total_stats()["damage_pct"])
	var spd_before: float = float(StatPipeline.get_total_stats()["attack_speed_pct"])

	gm.on_major_wave_banner(true)
	var crit_after: float = float(StatPipeline.get_total_stats()["crit_chance"])
	var clover_ok: bool = gm.current_sun == 140 and int(rd.get("gold")) == 56 and absf((crit_after - crit_before) - 0.15) < 0.005
	var toolbox_ok: bool = pea.current_health > hp_before + pea.max_effective_health * 0.20 and is_equal_approx(gm.tactical_controller.glove_cd, 3.5) and is_equal_approx(gm.tactical_controller.bt_cd, 5.5)
	var card_cd_flag_ok: bool = card == null or is_equal_approx(card.cooldown_remaining, 4.0)

	# Tactical rack: bt_start 触发 -> 5s ICD 内 glove_drop 被拦 -> 推进 5.1s 后再次触发
	var r1: bool = TriggerItemCombat.on_tactical_action(gm, "bt_start", rd)
	var dmg_r: float = float(StatPipeline.get_total_stats()["damage_pct"])
	var spd_r: float = float(StatPipeline.get_total_stats()["attack_speed_pct"])
	var rack_buff_ok: bool = r1 and absf((dmg_r - dmg_before) - 0.16) < 0.005 and absf((spd_r - spd_before) - 0.12) < 0.005
	var rack_cd_ok: bool = card == null or is_equal_approx(card.cooldown_remaining, 1.5)
	var r2_icd: bool = TriggerItemCombat.on_tactical_action(gm, "glove_drop", rd)
	BattleClock.tick(5.1)
	var r3_ok: bool = TriggerItemCombat.on_tactical_action(gm, "glove_drop", rd)

	var sun_after_flag: int = gm.current_sun
	var gold_after_flag: int = int(rd.get("gold"))
	await r.call("_free_game", gm)
	_ok(r, clover_ok and toolbox_ok and card_cd_flag_ok and rack_buff_ok and rack_cd_ok and (not r2_icd) and r3_ok,
		"B4-3: 旗帜波节奏(幸运四叶草/战备腰带)与战术联动(战术卡架5s ICD)正常",
		"clv=%s(sun=%d g=%d c0=%.2f c1=%.2f) tb=%s ccd=%s rack=%s/%s icd=%s rel=%s" % [str(clover_ok), sun_after_flag, gold_after_flag, crit_before, crit_after, str(toolbox_ok), str(card_cd_flag_ok), str(rack_buff_ok), str(rack_cd_ok), str(not r2_icd), str(r3_ok)])


static func _test_b4_4_death_shot_and_upgrade(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "cherry_bomb"], "day_frontyard", "normal", 94004)
	rd.call("add_item", "sharp_thorns")
	rd.call("add_item", "tree_wisdom_food")
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "B4-4: 游戏场景启动失败")
		return
	TriggerItemEffects.reset_wave_counters()
	BattleClock.reset()

	# 1) sharp_thorns：生态死亡/铲除不触发，爆破战死不触发，常规战死触发75伤+减速且4s ICD防连发
	var p_pos: Vector2 = gm.grid_manager.grid_to_world(2, 3)
	var z_near: ZombieBase = _spawn_zombie(gm, "bucket", p_pos + Vector2(60.0, 0.0), 2)
	var z_hp0: float = z_near.current_health + z_near.current_armor_health

	var eco_p: PlantBase = _spawn_plant(gm, "sunflower", 2, 3)
	eco_p._suppress_combat_death = true
	eco_p.die()
	var eco_noop: bool = is_equal_approx(z_near.current_health + z_near.current_armor_health, z_hp0)

	var bomb_p: PlantBase = _spawn_plant(gm, "cherry_bomb", 2, 3)
	var bomb_noop: bool = TriggerItemCombat.on_plant_died(bomb_p, true, rd) == 0
	gm.grid_manager.remove_plant(2, 3, bomb_p)
	bomb_p.queue_free()

	var shv_p: PlantBase = _spawn_plant(gm, "sunflower", 2, 3)
	gm.shovel_plant_at(Vector2i(3, 2))
	var shv_noop: bool = is_equal_approx(z_near.current_health + z_near.current_armor_health, z_hp0)
	if is_instance_valid(shv_p):
		shv_p.queue_free()

	var comb_p: PlantBase = _spawn_plant(gm, "sunflower", 2, 3)
	comb_p.die()
	var z_hp1: float = z_near.current_health + z_near.current_armor_health
	var thorns_hit_ok: bool = absf((z_hp0 - z_hp1) - 75.0) < 1.0 and z_near.is_slowed

	var comb_p2: PlantBase = _spawn_plant(gm, "sunflower", 2, 3)
	comb_p2.die()
	var thorns_icd_ok: bool = is_equal_approx(z_near.current_health + z_near.current_armor_health, z_hp1)

	# 2) heavy_pea：局域独立发数计数器（单件每5发，双件每4发）+ 命中击退
	rd.call("add_item", "heavy_pea")
	var shooter_a: PlantBase = _spawn_plant(gm, "peashooter", 1, 1)
	var shooter_b: PlantBase = _spawn_plant(gm, "peashooter", 3, 1)
	var pea_ps: PackedScene = load("res://scenes/projectile/pea.tscn") as PackedScene
	var empowered_a: Array[int] = []
	var emp_proj: ProjectileBase = null
	for i: int in range(1, 6):
		var pr: ProjectileBase = pea_ps.instantiate() as ProjectileBase
		pr.damage = 20.0
		CardInscriptionService.apply_to_projectile(shooter_a, pr)
		if bool(pr.get_meta("heavy_pea_empower", false)):
			empowered_a.append(i)
			emp_proj = pr
		else:
			pr.free()
	var emp_dmg_ok: bool = emp_proj != null and is_equal_approx(emp_proj.damage, 27.0)
	var zx0: float = z_near.position.x
	if emp_proj != null:
		gm.add_child(emp_proj)
		TriggerItemEffects.on_projectile_hit(emp_proj, z_near)
		emp_proj.queue_free()
	var kb_ok: bool = z_near.position.x > zx0 + 10.0

	var pr_b: ProjectileBase = pea_ps.instantiate() as ProjectileBase
	pr_b.damage = 20.0
	CardInscriptionService.apply_to_projectile(shooter_b, pr_b)
	var b_indep_ok: bool = not bool(pr_b.get_meta("heavy_pea_empower", false))
	pr_b.free()

	rd.call("add_item", "heavy_pea")
	var empowered_stack: Array[int] = []
	for j: int in range(1, 5):
		var prs: ProjectileBase = pea_ps.instantiate() as ProjectileBase
		prs.damage = 20.0
		CardInscriptionService.apply_to_projectile(shooter_b, prs) # shooter_b count 2,3,4,5
		if bool(prs.get_meta("heavy_pea_empower", false)):
			empowered_stack.append(j)
		prs.free()
	var heavy_ok: bool = empowered_a == [5] and emp_dmg_ok and kb_ok and b_indep_ok and empowered_stack == [3] # 4th total shot of shooter_b

	# 3) tree_wisdom_food：植物升阶奖励 +18G/+20脑细胞(含自身1.25x=25)/+25下战初阳（上限75）
	rd.set("gold", 10)
	var bc0: int = int(rd.get("total_brain_cells"))
	var up_st: String = str(rd.call("add_plant_card", "peashooter", 1, true))
	var wis_g_ok: bool = up_st == "upgraded" and int(rd.get("gold")) == 28
	var wis_bc_ok: bool = (int(rd.get("total_brain_cells")) - bc0) >= 20
	TriggerItemEffects.on_plant_tier_upgraded(rd, "sunflower")
	TriggerItemEffects.on_plant_tier_upgraded(rd, "cherry_bomb")
	TriggerItemEffects.on_plant_tier_upgraded(rd, "peashooter")
	var stored: int = TriggerItemEffects.consume_wisdom_start_sun(rd)
	var consumed_zero: int = TriggerItemEffects.consume_wisdom_start_sun(rd)
	var wis_ok: bool = wis_g_ok and wis_bc_ok and stored == 75 and consumed_zero == 0

	await r.call("_free_game", gm)
	_ok(r, eco_noop and bomb_noop and shv_noop and thorns_hit_ok and thorns_icd_ok and heavy_ok and wis_ok,
		"B4-4: 锐利尖刺(战死触发/防铲防爆/4s ICD)、重型豆弹(局域计数/击退/双叠)、智慧树养料(升阶奖池/75☀封顶)",
		"eco=%s bomb=%s shv=%s hit=%s icd=%s heavy=%s wis=%s(g=%s bc=%s sun=%d)" % [str(eco_noop), str(bomb_noop), str(shv_noop), str(thorns_hit_ok), str(thorns_icd_ok), str(heavy_ok), str(wis_ok), str(wis_g_ok), str(wis_bc_ok), stored])
