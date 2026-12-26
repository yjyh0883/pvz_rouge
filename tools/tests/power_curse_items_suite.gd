extends RefCounted

## 稀世爽剧饰品与 Boss 临终诅咒系统 V1 专项自动化验收（PC-1..PC-8）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- PC. 稀世爽剧饰品与 Boss 临终诅咒 V1 专项回归 ----------")
	await _test_resources_and_isolation(r)
	_test_pc1_gilded_metronome(r)
	_test_pc2_botanist_codex(r)
	await _test_pc3_overdrive_and_crown(r)
	await _test_pc4_reaper_and_supernova(r)
	await _test_pc6_all_five_curses(r)
	_test_pc7_pc8_boss_curse_and_coronation(r)
	_test_pc9_shop_and_treasure(r)
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_resources_and_isolation(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var rd: Node = r.get_node("/root/RunData")
	var all_ok := true
	for iid in PowerCurseItemEffects.POWER_ITEM_IDS:
		var it := dr.call("get_item", iid) as ItemData
		if it == null or it.is_curse or it.synergy_tags.size() != 2 or not ResourceLoader.exists(it.icon_path):
			all_ok = false
	for cid in PowerCurseItemEffects.CURSE_ITEM_IDS:
		var ct := dr.call("get_item", cid) as ItemData
		if ct == null or not ct.is_curse or not ct.synergy_tags.is_empty() or not ResourceLoader.exists(ct.icon_path):
			all_ok = false
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 8801)
	var pool_ok := true
	for ri in range(16):
		for o in ShopService.roll_shop_offers(12, "day_frontyard", 5, 1.0, RunRngService.derive_rng(8801, "sh", ri)):
			if str(o.get("kind", "")) == "item" and PowerCurseItemEffects.is_curse_id(str(o.get("item_id", ""))):
				pool_ok = false
		for eo in PostBattleLootHelper.roll_elite_item_rewards(rd, 3, RunRngService.derive_rng(8801, "el", ri)):
			if PowerCurseItemEffects.is_curse_id(str(eo.get("item_id", ""))):
				pool_ok = false
	_ok(r, all_ok and pool_ok, "PC-5: 6件稀世+5件诅咒资源合法且诅咒100%隔离出商店与精英池", "res=%s pool=%s" % [str(all_ok), str(pool_ok)])
	await r.get_tree().process_frame


static func _test_pc1_gilded_metronome(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 8802)
	rd.call("add_item", "gilded_metronome")
	PowerCurseItemEffects.reset_wave_counters(rd)
	rd.set("gold", 200)
	var b200 := float(PowerCurseItemEffects.get_stat_bonuses(rd)["attack_speed_pct"])
	rd.set("gold", 1000)
	var bcap := float(PowerCurseItemEffects.get_stat_bonuses(rd)["attack_speed_pct"])
	var dummy_p := ProjectileBase.new(); dummy_p.damage = 20.0
	var gold_hits := 0
	for i in range(5):
		if PowerCurseItemEffects.tag_shot_projectile(null, dummy_p, rd):
			gold_hits += 1
	var earned := 0
	for _j in range(40):
		earned += PowerCurseItemEffects.on_gold_bullet_hit(null, rd)
	dummy_p.queue_free()
	_ok(r, absf(b200 - 0.70) < 0.001 and absf(bcap - 1.40) < 0.001 and gold_hits == 1 and earned == 30,
		"PC-1: 黄金节拍器金币→攻速(+140%封顶)、第5发黄金弹与单战30G封顶",
		"b200=%.3f cap=%.3f gh=%d eg=%d" % [b200, bcap, gold_hits, earned])


static func _test_pc2_botanist_codex(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut", "snow_pea"], "day_frontyard", "normal", 8803)
	rd.call("add_item", "botanist_codex")
	var deck := rd.get("deck") as Array
	for i in range(3):
		(deck[i] as Dictionary)["star"] = 4
	var b := PowerCurseItemEffects.get_stat_bonuses(rd)
	var cd_m := PowerCurseItemEffects.get_card_cd_mult(rd)
	var pea_pd := dr.call("get_plant", "peashooter") as PlantData
	var c_sun := StatPipeline.get_plant_stat(pea_pd, "sun_cost", 1)
	var puff_pd := dr.call("get_plant", "puff_shroom") as PlantData
	var c_free := StatPipeline.get_plant_stat(puff_pd, "sun_cost", 1)
	var lily_pd := dr.call("get_plant", "lily_pad") as PlantData
	var c_min := StatPipeline.get_plant_stat(lily_pd, "sun_cost", 1)
	# 4张卡去重+24%，总星13阶->int(13/3)=4->-16% CD (0.84)；0费菇维持0，25费荷叶保底25
	_ok(r, absf(float(b["damage_pct"]) - 0.24) < 0.001 and absf(cd_m - 0.84) < 0.001 and c_sun <= 85.0 and c_free == 0.0 and c_min == 25.0,
		"PC-2: 植物学全书去重加伤、星阶减CD与3张4阶全卡-15☀(0费保持0、非0费保底25☀)",
		"dmg=%.2f cd=%.2f pea=%.0f puff=%.0f lily=%.0f" % [float(b["damage_pct"]), cd_m, c_sun, c_free, c_min])


static func _test_pc3_overdrive_and_crown(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 8804)
	var prism := dr.call("get_item", "overdrive_prism") as ItemData
	rd.call("acquire_item", prism)
	rd.call("apply_stat_deltas", {"crit_chance": 0.95}) # raw = 1.20 -> overflow = 0.20
	var ov := StatPipeline.get_crit_overflow()
	var dmg_b := PowerCurseItemEffects.get_overdrive_crit_dmg_bonus(ov)
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var z1 := z_ps.instantiate() as ZombieBase; z1.position = Vector2(700, 300); z1.custom_hp_mult = 5.0; z1.setup(dr.call("get_zombie", "basic") as ZombieData)
	var z2 := z_ps.instantiate() as ZombieBase; z2.position = Vector2(760, 300); z2.custom_hp_mult = 5.0; z2.setup(dr.call("get_zombie", "basic") as ZombieData)
	var proj := Node2D.new()
	tree.root.add_child(z1); tree.root.add_child(z2); tree.root.add_child(proj)
	await tree.process_frame
	var hp2_before := z2.current_health
	var spl := PowerCurseItemEffects.on_crit_overdrive(proj, z1, 100.0, ov)
	var spl_ok := spl and z2.current_health < hp2_before
	z1.queue_free(); z2.queue_free(); proj.queue_free()

	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 8805)
	rd.call("add_item", "collector_crown")
	rd.call("add_item", "sun_prism")
	rd.call("add_item", "curse_iron_carapace")
	rd.call("add_item", "curse_warlord_horn")
	(rd.get("boss_relics") as Array).append("relic_sun_crown")
	# score = 1 other + 1 relic + 2*2 curses = 6
	var cb := PowerCurseItemEffects.get_stat_bonuses(rd)
	var crown_ok := absf(float(cb["damage_pct"]) - 0.24) < 0.001 and absf(float(cb["attack_speed_pct"]) - 0.18) < 0.001 and absf(float(cb["plant_hp_pct"]) - 0.30) < 0.001
	_ok(r, absf(ov - 0.20) < 0.001 and absf(dmg_b - 0.50) < 0.001 and spl_ok and crown_ok,
		"PC-3: 溢爆光棱镜溢出转暴伤溅射与万宝博物冠诅咒双倍计入",
		"ov=%.2f db=%.2f spl=%s cr=%s" % [ov, dmg_b, str(spl_ok), str(crown_ok)])


static func _test_pc4_reaper_and_supernova(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 8806)
	rd.call("add_item", "reaper_sickle")
	PowerCurseItemEffects.reset_wave_counters(rd)
	BattleClock.reset()
	rd.set("total_zombies_killed", 2000)
	var rdmg := float(PowerCurseItemEffects.get_stat_bonuses(rd)["damage_pct"])
	var f1 := false
	for _i in range(3):
		f1 = PowerCurseItemEffects.on_zombie_killed(null, null, rd) or f1
	var f2 := false
	for _j in range(3):
		f2 = PowerCurseItemEffects.on_zombie_killed(null, null, rd) or f2
	var reaper_ok := absf(rdmg - 0.90) < 0.001 and f1 and (not f2) and PowerCurseItemEffects.is_reaper_frenzy_active()

	rd.call("add_item", "sun_supernova")
	var gm_scr := GDScript.new()
	gm_scr.source_code = "extends Node2D\nvar current_sun: int = 350\n"
	gm_scr.reload()
	var gm_dummy := Node2D.new()
	gm_dummy.set_script(gm_scr)
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var z_hi := z_ps.instantiate() as ZombieBase; z_hi.position = Vector2(820, 300); z_hi.custom_hp_mult = 10.0; z_hi.setup(dr.call("get_zombie", "basic") as ZombieData); z_hi.current_armor_health = 500.0
	var z_near := z_ps.instantiate() as ZombieBase; z_near.position = Vector2(880, 300); z_near.custom_hp_mult = 8.0; z_near.setup(dr.call("get_zombie", "basic") as ZombieData)
	var z_far := z_ps.instantiate() as ZombieBase; z_far.position = Vector2(1020, 300); z_far.custom_hp_mult = 8.0; z_far.setup(dr.call("get_zombie", "basic") as ZombieData)
	tree.root.add_child(gm_dummy); tree.root.add_child(z_hi); tree.root.add_child(z_near); tree.root.add_child(z_far)
	await tree.process_frame
	var hp0 := z_hi.current_health; var arm0 := z_hi.current_armor_health
	var near_hp := z_near.current_health; var far_hp := z_far.current_health
	var fired := PowerCurseItemEffects.on_sun_collected(gm_dummy, 100, rd)
	var exp_dmg := 180.0 * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)) * 0.60)
	var bypass_ok := is_equal_approx(z_hi.current_armor_health, arm0) and absf((hp0 - z_hi.current_health) - exp_dmg) < 0.5
	var aoe_ok := absf((near_hp - z_near.current_health) - exp_dmg) < 0.5 and is_equal_approx(z_far.current_health, far_hp)
	var blocked_icd := PowerCurseItemEffects.on_sun_collected(gm_dummy, 10, rd)
	var pool_kept := int(RunModifierHelper.get_mods(rd).get("supernova_pool", 0)) == 60
	BattleClock.advance_ms(850)
	var fired2 := PowerCurseItemEffects.on_sun_collected(gm_dummy, 10, rd)
	var nova_ok := fired == 1 and blocked_icd == 0 and pool_kept and bypass_ok and aoe_ok and fired2 == 1
	gm_dummy.queue_free(); z_hi.queue_free(); z_near.queue_free(); z_far.queue_free()
	_ok(r, reaper_ok and nova_ok, "PC-4: 狂宴收割镰+90%封顶与6s内置冷却、超新星聚阳核≥300☀降180真伤(60%伤加/0.8s冷却/留池)", "reaper=%s nova=%s f1=%d icd=%d pool=%s by=%s aoe=%s f2=%d" % [str(reaper_ok), str(nova_ok), fired, blocked_icd, str(pool_kept), str(bypass_ok), str(aoe_ok), fired2])


static func _test_pc6_all_five_curses(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 8807)
	for cid in PowerCurseItemEffects.CURSE_ITEM_IDS:
		rd.call("add_item", cid)
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var z_b := z_ps.instantiate() as ZombieBase; z_b.position = Vector2(800, 300); z_b.setup(dr.call("get_zombie", "basic") as ZombieData)
	tree.root.add_child(z_b)
	await tree.process_frame
	var armor_ok := absf(z_b.current_armor_health - 120.0) < 0.5 and absf(PowerCurseItemEffects.get_armor_hit_mult("normal", rd) - 0.85) < 0.001
	z_b.queue_free()
	var opts := RunMetaHelper.build_map_gen_opts(rd)
	var horn_ok := int(opts.get("extra_elites", 0)) >= 3
	rd.set("gold", 100)
	var tax := PowerCurseItemEffects.apply_tax_after_wave(rd)
	var tax_ok := PowerCurseItemEffects.get_start_sun_penalty(rd) == 50 and absf(PowerCurseItemEffects.get_shop_price_mult(rd) - 1.25) < 0.001 and tax == 12 and int(rd.get("gold")) == 88
	var shackle_ok := absf(PowerCurseItemEffects.get_card_cd_mult(rd) - 1.25) < 0.001 and absf(PowerCurseItemEffects.get_prep_delay_penalty(rd) - 2.5) < 0.001
	var w_plan := WeatherCatalog.build_node_weather_plan(1, 1, 0, "standard", "day", RunRngService.derive_rng(8807, "wc"), "normal")
	var eclipse_ok := (w_plan["timeline"] as Array).size() > 1 and absf(PowerCurseItemEffects.get_zombie_speed_mult(rd) - 1.15) < 0.001
	for phase: Dictionary in w_plan["timeline"]:
		eclipse_ok = eclipse_ok and (str(phase.get("primary", "clear")) in ["thunderstorm", "blizzard", "heatwave"] or (phase.get("primary") != "clear" and phase.get("overlay") == "dense_fog"))
	_ok(r, armor_ok and horn_ok and tax_ok and shackle_ok and eclipse_ok,
		"PC-6: 5道诅咒核心效果全通(骨甲120/精英+3/扣税12%/CD+25%/禁晴朗)",
		"arm=%s horn=%s tax=%s sh=%s ec=%s" % [str(armor_ok), str(horn_ok), str(tax_ok), str(shackle_ok), str(eclipse_ok)])


static func _test_pc7_pc8_boss_curse_and_coronation(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 8808)
	var norm_off := not BossCurseService.should_apply_boss_curse(rd) and BossCurseService.can_shop_purify(rd)
	rd.set("difficulty_id", "hard")
	var hard_res := BossCurseService.apply_post_boss_transition(rd, "a3_baiguling_lord", RunRngService.derive_rng(8808, "hc"))
	var hard_ok := bool(hard_res["applied"]) and str(hard_res["curse_id"]) == "curse_tax_collector" and BossCurseService.can_shop_purify(rd)
	var cor_hard := BossCurseService.compute_coronation_reward(rd)
	rd.set("difficulty_id", "nightmare")
	var nm_cor := BossCurseService.compute_coronation_reward(rd)
	var nm_res := BossCurseService.apply_post_boss_transition(rd, "a3_baiguling_lord", RunRngService.derive_rng(8808, "nm"))
	var nm_ok := (not BossCurseService.can_shop_purify(rd)) and int(nm_cor["gold"]) == 120 and bool(nm_res["applied"]) and str(nm_res["curse_id"]) != "curse_tax_collector"
	var pact_txt := BossCurseService.apply_black_market_pact(rd, RunRngService.derive_rng(8808, "pk"))
	var purified := BossCurseService.purify_curse(rd, "curse_tax_collector")
	_ok(r, norm_off and hard_ok and int(cor_hard["gold"]) == 60 and nm_ok and purified == "curse_tax_collector" and pact_txt != "",
		"PC-7/8: Boss临终诅咒难度门控、防重映射、噩梦禁商净化、双倍加冕与黑市契约",
		"norm=%s hard=%s nm=%s pur=%s" % [str(norm_off), str(hard_ok), str(nm_ok), purified])


static func _test_pc9_shop_and_treasure(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "hard", 8809)
	rd.call("add_item", "curse_tax_collector")
	rd.set("gold", 100)
	var fixture := GDScript.new()
	fixture.source_code = "extends Node\nvar current_offers: Array = []\nfunc _refresh_all() -> void: pass\n"
	fixture.reload()
	var shop := Node.new(); shop.set_script(fixture); r.add_child(shop)
	BossCurseShopPanel._pay(shop, rd, "curse_tax_collector")
	var paid_ok := int(rd.get("gold")) == 40 and "curse_tax_collector" not in (rd.get("owned_items") as Array)
	rd.call("add_item", "curse_frost_shackle")
	rd.set("difficulty_id", "nightmare")
	BossCurseShopPanel._pay(shop, rd, "curse_frost_shackle")
	var blocked_ok := int(rd.get("gold")) == 40 and "curse_frost_shackle" in (rd.get("owned_items") as Array)
	RunModifierHelper.set_mod(rd, "coronation_rare_guaranteed", true)
	var event := MapEventService.get_treasure_event(rd)
	var choice: Dictionary = (event["choices"] as Array)[1]
	var item_id := str(choice.get("item_id", ""))
	MapEventService.apply_choice(rd, event, 1)
	var gift_ok := item_id in PowerCurseItemEffects.POWER_ITEM_IDS and item_id in (rd.get("owned_items") as Array) and BossCurseService.get_pending_treasure_power(rd) == null
	shop.free()
	_ok(r, paid_ok and blocked_ok and gift_ok, "PC-9: 付费净化仅限非噩梦且确实扣 60G；秘藏兑现加冕仅一次")
