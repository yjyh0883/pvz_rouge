extends RefCounted
class_name BalanceRoundFourP1Test

## 第四轮平衡 P1（核心数值与商店成型调整）专项回归测试


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


static func run(r: Node) -> void:
	print("\n---------- X. 第四轮平衡 P1 专项回归 ----------")
	await _test_newspaper_retune_and_rotation(r)
	await _test_curve_and_act_boss_panels(r)
	await _test_plant_buffs_and_extra_shots(r)
	_test_shop_guaranteed_slot_and_weights(r)
	RunData.reset_run()
	BuildCombatEngine.reset_wave_counters()
	await r.get_tree().process_frame


static func _test_newspaper_retune_and_rotation(r: Node) -> void:
	var zd: ZombieData = DataRegistry.get_zombie("newspaper")
	var ps: PackedScene = load("res://scenes/zombies/newspaper.tscn") as PackedScene
	var host := Node2D.new()
	r.get_tree().root.add_child(host)
	var np_z := ps.instantiate() as ZombieBase
	np_z.position = Vector2(900, 300)
	np_z.setup(zd)
	np_z.set_process(false)
	host.add_child(np_z)
	await r.get_tree().process_frame

	np_z.take_damage(260.0, "normal")
	var pause_ok: bool = is_equal_approx(float(np_z.trait_state.get("lost_paper_timer", 0.0)), 0.65)
	var hp0: float = np_z.current_health
	np_z.take_damage(100.0, "normal")
	var dr_ok: bool = is_equal_approx(hp0 - np_z.current_health, 75.0)
	ZombieTraits.process_special_state(np_z, 0.7)
	var eff_spd: float = np_z.speed * np_z.speed_factors.get_product()
	var eff_dps: float = (zd.attack_damage * ZombieNewspaperTraits.get_bite_damage_mult(np_z)) / maxf(0.01, ZombieTraits.get_bite_cooldown(np_z))
	var eff_slow: float = ZombieTraits.adjust_slow_amount(np_z, 0.5)
	var stats_ok: bool = pause_ok and dr_ok and is_equal_approx(eff_spd, 21.0 * 1.60 * 1.65) and is_equal_approx(eff_dps, 350.0) and is_equal_approx(eff_slow, 0.40)

	var pool_in: Array = [zd, DataRegistry.get_zombie("basic")]
	var f6_pool: Array = TowerActConfig.filter_act_zombie_pool(pool_in, 1, 6, "day", false)
	var f7_pool: Array = TowerActConfig.filter_act_zombie_pool(pool_in, 1, 7, "day", false)
	var has_np := func(arr: Array) -> bool:
		for z_v in arr:
			if z_v is ZombieData and (z_v as ZombieData).zombie_id == "newspaper":
				return true
		return false
	var act1_gate_ok: bool = (not has_np.call(f6_pool)) and has_np.call(f7_pool)

	var caps := {}
	for col_i in [3, 4, 5]:
		var nd := MapNode.new()
		nd.act_index = 3; nd.col = col_i; nd.node_type = MapNode.NodeType.ELITE
		BossRosterCatalog.append_elite_entries(nd, 3, {"extra": "cones"})
		for e in nd.spawn_entries:
			if bool(e.get("elite_captain", false)):
				caps[str(e.get("id", ""))] = true
	var rot_ok: bool = caps.has("newspaper") and caps.has("bucket") and caps.has("frost_bucket")

	host.queue_free()
	await r.get_tree().process_frame
	_ok(r, stats_ok and act1_gate_ok and rot_ok,
		"R4-P1-1: 读报狂暴回调(350 DPS/2.64x/20%抗减速/0.65s+25%减伤)、A1 F7解禁、A3精英队长轮换",
		"stats=%s(spd=%.2f,dps=%.1f,slow=%.2f) gate=%s rot=%s" % [str(stats_ok), eff_spd, eff_dps, eff_slow, str(act1_gate_ok), str(caps.keys())])


static func _test_curve_and_act_boss_panels(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 64102)
	RunData.ensure_map_initialized()
	var theme: ThemeData = DataRegistry.get_theme("day_frontyard")
	var sp := ZombieSpawner.new()
	r.add_child(sp)
	await r.get_tree().process_frame

	RunData.current_act = 3
	var x3: float = BalanceCurveService.get_progress_floor(36) - 1.0
	var expected_mob: float = float(TowerActConfig.get_act(3)["hp_mult"]) * (1.0 + 0.085 * x3 + 0.0038 * x3 * x3)
	sp.start_node_wave(36, theme, {"id": "boss"}, [{"id": "basic"}])
	var mob_curve_ok: bool = is_equal_approx(sp.hp_mult, expected_mob)

	var a1_map: Array = MapGenerator.generate_run_map("day_frontyard", 64102, "normal", 1)
	var a2_map: Array = MapGenerator.generate_run_map("day_frontyard", 64102, "normal", 2)
	var a3_map: Array = MapGenerator.generate_run_map("day_frontyard", 64102, "normal", 3)
	var b1_n: MapNode = a1_map[12][0] as MapNode
	var b2_n: MapNode = a2_map[12][0] as MapNode
	var b3_n: MapNode = a3_map[12][0] as MapNode
	var waves_ok: bool = b1_n.sub_waves == 3 and b2_n.sub_waves == 3 and b3_n.sub_waves == 7

	var check_boss_ehp := func(act_i: int, nd: MapNode) -> float:
		RunData.current_act = act_i
		RunData.next_wave_mod = nd.wave_mod.duplicate(true)
		var entry: Dictionary = {}
		for e in nd.spawn_entries:
			if bool(e.get("boss", false)):
				entry = e.duplicate(true)
				break
		if entry.is_empty():
			return -1.0
		sp.start_node_wave(nd.wave_num, theme, nd.wave_mod, [entry])
		sp._spawn_from_entry(entry)
		var ehp := -1.0
		for ch in r.get_children():
			if ch is ZombieBase and (ch as ZombieBase).is_boss:
				var zb := ch as ZombieBase
				ehp = zb.current_health + zb.current_armor_health
				zb.queue_free()
		return ehp

	var ehp1: float = check_boss_ehp.call(1, b1_n)
	var ehp2: float = check_boss_ehp.call(2, b2_n)
	var ehp3: float = check_boss_ehp.call(3, b3_n)
	var b3_id: String = str(b3_n.wave_mod.get("boss_id", ""))
	var target3: float = 30000.0 if b3_id == "red_eye_tyrant" else (26000.0 if b3_id == "baiguling_lord" else 28000.0)
	var abs3_ok: bool = bool(b3_n.wave_mod.get("absolute_base_stats", false))
	var ehp_ok: bool = absf(ehp1 - 4000.0) < 2.0 and absf(ehp2 - 11000.0) < 2.0 and absf(ehp3 - target3) < 2.0 and abs3_ok

	sp.is_spawning = false; sp.spawn_queue.clear()
	sp.queue_free()
	await r.get_tree().process_frame
	_ok(r, mob_curve_ok and waves_ok and ehp_ok,
		"R4-P1-2: 二次成长0.0038、首领战随从取消1.18、F12=4k/F24=11k/F36=26k|30k且F36为7波",
		"mob=%s waves=%s ehp=%.0f/%.0f/%.0f(%s->%.0f) abs3=%s" % [str(mob_curve_ok), str(waves_ok), ehp1, ehp2, ehp3, b3_id, target3, str(abs3_ok)])


static func _test_plant_buffs_and_extra_shots(r: Node) -> void:
	var ch_pd: PlantData = DataRegistry.get_plant("chomper")
	var cat_pd: PlantData = DataRegistry.get_plant("cattail")
	var cob_pd: PlantData = DataRegistry.get_plant("cob_cannon")
	var res_ok: bool = (
		is_equal_approx(ch_pd.attack_cooldown, 24.0)
		and cat_pd.sun_cost == 200 and is_equal_approx(cat_pd.cooldown_time, 35.0) and is_equal_approx(cat_pd.attack_damage, 25.0)
		and cob_pd.sun_cost == 425 and is_equal_approx(cob_pd.max_health, 500.0)
	)

	var host := Node2D.new()
	r.get_tree().root.add_child(host)
	var ch_dr_ok := true
	var expected_taken := {1: 60.0, 3: 55.0, 4: 50.0}
	for tier: int in [1, 3, 4]:
		var chomp := (load("res://scenes/plants/chomper.tscn") as PackedScene).instantiate() as Chomper
		chomp.setup(ch_pd, tier, 0, 0)
		chomp.set_process(false)
		host.add_child(chomp)
		var hp0: float = chomp.current_health
		chomp.is_chewing = true
		chomp.take_damage(100.0, null)
		if not is_equal_approx(hp0 - chomp.current_health, float(expected_taken[tier])):
			ch_dr_ok = false
		chomp.queue_free()

	# Extra-shot synergy test for Cattail and Kernel-pult (high chance via gardener + items).
	RunData.start_brain_run("gardener", ["cattail", "kernel_pult"], "day_frontyard", "normal", 64103)
	RunData.add_item("ricochet_pod")
	RunData.add_item("relic_barrage_storm")
	RunData.add_item("star_compass")
	var z_ps := load("res://scenes/zombies/bucket.tscn") as PackedScene
	var z_t := z_ps.instantiate() as ZombieBase
	z_t.row = 2; z_t.position = Vector2(900, 360); z_t.custom_hp_mult = 50.0; z_t.custom_speed_mult = 0.0
	z_t.setup(DataRegistry.get_zombie("bucket")); z_t.set_process(false); host.add_child(z_t)

	var cat := (load("res://scenes/plants/cattail.tscn") as PackedScene).instantiate() as Cattail
	cat.grid_pos = Vector2i(1, 2); cat.position = Vector2(360, 360)
	cat.setup(cat_pd, 1, 0, 0); cat.set_process(false); host.add_child(cat)
	var kp := (load("res://scenes/plants/kernel_pult.tscn") as PackedScene).instantiate() as LobPult
	kp.grid_pos = Vector2i(2, 2); kp.position = Vector2(460, 360)
	kp.setup(DataRegistry.get_plant("kernel_pult"), 1, 0, 0); kp.set_process(false); host.add_child(kp)
	await r.get_tree().process_frame

	seed(64103)
	for _i in range(12):
		cat._attack_pending = true
		cat._attack_fallback_t = 0.0
		cat._attack_process(0.02)
		kp._fire_lob_volley()
	await r.get_tree().create_timer(0.55).timeout

	var spike_n := 0
	var lob_n := 0
	for ch in host.get_children():
		if ch is CattailSpike:
			spike_n += 1
		elif ch is ProjectileBase:
			lob_n += 1
	var extra_ok: bool = spike_n > 12 and lob_n > 12

	host.queue_free()
	await r.get_tree().process_frame
	_ok(r, res_ok and ch_dr_ok and extra_ok,
		"R4-P1-3: 大嘴花24s+40/45/50%减伤、猫尾草200☀/35s/25伤+齐射、玉米投手齐射、加农炮425☀/500HP",
		"res=%s chdr=%s spike=%d/12 lob=%d/12" % [str(res_ok), str(ch_dr_ok), spike_n, lob_n])


static func _test_shop_guaranteed_slot_and_weights(r: Node) -> void:
	var all_have_item := true
	for s_i in range(30):
		RunData.start_brain_run("ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 64200 + s_i)
		var offers: Array[Dictionary] = ShopService.roll_shop_offers(5, "day_frontyard", 4)
		var has_item := false
		for o in offers:
			if str(o.get("kind", "")) == "item":
				has_item = true
				break
		if not has_item:
			all_have_item = false
			break

	var it_fog: ItemData = DataRegistry.get_item("mist_lantern_charm")
	var it_core: ItemData = ItemData.new()
	it_core.item_id = "test_core_syn"
	it_core.synergy_tags.assign(["shooter"])
	var w_match: float = ShopWeightHelper.get_item_weight(it_fog, false, false, 0.35, ["fog"], [])
	var w_miss: float = ShopWeightHelper.get_item_weight(it_fog, false, false, 0.35, ["heat"], [])
	var w_core: float = ShopWeightHelper.get_item_weight(it_core, false, true, 0.35, [], [])
	var w_syn: float = ShopWeightHelper.get_item_weight(it_core, false, false, 0.35, [], ["shooter"])
	var w_cap: float = ShopWeightHelper.get_item_weight(it_core, false, true, 0.35, [], ["shooter"])
	var weights_ok: bool = (
		is_equal_approx(w_match, 1.50)
		and is_equal_approx(w_miss, 0.50)
		and is_equal_approx(w_core, 2.00)
		and is_equal_approx(w_syn, 1.45)
		and is_equal_approx(w_cap, 2.40)
	)
	_ok(r, all_have_item and weights_ok,
		"R4-P1-4: 商店30种子均至少1件饰品且动态权重(环境1.5/0.5、核心2.00、羁绊1.45、上限2.40)准确",
		"has_item=%s w=%.2f/%.2f/%.2f/%.2f/%.2f" % [str(all_have_item), w_match, w_miss, w_core, w_syn, w_cap])
