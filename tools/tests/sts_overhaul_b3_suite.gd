extends RefCounted
class_name StsOverhaulB3Suite

## 杀戮尖塔化改造 Batch 3 综合验收测试套件（StatPipeline 加法并桶 + 6x-8x Boss 血量 + 单轨 A0-A15 + 休闲隔离）


static func _ok(r: Node, cond: bool, name: String, detail: String = "") -> void:
	r.call("_ok", cond, name, detail)


static func run(r: Node) -> void:
	print("\n---------- 杀戮尖塔化改造 Batch 3 综合验收 ----------")
	_test_b3_additive_damage_and_soft_cap(r)
	await _test_b3_boss_ehp_and_soft_counter(r)
	await _test_b3_single_track_ascension_and_casual(r)
	await _test_b3_difficulty_overlay_stepper(r)


static func _test_b3_additive_damage_and_soft_cap(r: Node) -> void:
	var c1: float = StatPipeline.apply_damage_soft_cap(1.50)
	var c2: float = StatPipeline.apply_damage_soft_cap(3.00)
	var c3: float = StatPipeline.apply_damage_soft_cap(10.0)
	var cap_ok: bool = is_equal_approx(c1, 1.50) and is_equal_approx(c2, 2.25) and c2 > c1 and c3 > c2 and c3 < 3.0

	# Additive instead of multiplicative stacking
	var add_m: float = StatPipeline.compute_additive_damage_mult(0.50, 1.25, 1.20, 1.15, 1.0, false)
	var add_ok: bool = is_equal_approx(add_m, 1.0 + 1.10) # 0.50 + 0.25 + 0.20 + 0.15 = 1.10

	# God-roll vs Normal Act 3 single-plant ratio compressed <= 2.8x
	var dr: Node = r.get_node("/root/DataRegistry")
	var rd: Node = r.get_node("/root/RunData")
	var pd: PlantData = dr.call("get_plant", "peashooter") as PlantData
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9301)
	rd.call("apply_stat_deltas", {"damage_pct": 0.80})
	var normal_dmg: float = StatPipeline.get_plant_stat(pd, "attack_damage", 3, TerrainRule.TerrainType.GRASS, 0)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9302)
	rd.call("apply_stat_deltas", {"damage_pct": 3.20})
	var god_dmg: float = StatPipeline.get_plant_stat(pd, "attack_damage", 4, TerrainRule.TerrainType.POWER_TILE, 0)
	var ratio: float = god_dmg / maxf(1.0, normal_dmg)
	_ok(r, cap_ok and add_ok and ratio <= 2.8, "B3-1: StatPipeline 通用增伤加法并桶、+150% 软上限且同幕方差 <=2.8x", "c1=%.2f c2=%.2f add=%.2f ratio=%.2fx" % [c1, c2, add_m, ratio])


static func _test_b3_boss_ehp_and_soft_counter(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var rd: Node = r.get_node("/root/RunData")
	var th: ThemeData = dr.call("get_theme", "day_frontyard") as ThemeData
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9310)
	rd.call("ensure_map_initialized")
	var sp: ZombieSpawner = ZombieSpawner.new()
	r.add_child(sp)
	await r.get_tree().process_frame
	var ehps: Dictionary = {}
	for act_i: int in [1, 2, 3]:
		var m: Array = MapGenerator.generate_run_map("day_frontyard", 9310, "normal", act_i)
		var nd: MapNode = (m[12] as Array)[0] as MapNode
		rd.set("current_act", act_i)
		rd.set("next_wave_mod", nd.wave_mod.duplicate(true))
		var b_entry: Dictionary = {}
		for e: Variant in nd.spawn_entries:
			if bool((e as Dictionary).get("boss", false)):
				b_entry = (e as Dictionary).duplicate(true); break
		sp.start_node_wave(nd.wave_num, th, nd.wave_mod, [b_entry])
		sp._spawn_from_entry(b_entry)
		for ch: Node in r.get_children():
			if ch is ZombieBase and (ch as ZombieBase).is_boss:
				var zb: ZombieBase = ch as ZombieBase
				ehps[act_i] = zb.current_health + zb.current_armor_health
				zb.queue_free()
	var e1: float = float(ehps.get(1, 0.0))
	var e2: float = float(ehps.get(2, 0.0))
	var e3: float = float(ehps.get(3, 0.0))
	var span: float = e3 / maxf(1.0, e1)
	var curve_ok: bool = absf(e1 - 4000.0) < 2.0 and absf(e2 - 11000.0) < 2.0 and e3 >= 26000.0 and e3 <= 30000.0 and span >= 6.0 and span <= 8.0

	# Mob curve matches DeckAdvisor within 1% and Act 3 L11 is 5.5x..7.5x
	var m3: Array = MapGenerator.generate_run_map("day_frontyard", 9310, "normal", 3)
	var n33: MapNode = (m3[11] as Array)[0] as MapNode
	n33.node_type = MapNode.NodeType.BATTLE; n33.wave_mod = {"id": "calm"}
	rd.set("current_act", 3)
	sp.start_node_wave(n33.wave_num, th, n33.wave_mod, [{"id": "basic"}])
	var sp_hp: float = sp.hp_mult
	var adv_m: float = DeckAdvisor.estimate_zombie_hp_mult("basic", false, n33.wave_num, n33, "normal")
	var mob_ok: bool = absf(adv_m - sp_hp) <= sp_hp * 0.01 and sp_hp >= 5.5 and sp_hp <= 7.5
	sp.is_spawning = false; sp.spawn_queue.clear(); sp.queue_free()

	# Act 3 Boss soft flat threshold (chip reduced but never 0; heavy >= 35 unreduced)
	var lord_ps: PackedScene = load("res://scenes/zombies/baiguling_lord.tscn") as PackedScene
	var lord: ZombieBase = lord_ps.instantiate() as ZombieBase
	lord.is_boss = true
	lord.setup(dr.call("get_zombie", "baiguling_lord") as ZombieData)
	var chip: float = EarlyBossCombat.adjust_incoming(lord, 20.0)
	var heavy: float = EarlyBossCombat.adjust_incoming(lord, 60.0)
	var soft_ok: bool = chip > 0.0 and chip < 20.0 and is_equal_approx(chip, 14.0) and is_equal_approx(heavy, 60.0)
	lord.free()
	await r.get_tree().process_frame
	_ok(r, curve_ok and mob_ok and soft_ok, "B3-2: 三幕 Boss 血量锚定 6x-8x(4k/11k/26k-30k)、小怪曲线同步且 Act3 软减伤不硬锁", "ehp=%.0f/%.0f/%.0f(%.2fx) mob=%.2f/%.2f soft=%.1f/%.1f c=%s m=%s s=%s" % [e1, e2, e3, span, sp_hp, adv_m, chip, heavy, curve_ok, mob_ok, soft_ok])


static func _test_b3_single_track_ascension_and_casual(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tiers_ok: bool = AscensionConfig.MAX_ASCENSION == 15
	for i: int in range(1, 16):
		var t: Dictionary = AscensionConfig.get_tier(i)
		if str(t.get("name", "")) == "" or str(t.get("desc", "")) == "":
			tiers_ok = false

	# Single-track numeric progression on "normal", zero double-dipping on legacy "hard"/"nightmare"
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9320)
	AscensionConfig.apply_run_start(rd, 0)
	var hp0: float = AscensionConfig.get_enemy_hp_mult(rd, false, false)
	AscensionConfig.apply_run_start(rd, 7)
	var hp7: float = AscensionConfig.get_enemy_hp_mult(rd, false, false)
	AscensionConfig.apply_run_start(rd, 12)
	var hp12: float = AscensionConfig.get_enemy_hp_mult(rd, false, false)
	var spd14: float = 0.0
	AscensionConfig.apply_run_start(rd, 14)
	spd14 = AscensionConfig.get_enemy_speed_mult(rd)
	var hp15_boss: float = 0.0
	AscensionConfig.apply_run_start(rd, 15)
	hp15_boss = AscensionConfig.get_enemy_hp_mult(rd, false, true)
	var mono_ok: bool = is_equal_approx(hp0, 1.0) and hp7 > hp0 and hp12 > hp7 and hp15_boss > hp12 and spd14 > 1.11 and AscensionConfig.get_start_sun_delta(rd) == -25 and int(rd.get("run_lives")) <= 3 and is_equal_approx(AscensionConfig.get_shop_price_mult(rd), 1.10)

	# Legacy hard/nightmare does NOT double-dip numeric scaling
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "hard", 9321)
	AscensionConfig.apply_run_start(rd, 15)
	var no_dd_ok: bool = is_equal_approx(AscensionConfig.get_enemy_hp_mult(rd, true, true), 1.0) and AscensionConfig.get_start_sun_delta(rd) == 0 and is_equal_approx(AscensionConfig.get_shop_price_mult(rd), 1.0) and AscensionConfig.get_elite_cc_shield_charges(rd) == 1

	# A11 enables Act 1 col>=2 potions
	var a1_n: MapNode = MapNode.new(); a1_n.act_index = 1; a1_n.col = 2; a1_n.node_type = MapNode.NodeType.BATTLE; a1_n.time_of_day = "day"; a1_n.terrain_preset = "standard"
	var pot_ok: bool = (not LawnPotionService.should_spawn_for_node(a1_n, 5)) and LawnPotionService.should_spawn_for_node(a1_n, 11)

	# A9 CC shield absorbs first stun and lets second stun land
	var zb: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	zb.setup(dr.call("get_zombie", "basic") as ZombieData)
	zb.set_meta("asc_cc_shield", 1)
	var s1: bool = BuildCombatEngine.apply_stun_to_zombie(zb, 1.0, "butter")
	var s2: bool = BuildCombatEngine.apply_stun_to_zombie(zb, 1.0, "butter")
	var sh_ok: bool = (not s1) and s2 and int(zb.get_meta("asc_cc_shield", 0)) == 0
	zb.free()

	# A6 places 2 opening graves on non-first combat node
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9322)
	AscensionConfig.apply_run_start(rd, 6)
	var gm: GameManager = (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.get_tree().root.add_child(gm)
	await r.get_tree().process_frame
	var placed_g: int = AscensionConfig.apply_battle_start(gm, rd, a1_n)
	await r.call("_free_game", gm)

	# Casual mode forces A0 and never unlocks Ascension
	var prev_unl: int = MetaProgressionService.get_unlocked_ascension()
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "casual", 9323)
	AscensionConfig.apply_run_start(rd, 10)
	var cas_forced: bool = AscensionConfig.get_level(rd) == 0
	MetaProgressionService.record_run_end(true, rd)
	var cas_no_unl: bool = MetaProgressionService.get_unlocked_ascension() == prev_unl

	_ok(r, tiers_ok and mono_ok and no_dd_ok and pot_ok and sh_ok and placed_g == 2 and cas_forced and cas_no_unl,
		"B3-3: 单轨 A0-A15 全规则、无双倍叠加、A6墓碑/A9免控盾/A11药水与休闲隔离生效",
		"t=%s m=%s dd=%s p=%s sh=%s g=%d cas=%s/%s" % [tiers_ok, mono_ok, no_dd_ok, pot_ok, sh_ok, placed_g, cas_forced, cas_no_unl])


static func _test_b3_difficulty_overlay_stepper(r: Node) -> void:
	var host: Control = Control.new()
	r.get_tree().root.add_child(host)
	var confirmed: Dictionary = {"asc": -1}
	var ov: DifficultySelectOverlay = DifficultySelectOverlay.open(host, "normal", "ocd", func(_d: String) -> void: pass, 3, func(a: int) -> void: confirmed["asc"] = a)
	await r.get_tree().process_frame
	var has_bar: bool = ov.find_child("AscensionStepperBar", true, false) != null
	ov.set_preview_asc(6)
	var step_ok: bool = ov.preview_asc == 6
	ov.preview_tier("casual")
	var cas_lock_ok: bool = ov.preview_asc == 0
	ov.preview_tier("normal")
	ov.set_preview_asc(4)
	ov.confirm_tier("normal")
	await r.get_tree().process_frame
	host.queue_free()
	await r.get_tree().process_frame
	_ok(r, has_bar and step_ok and cas_lock_ok and int(confirmed["asc"]) == 4, "B3-4: 独立难度页挂载 A0-A15 进阶步进条并联动休闲锁止", "bar=%s step=%s cas=%s asc=%d" % [has_bar, step_ok, cas_lock_ok, int(confirmed["asc"])])
