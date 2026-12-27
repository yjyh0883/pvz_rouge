extends RefCounted

## 平衡性调整 P0（立刻止血）自动化回归测试套件（通过 preload 从 test_runner.gd 调用）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- Q. 平衡方案 P0（立刻止血）专项回归 ----------")
	await _test_p0_1_text_code_parity(r)
	await _test_p0_2_caps_icds_and_unique_items(r)
	_test_p0_3_economy_and_gold(r)
	_test_p0_4_item_tags_and_warlord(r)
	_test_p0_5_chips_and_events(r)
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_p0_1_text_code_parity(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brotato_run", "gardener", "day_frontyard", "normal", 10101)
	var pea_pd: PlantData = dr.call("get_plant", "peashooter") as PlantData
	var spk_pd: PlantData = dr.call("get_plant", "spikeweed") as PlantData
	var pea_c4 := StatPipeline.get_plant_stat(pea_pd, "sun_cost", 4)
	var spk_c4 := StatPipeline.get_plant_stat(spk_pd, "sun_cost", 4)
	var myc: ItemData = dr.call("get_item", "mycelium_network") as ItemData
	var swarm_desc := str((BuildArchetypeService.ARCHETYPES["swarm"] as Dictionary)["loop_desc"])
	_ok(r, is_equal_approx(pea_c4, 50.0) and is_equal_approx(spk_c4, 75.0)
		and myc != null and not ("刷冷" in myc.description) and not ("刷" in swarm_desc),
		"P0-1: 豌豆4阶减至50☀(地刺保持75☀)且菌丝/菌潮文案移除未实装刷冷",
		"pea4=%.0f spk4=%.0f" % [pea_c4, spk_c4])
	await r.get_tree().process_frame


static func _test_p0_2_caps_icds_and_unique_items(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	rd.call("start_brotato_run", "frost_gunner", "day_frontyard", "normal", 10102)
	for iid in ["butter_jar", "butter_jar", "cryo_crystal", "cryo_crystal", "shatter_prism", "ricochet_pod", "ricochet_pod", "star_compass", "aegis_resonator", "aegis_resonator", "spiky_bark", "mycelium_network", "mycelium_network"]:
		(rd.get("owned_items") as Array).append(iid)
	TowerActConfig.apply_boss_relic(rd, "relic_butter_crown")
	TowerActConfig.apply_boss_relic(rd, "relic_barrage_storm")
	TowerActConfig.apply_boss_relic(rd, "relic_bastion_heart")
	for ch in BuildArchetypeService.BUILD_CHIPS:
		BuildArchetypeService.apply_mutator_chip(rd, ch as Dictionary)
		BuildArchetypeService.apply_mutator_chip(rd, ch as Dictionary)
	var prof := BuildArchetypeService.get_active_profile(rd)
	var caps_ok := (
		float(prof["butter_chance"]) <= 0.3801
		and float(prof["cc_vuln_pct"]) <= 0.8501
		and float(prof["thorns_hp_pct"]) <= 0.2001
		and float(prof["fortress_heal_pct"]) <= 0.1401
		and float(prof["extra_shot_chance"]) <= 0.5501
		and float(prof["crit_ricochet"]) <= 0.6501
		and float(prof["swarm_exec_pct"]) <= 0.3201
	)
	rd.call("start_brotato_run", "frost_gunner", "day_frontyard", "normal", 10103)
	rd.call("add_item", "shatter_prism")
	BuildCombatEngine.wave_cc_procs = 999
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var z_cc1 := z_ps.instantiate() as ZombieBase
	z_cc1.position = Vector2(900, 300); z_cc1.setup(dr.call("get_zombie", "basic") as ZombieData)
	var z_cc2 := z_ps.instantiate() as ZombieBase
	z_cc2.position = Vector2(910, 300); z_cc2.setup(dr.call("get_zombie", "basic") as ZombieData)
	var z_adj := z_ps.instantiate() as ZombieBase
	z_adj.position = Vector2(935, 300); z_adj.custom_hp_mult = 5.0
	z_adj.setup(dr.call("get_zombie", "basic") as ZombieData)
	tree.root.add_child(z_cc1); tree.root.add_child(z_cc2); tree.root.add_child(z_adj)
	await tree.process_frame
	z_cc1.apply_stun(1.8, "butter")
	z_cc2.apply_stun(1.8, "butter")
	var cc_mult_ok := BuildCombatEngine.get_cc_damage_mult(z_cc1, false) <= 2.1501
	var hp_0 := z_adj.current_health
	z_cc1.take_damage(z_cc1.current_health + 50.0, "ice")
	var hp_1 := z_adj.current_health
	z_cc2.take_damage(z_cc2.current_health + 50.0, "ice")
	var hp_2 := z_adj.current_health
	var shatter_icd_ok := hp_1 < hp_0 and is_equal_approx(hp_2, hp_1)
	for zv in [z_cc1, z_cc2, z_adj]:
		if is_instance_valid(zv): zv.queue_free()

	rd.call("start_brotato_run", "iron_fort", "day_frontyard", "normal", 10104)
	rd.call("add_item", "aegis_resonator")
	var tn_ps := load("res://scenes/plants/tall_nut.tscn") as PackedScene
	var tnut := tn_ps.instantiate() as WallNut
	tnut.setup(dr.call("get_plant", "tall_nut") as PlantData, 2, 0, 0)
	tnut.position = Vector2(500, 300)
	var z_att := z_ps.instantiate() as ZombieBase
	z_att.position = Vector2(540, 300); z_att.custom_hp_mult = 20.0
	z_att.setup(dr.call("get_zombie", "basic") as ZombieData)
	tree.root.add_child(tnut); tree.root.add_child(z_att)
	await tree.process_frame
	var eff_th := maxf(220.0, tnut.max_effective_health * 0.18)
	var first_hit := minf(eff_th * 0.70, tnut.max_effective_health * 0.5)
	tnut.take_damage(first_hit, z_att)
	var no_early_wave := (eff_th > 225.0) and (not tnut.has_meta("bastion_wave_icd_ms"))
	var hp_before_wave := tnut.current_health
	var second_hit := eff_th * 0.45
	tnut.take_damage(second_hit, z_att)
	var wave_fired := tnut.has_meta("bastion_wave_icd_ms") and tnut.current_health > hp_before_wave - second_hit
	var icd_t0 := int(tnut.get_meta("bastion_wave_icd_ms", -1))
	tnut.take_damage(eff_th + 100.0, z_att)
	var wave_icd_ok := int(tnut.get_meta("bastion_wave_icd_ms", -1)) == icd_t0
	tnut.queue_free(); z_att.queue_free()

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 10105)
	var it_butter := dr.call("get_item", "butter_jar") as ItemData
	var it_taco := dr.call("get_item", "dave_taco") as ItemData
	var it_heavy := dr.call("get_item", "heavy_pea") as ItemData
	var uniq_ok := (
		PostBattleLootHelper.can_offer_item(it_butter, ["butter_jar"]) == false
		and PostBattleLootHelper.can_offer_item(it_taco, ["dave_taco"]) == false
		and PostBattleLootHelper.can_offer_item(it_heavy, ["heavy_pea"]) == true
		and PostBattleLootHelper.can_offer_item(it_heavy, ["heavy_pea", "heavy_pea"]) == false
	)
	rd.call("add_item", "butter_jar"); rd.call("add_item", "dave_taco")
	var shop_no_dup := true
	for ri in range(12):
		var seen_u: Dictionary = {}
		for o in ShopService.roll_shop_offers(8, "day_frontyard", 5, 1.0, RunRngService.derive_rng(10105, "sh", ri)):
			if str(o.get("kind", "")) == "item":
				var iid := str(o.get("item_id", ""))
				if iid in ["butter_jar", "dave_taco"]: shop_no_dup = false
				if PostBattleLootHelper.is_unique_item(iid) and seen_u.has(iid): shop_no_dup = false
				seen_u[iid] = true
		for eo in PostBattleLootHelper.roll_elite_item_rewards(rd, 2, RunRngService.derive_rng(10105, "el", ri)):
			if str(eo.get("item_id", "")) in ["butter_jar", "dave_taco"]: shop_no_dup = false
	_ok(r, caps_ok and cc_mult_ok and shatter_icd_ok and no_early_wave and wave_fired and wave_icd_ok and uniq_ok and shop_no_dup,
		"P0-2: 流派上限/去重、1.5s反震与碎冰ICD、18%MaxHP阈值及唯一饰品禁重刷全部生效",
		"caps=%s cc=%s sh=%s wav=%s/%s/%s uniq=%s shop=%s" % [str(caps_ok), str(cc_mult_ok), str(shatter_icd_ok), str(no_early_wave), str(wave_fired), str(wave_icd_ok), str(uniq_ok), str(shop_no_dup)])
	await tree.process_frame


static func _test_p0_3_economy_and_gold(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 10106)
	var pea_pd := dr.call("get_plant", "peashooter") as PlantData
	var it_sun := dr.call("get_item", "sun_prism") as ItemData
	var price_cap_ok := (
		EconomyService.get_plant_offer_price(pea_pd, 1, 40) == EconomyService.get_plant_offer_price(pea_pd, 1, 100)
		and EconomyService.get_item_offer_price(it_sun, 40) == EconomyService.get_item_offer_price(it_sun, 100)
	)
	var norm_gold: Array[int] = []
	var boss_gold: Array[int] = []
	for act_i in [1, 2, 3]:
		for is_boss in [false, true]:
			rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 10106 + act_i)
			rd.set("current_act", act_i)
			var layers := rd.call("ensure_map_initialized") as Array
			var col_i := 7 if is_boss else 6
			var node := (layers[col_i] as Array)[0] as MapNode
			rd.call("select_pending_node", node)
			rd.set("current_wave", (act_i - 1) * 7 + col_i)
			rd.set("gold", 0); rd.set("wave_start_lives", 5); rd.set("wave_mowers_used", 0); rd.set("wave_yeti_gold", 0)
			rd.set("next_wave_mod", {"id": "boss"} if is_boss else {"id": "calm"})
			rd.set("next_env_hazard", {"id": "clear"})
			TowerActConfig.finalize_battle_settlement(rd, 4, 0)
			var tot := int(((rd.get("last_wave_settlement") as Dictionary).get("gold_settlement") as Dictionary).get("total_gold", 0))
			if is_boss: boss_gold.append(tot)
			else: norm_gold.append(tot)
	rd.call("add_item", "filler_piggy_bank")
	var act2_l1 := EconomyService.settle_wave_gold(8, {"id": "calm"}, {"id": "clear"}, 4, 5, 0, 0, 100, "normal", 0, 1)
	var act1_l1 := EconomyService.settle_wave_gold(1, {"id": "calm"}, {"id": "clear"}, 4, 5, 0, 0, 100, "normal", 0, 1)
	_ok(r, price_cap_ok and norm_gold == [53, 66, 80] and boss_gold == [111, 139, 167]
		and int(act2_l1["interest_gold"]) == 10 and int(act1_l1["interest_gold"]) == 0,
		"P0-3: 旅行物价1.85x封顶、三幕普通(53/66/80)与Boss(111/139/167)金币无双重缩放且A2首层持存钱罐保留利息",
		"n=%s b=%s i2=%d" % [str(norm_gold), str(boss_gold), int(act2_l1["interest_gold"])])


static func _test_p0_4_item_tags_and_warlord(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tags_le2 := true
	for it in dr.call("get_all_items"):
		var itd: ItemData = it as ItemData
		if (not itd.is_curse and not ItemPoolPolicy.is_filler(itd.item_id) and itd.synergy_tags.is_empty()) or itd.synergy_tags.size() > 2:
			tags_le2 = false
	rd.call("start_brain_run", "ocd", ["peashooter", "wallnut"], "day_frontyard", "normal", 10107)
	var c_empty := StatPipeline.get_tag_counts([], ["sun_prism", "gold_watering_can", "tree_wisdom_food"])
	var c_has_p := StatPipeline.get_tag_counts([{"plant_id": "sunflower", "star": 1}], ["sun_prism"])
	rd.call("start_brain_run", "warlord", ["snow_pea", "spikeweed", "wallnut"], "day_frontyard", "normal", 10108)
	var c_war := StatPipeline.get_tag_counts([{"plant_id": "sunflower", "star": 1}], ["sun_prism", "gold_watering_can"])
	_ok(r, tags_le2 and int(c_empty.get("producer", 0)) == 0 and int(c_has_p.get("producer", 0)) == 2 and int(c_war.get("producer", 0)) == 0,
		"P0-4: 全部饰品标签<=2、无对应植物不触发标签羁绊、warlord禁计producer羁绊",
		"le2=%s empty=%d has=%d war=%d" % [str(tags_le2), int(c_empty.get("producer", 0)), int(c_has_p.get("producer", 0)), int(c_war.get("producer", 0))])


static func _test_p0_5_chips_and_events(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var cannon_v := -1.0; var omni_v := -1.0
	for ch in ShopCatalog.LEVEL_UP_POOL:
		if str((ch as Dictionary)["title"]) == "超级阳光炮": cannon_v = float((ch as Dictionary)["val"])
		elif str((ch as Dictionary)["title"]) == "全能进化核心": omni_v = float((ch as Dictionary)["val"])
	var chips_ok := is_equal_approx(cannon_v, 0.30) and is_equal_approx(omni_v, 0.10)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 10109)
	rd.set("gold", 200)
	var pod1 := MapEventService.apply_plant_pick(rd, "upgrade_plant_tier_pick", 0, 1, -1)
	var g_after_1 := int(rd.get("gold"))
	rd.set("current_act", 2)
	var pod2 := MapEventService.apply_plant_pick(rd, "upgrade_plant_tier_pick", 0, 1, -1)
	var g_after_2 := int(rd.get("gold"))
	rd.set("current_act", 3)
	rd.set("gold", 80)
	var pod3_fail := MapEventService.apply_plant_pick(rd, "upgrade_plant_tier_pick", 0, 1, -1)
	var g_after_fail := int(rd.get("gold"))
	rd.set("gold", 100)
	var pod3_ok := MapEventService.apply_plant_pick(rd, "upgrade_plant_tier_pick", 0, 1, -1)
	var g_after_3 := int(rd.get("gold"))
	for _s in range(3):
		MapEventService.apply_plant_pick(rd, "upgrade_plant_tier_pick", 1, 1, 0)
	rd.set("gold", 50)
	var dmg_before := float((rd.get("stats") as Dictionary).get("damage_pct", 0.0))
	var pod_max := MapEventService.apply_plant_pick(rd, "upgrade_plant_tier_pick", -1, 1, -1)
	var dmg_after := float((rd.get("stats") as Dictionary).get("damage_pct", 0.0))
	var pod_ok := (
		bool(pod1["ok"]) and g_after_1 == 165
		and bool(pod2["ok"]) and g_after_2 == 105
		and (not bool(pod3_fail["ok"])) and g_after_fail == 80
		and bool(pod3_ok["ok"]) and g_after_3 == 5
		and bool(pod_max["ok"]) and int(rd.get("gold")) == 10 and is_equal_approx(dmg_after - dmg_before, 0.18)
	)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 10110)
	rd.set("run_lives", 1); var slots0 := int(rd.get("card_slots"))
	var ws_dis := MapEventService.get_event_for_run("seed_slot_workshop", rd)
	var dis_1 := bool(((ws_dis["choices"] as Array)[1] as Dictionary).get("disabled", false))
	MapEventService.apply_choice(rd, MapEventService.get_event("seed_slot_workshop"), 1)
	var guard_ok := dis_1 and int(rd.get("run_lives")) == 1 and int(rd.get("card_slots")) == slots0

	rd.set("run_lives", RunModifierHelper.get_max_lives(rd)); rd.set("gold", 0)
	var sun0 := int(rd.get("starting_sun_bonus"))
	MapEventService.apply_choice(rd, MapEventService.get_rest_event(rd), 0)
	var rest_ok := int(rd.get("gold")) == 25 and int(rd.get("starting_sun_bonus")) == sun0
	_ok(r, chips_ok and pod_ok and guard_ok and rest_ok,
		"P0-5: 芯片0.30/0.10、培养舱35/60/95G、工坊1血禁用且不掉血、休整满血仅+25G",
		"ch=%s pod=%s gd=%s rst=%s" % [str(chips_ok), str(pod_ok), str(guard_ok), str(rest_ok)])
