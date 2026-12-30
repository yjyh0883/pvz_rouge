extends RefCounted

## 第一阶段：载体与功能植物解耦、2–4 阶全图通用拐重做、轻量化升阶回归测试套件（P1U-1..P1U-6）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func _spawn_gm(r: Node) -> GameManager:
	var ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var gm: GameManager = ps.instantiate() as GameManager
	r.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	if gm.zombie_spawner != null:
		gm.zombie_spawner.wave_active = false
		gm.zombie_spawner.is_spawning = false
	return gm


static func _spawn_plant(gm: Node, pid: String, row: int, col: int, star: int = 1, is_temp: bool = false) -> PlantBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var ps: PackedScene = load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p: PlantBase = ps.instantiate() as PlantBase
	if is_temp:
		p.set_meta("temp_carrier", true)
	var cell: Cell = gm.grid_manager.get_cell(row, col)
	p.setup(pd, star, cell.terrain_type if cell != null else 0, 0)
	gm.grid_manager.place_plant(p, row, col)
	gm.add_child(p)
	return p


static func _cleanup_gm(r: Node, gm: Node) -> void:
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	BuildCombatEngine.reset_wave_counters()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n---------- P1U. 第一阶段功能/载体植物解耦与轻量化升阶 ----------")
	await _test_p1u_1_lily_pad(r)
	await _test_p1u_2_flower_pot(r)
	await _test_p1u_3_plantern(r)
	await _test_p1u_4_umbrella_leaf(r)
	await _test_p1u_5_blover(r)
	await _test_p1u_6_growth_and_almanac(r)


static func _test_p1u_1_lily_pad(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "lily_pad", "sea_shroom"], "day_frontyard", "normal", 9301)
	var gm: GameManager = await _spawn_gm(r)
	var env: EnvironmentController = gm.environment_controller
	env.apply_hazard(EnvironmentService.get_hazard_template("clear"), gm)
	env.soil.set_cell_puddle_for_test(0, 1, 0)
	var lp_dry_ok: bool = bool(env.can_place_plant_eco(0, 1, dr.call("get_plant", "lily_pad") as PlantData).get("ok", false))
	var ss_dry_blocked: bool = not bool(env.can_place_plant_eco(0, 1, dr.call("get_plant", "sea_shroom") as PlantData).get("ok", true))

	env.apply_hazard(EnvironmentService.get_hazard_template("heatwave"), gm)
	var lp1: LilyPad = _spawn_plant(gm, "lily_pad", 0, 1, 1) as LilyPad
	var lp2: LilyPad = _spawn_plant(gm, "lily_pad", 0, 2, 2) as LilyPad
	var lp3: LilyPad = _spawn_plant(gm, "lily_pad", 0, 3, 3) as LilyPad
	var lp4: LilyPad = _spawn_plant(gm, "lily_pad", 0, 4, 4) as LilyPad
	var lp_tmp: LilyPad = _spawn_plant(gm, "lily_pad", 0, 5, 1, true) as LilyPad
	var pea_land: PlantBase = _spawn_plant(gm, "peashooter", 0, 1, 1)
	var pea_t2: PlantBase = _spawn_plant(gm, "peashooter", 0, 2, 1)
	var pea_t3: PlantBase = _spawn_plant(gm, "peashooter", 0, 3, 1)
	var pea_tmp: PlantBase = _spawn_plant(gm, "peashooter", 0, 5, 1)
	env.soil.refresh_temperature(gm.grid_manager, "heatwave", "day")
	var eco_res: Dictionary = WeatherAdaptability.evaluate_plant_eco(pea_land, "heatwave", "none", "day", env.get_cell_eco(0, 1), 0.5)
	var no_scorch: bool = str(eco_res.get("status", "")) != "scorched"

	var sh_ok: bool = (
		is_equal_approx(lp1.carrier_shield_hp, 60.0)
		and is_equal_approx(lp2.carrier_shield_hp, 80.0)
		and is_equal_approx(lp3.carrier_shield_hp, 100.0)
		and is_equal_approx(lp4.carrier_shield_hp, 150.0)
		and is_equal_approx(lp_tmp.carrier_shield_hp, 0.0)
	)
	var pea_t4: PlantBase = _spawn_plant(gm, "peashooter", 0, 4, 1)
	pea_t4.take_damage(50.0, null)
	var after_hit_sh: float = lp4.carrier_shield_hp
	BattleClock.tick(8.5)
	lp4._attack_process(1.0)
	var regen_ok: bool = after_hit_sh < 110.0 and lp4.carrier_shield_hp > after_hit_sh

	gm.current_sun = 100
	lp4.on_carrier_placed(gm, false)
	var sun_t4: int = gm.current_sun
	lp_tmp.on_carrier_placed(gm, false)
	var sun_tmp: int = gm.current_sun
	var refund_ok: bool = sun_t4 == 110 and sun_tmp == 110

	var spd_land_t2: float = CarrierHelper.get_carried_stat_mult(pea_t2, "attack_cooldown")
	var spd_land_t3: float = CarrierHelper.get_carried_stat_mult(pea_t3, "attack_cooldown")
	var spd_tmp: float = CarrierHelper.get_carried_stat_mult(pea_tmp, "attack_cooldown")
	gm.grid_manager.get_cell(2, 2).set_terrain_type(TerrainRule.TerrainType.WATER)
	var _lp_w: LilyPad = _spawn_plant(gm, "lily_pad", 2, 2, 2) as LilyPad
	var pea_w: PlantBase = _spawn_plant(gm, "peashooter", 2, 2, 1)
	var spd_water_t2: float = CarrierHelper.get_carried_stat_mult(pea_w, "attack_cooldown")
	var spd_ok: bool = (
		is_equal_approx(spd_land_t2, 1.0 / 1.10)
		and is_equal_approx(spd_land_t3, 1.0 / 1.18)
		and is_equal_approx(spd_water_t2, 1.0 / (1.10 * 1.08))
		and is_equal_approx(spd_tmp, 1.0)
	)
	_ok(r, lp_dry_ok and ss_dry_blocked and no_scorch and sh_ok and regen_ok and refund_ok and spd_ok,
		"P1U-1: 睡莲陆地双态防烧根(水兵菇仍禁干地)/60-80-100-150护盾与4阶脱战再生/返10☀/主场+8%速/临时隔离",
		"dry=%s/%s sc=%s sh=%s rg=%s rf=%s spd=%s" % [str(lp_dry_ok), str(ss_dry_blocked), str(no_scorch), str(sh_ok), str(regen_ok), str(refund_ok), str(spd_ok)])
	await _cleanup_gm(r, gm)


static func _test_p1u_2_flower_pot(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "flower_pot"], "day_frontyard", "normal", 9302)
	var gm: GameManager = await _spawn_gm(r)
	gm.set_meta("active_terrain_preset", "standard")
	var _p1: FlowerPot = _spawn_plant(gm, "flower_pot", 0, 1, 1) as FlowerPot
	var p2: FlowerPot = _spawn_plant(gm, "flower_pot", 0, 2, 2) as FlowerPot
	var _p3: FlowerPot = _spawn_plant(gm, "flower_pot", 0, 3, 3) as FlowerPot
	var _p4: FlowerPot = _spawn_plant(gm, "flower_pot", 0, 4, 4) as FlowerPot
	var _pt: FlowerPot = _spawn_plant(gm, "flower_pot", 0, 5, 1, true) as FlowerPot
	var g1: PlantBase = _spawn_plant(gm, "peashooter", 0, 1, 1)
	var g2: PlantBase = _spawn_plant(gm, "peashooter", 0, 2, 1)
	var g3: PlantBase = _spawn_plant(gm, "peashooter", 0, 3, 1)
	var g4: PlantBase = _spawn_plant(gm, "peashooter", 0, 4, 1)
	var gt: PlantBase = _spawn_plant(gm, "peashooter", 0, 5, 1)
	var grass_ok: bool = (
		is_equal_approx(CarrierHelper.get_carried_stat_mult(g1, "attack_damage"), 1.06)
		and is_equal_approx(CarrierHelper.get_carried_stat_mult(g2, "attack_damage"), 1.10)
		and is_equal_approx(CarrierHelper.get_carried_stat_mult(g3, "attack_damage"), 1.16)
		and is_equal_approx(CarrierHelper.get_carried_stat_mult(gt, "attack_damage"), 1.0)
	)
	gm.set_meta("active_terrain_preset", "roof")
	var roof_ok: bool = (
		is_equal_approx(CarrierHelper.get_carried_stat_mult(g1, "attack_damage"), 1.15)
		and is_equal_approx(CarrierHelper.get_carried_stat_mult(g2, "attack_damage"), 1.18)
		and is_equal_approx(CarrierHelper.get_carried_stat_mult(g3, "attack_damage"), 1.22)
		and is_equal_approx(EndingBiomeRules.get_roof_pot_damage_mult(g3, "attack_damage"), 1.0)
	)
	g2.eco_status = "chilled"; g2.eco_cold_exposure = 9.0
	p2.on_carrier_placed(gm, true)
	var cleanse_ok: bool = g2.eco_status == "" and is_zero_approx(g2.eco_cold_exposure)
	var proj4: Node2D = Node2D.new(); gm.add_child(proj4)
	var proj_t: Node2D = Node2D.new(); gm.add_child(proj_t)
	CardInscriptionService.apply_to_projectile(g4, proj4)
	CardInscriptionService.apply_to_projectile(gt, proj_t)
	var cdmg_ok: bool = is_equal_approx(float(proj4.get_meta("bonus_crit_dmg", 0.0)), 0.20) and is_zero_approx(float(proj_t.get_meta("bonus_crit_dmg", 0.0)))
	proj4.queue_free(); proj_t.queue_free()
	_ok(r, grass_ok and roof_ok and cleanse_ok and cdmg_ok,
		"P1U-2: 花盆全图伤6/10/16%与屋顶15/18/22%(无双乘)/2阶套底净化/4阶暴伤+20%/临时隔离",
		"gr=%s rf=%s cl=%s cd=%s" % [str(grass_ok), str(roof_ok), str(cleanse_ok), str(cdmg_ok)])
	await _cleanup_gm(r, gm)


static func _test_p1u_3_plantern(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "plantern"], "day_frontyard", "normal", 9303)
	var gm: GameManager = await _spawn_gm(r)
	gm.environment_controller.force_transition_to("clear", "none", true)
	var pea: PlantBase = _spawn_plant(gm, "peashooter", 2, 4, 1)
	var pl1: Plantern = _spawn_plant(gm, "plantern", 2, 5, 1) as Plantern
	var t1_ok: bool = is_zero_approx(EcoAuraCombatHelper.get_plantern_crit_bonus(pea)) and is_equal_approx(EcoAuraCombatHelper.get_plantern_speed_mult(pea), 1.0)
	pl1.star_level = 2
	var _pl2: Plantern = _spawn_plant(gm, "plantern", 1, 4, 2) as Plantern
	var t2_no_stack: bool = is_equal_approx(EcoAuraCombatHelper.get_plantern_crit_bonus(pea), 0.08) and is_equal_approx(EcoAuraCombatHelper.get_plantern_speed_mult(pea), 1.0 / 1.08)
	pl1.star_level = 3
	var z: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z.setup(dr.call("get_zombie", "basic") as ZombieData); z.row = 2; z.custom_speed_mult = 0.0
	z.position = gm.grid_manager.grid_to_world(2, 6); gm.add_child(z)
	var t3_vuln_ok: bool = is_equal_approx(EcoAuraHelper.get_illuminated_zombie_dmg_mult(z, r.get_tree()), 1.15)
	pl1.star_level = 4
	z.position = pl1.position + Vector2(60.0, 0.0)
	pea.eco_status = "scorched"; pea.eco_cold_exposure = 6.0
	EcoAuraCombatHelper.trigger_plantern_flash(pl1, r.get_tree())
	var t4_flash_ok: bool = bool(z.is_stunned) and z.stun_timer >= 0.7 and pea.eco_status == "" and is_zero_approx(pea.eco_cold_exposure)
	z.is_active = false; z.remove_from_group("zombies"); z.queue_free()
	_ok(r, t1_ok and t2_no_stack and t3_vuln_ok and t4_flash_ok,
		"P1U-3: 路灯花1阶0增益/2阶3×3暴击+8%速+8%不叠加/3阶全图易伤1.15×/4阶耀光闪晕怪净化",
		"t1=%s t2=%s t3=%s t4=%s" % [str(t1_ok), str(t2_no_stack), str(t3_vuln_ok), str(t4_flash_ok)])
	await _cleanup_gm(r, gm)


static func _test_p1u_4_umbrella_leaf(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "umbrella_leaf"], "day_frontyard", "normal", 9304)
	var gm: GameManager = await _spawn_gm(r)
	var pea: PlantBase = _spawn_plant(gm, "peashooter", 2, 4, 1)
	var u1: UmbrellaLeaf = _spawn_plant(gm, "umbrella_leaf", 2, 5, 1) as UmbrellaLeaf
	var bite_t1: float = EcoAuraCombatHelper.get_umbrella_bite_mult(pea)
	u1.star_level = 2
	var u2: UmbrellaLeaf = _spawn_plant(gm, "umbrella_leaf", 2, 3, 2) as UmbrellaLeaf
	var bite_t2_no_stack: float = EcoAuraCombatHelper.get_umbrella_bite_mult(pea)
	pea.current_health = pea.max_effective_health * 0.5
	var hp_pre: float = pea.current_health
	EcoAuraCombatHelper.tick_umbrella_heal(u1, gm.grid_manager)
	EcoAuraCombatHelper.tick_umbrella_heal(u2, gm.grid_manager)
	var heal_once_ok: bool = is_equal_approx(pea.current_health - hp_pre, maxf(3.0, pea.max_effective_health * 0.02))
	u1.star_level = 3; u2.star_level = 3
	var spd_t3_no_stack: bool = is_equal_approx(EcoAuraCombatHelper.get_umbrella_speed_mult(pea), 1.0 / 1.08)
	var z: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z.setup(dr.call("get_zombie", "basic") as ZombieData); z.row = 2; z.custom_speed_mult = 0.0
	z.position = u1.position + Vector2(90.0, 0.0); gm.add_child(z)
	var z_hp0: float = z.current_health
	u1.on_hail_intercepted(u1.position)
	var counter_ok: bool = is_equal_approx(z_hp0 - z.current_health, 80.0)
	u1.star_level = 4
	gm.current_sun = 100
	u1.on_projectile_deflected(u1.position)
	u1.on_projectile_deflected(u1.position)
	var sun_icd_ok: bool = gm.current_sun == 110
	z.is_active = false; z.remove_from_group("zombies"); z.queue_free()
	_ok(r, is_equal_approx(bite_t1, 0.90) and is_equal_approx(bite_t2_no_stack, 0.82) and heal_once_ok and spd_t3_no_stack and counter_ok and sun_icd_ok,
		"P1U-4: 保护伞1阶减伤10%/2阶18%+缓回2%不叠加/3阶速+8%反击80/4阶格挡返10☀(1.5s冷)",
		"b1=%.2f b2=%.2f hl=%s s3=%s ct=%s sc=%s" % [bite_t1, bite_t2_no_stack, str(heal_once_ok), str(spd_t3_no_stack), str(counter_ok), str(sun_icd_ok)])
	await _cleanup_gm(r, gm)


static func _test_p1u_5_blover(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "blover"], "day_frontyard", "normal", 9305)
	var gm: GameManager = await _spawn_gm(r)
	var base_spd: float = float(StatPipeline.get_total_stats()["attack_speed_pct"])
	var bl: Blover = _spawn_plant(gm, "blover", 2, 2, 2) as Blover
	bl._trigger_wind_gust()
	var tw_spd_ok: bool = gm.environment_controller.has_tailwind_speed() and is_equal_approx(float(StatPipeline.get_total_stats()["attack_speed_pct"]), base_spd + 0.12)
	var z: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z.setup(dr.call("get_zombie", "basic") as ZombieData); z.row = 2; z.custom_speed_mult = 0.0
	z.position = gm.grid_manager.grid_to_world(2, 5); gm.add_child(z)
	bl.star_level = 3
	bl._trigger_wind_gust()
	var slow_t3_ok: bool = z.is_slowed and z.slow_timer >= 1.9
	z.is_active = false; z.remove_from_group("zombies"); z.queue_free()
	var cards: Array = gm.hud.get("plant_cards") as Array
	var pea_card: Node = cards[0] as Node
	var bl_card: Node = cards[2] as Node
	pea_card.call("set_cooldown", 10.0)
	bl_card.call("set_cooldown", 10.0)
	var pea_before: float = float(pea_card.get("cooldown_remaining"))
	var bl_before: float = float(bl_card.get("cooldown_remaining"))
	bl.star_level = 4
	bl._trigger_wind_gust()
	var cd_ok: bool = is_equal_approx(pea_before - float(pea_card.get("cooldown_remaining")), 2.0) and is_equal_approx(float(bl_card.get("cooldown_remaining")), bl_before)
	_ok(r, tw_spd_ok and slow_t3_ok and cd_ok,
		"P1U-5: 三叶草2阶顺风全队+12%速/3阶减速2s/4阶其余冷却卡槽缩冷2s",
		"tw=%s sl=%s cd=%s" % [str(tw_spd_ok), str(slow_t3_ok), str(cd_ok)])
	await _cleanup_gm(r, gm)


static func _test_p1u_6_growth_and_almanac(r: Node) -> void:
	var exp_ok: bool = (
		PlantGrowthService.get_exp_to_next(1, "peashooter") == 1
		and PlantGrowthService.get_exp_to_next(2, "peashooter") == 3
		and PlantGrowthService.get_exp_to_next(3, "peashooter") == 4
		and PlantGrowthService.get_pod_upgrade_cost(1, "peashooter") == 35
		and PlantGrowthService.get_pod_upgrade_cost(2, "peashooter") == 60
		and PlantGrowthService.get_pod_upgrade_cost(3, "peashooter") == 95
	)
	for uid in UtilityGrowthHelper.UTILITY_PLANT_IDS:
		if PlantGrowthService.get_exp_to_next(2, uid) != 2 or PlantGrowthService.get_exp_to_next(3, uid) != 3:
			exp_ok = false
		if PlantGrowthService.get_pod_upgrade_cost(1, uid) != 25 or PlantGrowthService.get_pod_upgrade_cost(2, uid) != 45 or PlantGrowthService.get_pod_upgrade_cost(3, uid) != 70:
			exp_ok = false
	var traits_ok: bool = true
	for pid in ["lily_pad", "flower_pot", "plantern", "umbrella_leaf", "blover"]:
		if PlantGrowthService.get_tier_trait(pid, 2).is_empty():
			traits_ok = false
	var alm: PlantAlmanacOverlay = PlantAlmanacOverlay.new()
	r.get_tree().root.add_child(alm)
	await r.get_tree().process_frame
	alm.select_plant("plantern")
	var base_no_dup: bool = not ("【2阶特性" in str(alm._detail_eco.text))
	alm.set_detail_tab("growth")
	var alm_ok: bool = base_no_dup and ("【2阶特性" in str(alm._detail_eco.text))
	alm.queue_free()
	await r.get_tree().process_frame
	_ok(r, exp_ok and traits_ok and alm_ok,
		"P1U-6: 功能卡1/2/3轻量经验与25/45/70G培养舱折扣(主C保持1/3/4与35/60/95G)/2阶特性与图鉴渲染",
		"exp=%s tr=%s alm=%s" % [str(exp_ok), str(traits_ok), str(alm_ok)])
