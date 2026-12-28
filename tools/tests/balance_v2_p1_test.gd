extends RefCounted
class_name BalanceV2P1Test

## V2 P1 止血调参回归测试（香炉、引信盒、锐利尖刺、三线射手、棱镜/露珠文案、花瓣/金杯、雪人递减、利息剥离、守财奴×阳能1.9×上限）


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- T. V2 P1 止血调参专项回归 ----------")
	await _test_v2_p1_1_items_and_threepeater(r)
	await _test_v2_p1_2_boss_relics(r)
	await _test_v2_p1_3_yeti_act_diminishing(r)
	await _test_v2_p1_4_interest_decoupling(r)
	await _test_v2_p1_5_miser_solar_cap(r)
	EconomyService.reset_wave_yeti_kills()
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame


static func _test_v2_p1_1_items_and_threepeater(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var sc_it := dr.call("get_item", "spore_censer") as ItemData
	var pn_it := dr.call("get_item", "pressure_nozzle") as ItemData
	var bd_it := dr.call("get_item", "blast_detonator") as ItemData
	var st_it := dr.call("get_item", "sharp_thorns") as ItemData
	var sp_it := dr.call("get_item", "sun_prism") as ItemData
	var nd_it := dr.call("get_item", "night_dew") as ItemData
	var tp_pd := dr.call("get_plant", "threepeater") as PlantData

	var items_meta_ok := (
		sc_it != null and is_equal_approx(float(sc_it.stat_mods.get("attack_speed_pct", 0.0)), 0.08)
		and is_equal_approx(float(BuildArchetypeService.ITEM_MECHANICS["spore_censer"]["swarm_spd_per_plant"]), 0.010)
		and bd_it != null and is_equal_approx(float(bd_it.stat_mods.get("damage_pct", 0.0)), 0.06)
		and st_it != null and is_equal_approx(float(st_it.stat_mods.get("damage_pct", 0.0)), 0.10)
		and is_equal_approx(float(st_it.stat_mods.get("plant_hp_pct", 0.0)), -0.08)
		and not st_it.stat_mods.has("harvesting")
		and sp_it != null and sp_it.description.contains("每100☀伤+4%")
		and nd_it != null and nd_it.description.contains("每株+1.5%速")
		and tp_pd != null and is_equal_approx(tp_pd.attack_damage, 20.0) and tp_pd.sun_cost == 325 and tp_pd.shop_price == 52
	)

	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 51101)
	(rd.get("deck") as Array).clear()
	rd.call("add_item", "sharp_thorns")
	var crit_dmg_ok := is_equal_approx(BrainTraitService.get_crit_dmg_mult(true, rd), 2.15) and float(StatPipeline.get_total_stats()["harvesting"]) >= 0.0

	var gm := await r.call("_spawn_game") as GameManager
	var censer_cross_ok := false
	if gm != null:
		rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 51102)
		(rd.get("deck") as Array).clear()
		rd.call("acquire_item", pn_it)
		var spd_nozzle := (1.0 + float(StatPipeline.get_total_stats()["attack_speed_pct"])) * BuildCombatEngine.get_live_attack_speed_mult(rd)

		rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 51103)
		(rd.get("deck") as Array).clear()
		rd.call("acquire_item", sc_it)
		var p_ps := load("res://scenes/plants/peashooter.tscn") as PackedScene
		var p_pd := dr.call("get_plant", "peashooter") as PlantData
		var placed := 0
		for row_i in range(5):
			for col_i in range(9):
				if placed >= 18:
					break
				var p := p_ps.instantiate() as PlantBase
				p.setup(p_pd, 1, 0, 0)
				if not gm.grid_manager.place_plant(p, row_i, col_i):
					p.queue_free()
					continue
				gm.add_child(p)
				placed += 1
				if placed == 9:
					var s9 := (1.0 + float(StatPipeline.get_total_stats()["attack_speed_pct"])) * BuildCombatEngine.get_live_attack_speed_mult(rd)
					if s9 >= spd_nozzle:
						placed = -999
						break
				elif placed == 10:
					var s10 := (1.0 + float(StatPipeline.get_total_stats()["attack_speed_pct"])) * BuildCombatEngine.get_live_attack_speed_mult(rd)
					if s10 <= spd_nozzle:
						placed = -999
						break
			if placed < 0:
				break
		if placed == 18:
			var s18 := (1.0 + float(StatPipeline.get_total_stats()["attack_speed_pct"])) * BuildCombatEngine.get_live_attack_speed_mult(rd)
			censer_cross_ok = is_equal_approx(spd_nozzle, 1.18) and is_equal_approx(s18, 1.2744)
		await r.call("_free_game", gm)

	_ok(r, items_meta_ok and crit_dmg_ok and censer_cross_ok and pn_it != null,
		"V2-P1-1: 香炉10株交叉点、引信盒、锐利尖刺、三线射手20伤与棱镜/露珠文案生效",
		"meta=%s crit=%s cross=%s" % [str(items_meta_ok), str(crit_dmg_ok), str(censer_cross_ok)])


static func _test_v2_p1_2_boss_relics(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 51201)
	rd.set("gold", 0)
	TowerActConfig.apply_boss_relic(rd, "relic_greed_chalice")
	var chalice_ok := (
		int(rd.get("gold")) == 80
		and ItemRelicBonusHelper.get_interest_cap(rd) == 10
		and is_equal_approx(ItemRelicBonusHelper.get_battle_gold_mult(rd), 1.15)
		and is_equal_approx(float((rd.get("stats") as Dictionary).get("harvesting", 0.0)), 25.0)
	)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 51202)
	TowerActConfig.apply_boss_relic(rd, "relic_chrono_petal")
	var st_p := rd.get("stats") as Dictionary
	var petal_off := (1.0 + float(st_p.get("damage_pct", 0.0))) * (1.0 + float(st_p.get("attack_speed_pct", 0.0)))
	var prep_ok := AscensionConfig.adjust_prep_delay(5.0, 0, rd) >= 7.49

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 51203)
	TowerActConfig.apply_boss_relic(rd, "relic_overclock_core")
	var st_o := rd.get("stats") as Dictionary
	var oc_off := (1.0 + float(st_o.get("damage_pct", 0.0))) * (1.0 + float(st_o.get("attack_speed_pct", 0.0)))
	var petal_ok := (
		is_equal_approx(float(st_p.get("damage_pct", 0.0)), 0.12)
		and is_equal_approx(float(st_p.get("attack_speed_pct", 0.0)), 0.12)
		and is_equal_approx(float(st_p.get("plant_hp_pct", 0.0)), 0.20)
		and petal_off < oc_off
		and prep_ok
	)

	_ok(r, chalice_ok and petal_ok,
		"V2-P1-2: 贪婪金杯(80G/30G息)与时序花瓣(12%/12%/20%)调整后不再支配超频晶核",
		"chalice=%s petal=%s (%.4f < %.4f)" % [str(chalice_ok), str(petal_ok), petal_off, oc_off])
	await r.get_tree().process_frame


static func _test_v2_p1_3_yeti_act_diminishing(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var tree: SceneTree = r.get_tree()
	var table_ok := (
		EconomyService.get_yeti_kill_gold(1, 1, 0, false) == 25
		and EconomyService.get_yeti_kill_gold(1, 1, 1, false) == 13
		and EconomyService.get_yeti_kill_gold(1, 1, 2, false) == 0
		and EconomyService.get_yeti_kill_gold(10, 2, 0, false) == 40
		and EconomyService.get_yeti_kill_gold(10, 2, 1, false) == 20
		and EconomyService.get_yeti_kill_gold(10, 2, 2, false) == 0
		and EconomyService.get_yeti_kill_gold(18, 3, 0, false) == 55
		and EconomyService.get_yeti_kill_gold(18, 3, 1, false) == 28
		and EconomyService.get_yeti_kill_gold(18, 3, 2, false) == 0
		and EconomyService.get_yeti_kill_gold(22, 1, 0, true) == 135
	)
	var prev_ok := (
		EconomyService.format_yeti_preview_suffix([], 3) == ""
		and EconomyService.format_yeti_preview_suffix([{"id": "yeti_treasure", "count": 1}], 3) == " · 💰含宝藏雪人(+55G)"
		and EconomyService.format_yeti_preview_suffix([{"id": "yeti_treasure", "count": 2}], 3) == " · 💰含宝藏雪人×2(+83G)"
		and EconomyService.format_yeti_preview_suffix([{"id": "yeti_treasure", "count": 3}], 3) == " · 💰含宝藏雪人×3(+83G)"
	)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 51301)
	rd.set("current_act", 3); rd.set("current_wave", 18)
	EconomyService.reset_wave_yeti_kills()
	var host := Node2D.new(); r.add_child(host)
	var y_ps := load("res://scenes/zombies/yeti_treasure.tscn") as PackedScene
	var y_zd := dr.call("get_zombie", "yeti_treasure") as ZombieData
	var drops: Array[int] = []
	var seg3_coins := -1
	for i in range(3):
		for c in tree.get_nodes_in_group("gold_coins"):
			if is_instance_valid(c): c.queue_free()
		await tree.process_frame
		var y := y_ps.instantiate() as YetiTreasure
		y.position = Vector2(900, 300); y.custom_speed_mult = 0.0
		y.setup(y_zd)
		host.add_child(y)
		await tree.process_frame
		if i == 2:
			y.take_damage(y.current_health * 0.50)
			seg3_coins = tree.get_nodes_in_group("gold_coins").size()
		y.take_damage(99999.0)
		var sum_c := 0
		for c in tree.get_nodes_in_group("gold_coins"):
			if is_instance_valid(c):
				sum_c += int(c.get("gold_amount"))
				c.queue_free()
		drops.append(sum_c)
	host.queue_free()
	await tree.process_frame

	_ok(r, table_ok and prev_ok and drops == [55, 28, 0] and seg3_coins == 0,
		"V2-P1-3: 主线雪人按幕25/40/55G、次只半额、第3只归零且预览合计同步",
		"tbl=%s prev=%s drops=%s seg3=%d" % [str(table_ok), str(prev_ok), str(drops), seg3_coins])


static func _test_v2_p1_4_interest_decoupling(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var helper_d := {"total_gold": 120, "interest_gold": 20}
	EconomyService.apply_settlement_gold_mult(helper_d, 1.5)
	var helper_ok := int(helper_d["total_gold"]) == 170

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 51401)
	rd.call("add_item", "filler_piggy_bank")
	rd.set("current_act", 3)
	var layers := rd.call("ensure_map_initialized") as Array
	var n4 := (layers[4] as Array)[0] as MapNode
	n4.node_type = MapNode.NodeType.BATTLE; n4.col = 4; n4.wave_num = 18
	rd.call("select_pending_node", n4)
	rd.set("current_wave", 18)
	rd.set("gold", 200); rd.set("wave_start_lives", 5); rd.set("wave_mowers_used", 0); rd.set("wave_yeti_gold", 0)
	rd.set("next_wave_mod", {"id": "calm"}); rd.set("next_env_hazard", {"id": "clear"})
	TowerActConfig.finalize_battle_settlement(rd, 4, 500)
	var gs1: Dictionary = (rd.get("last_wave_settlement") as Dictionary).get("gold_settlement", {})
	var f18_tot := int(gs1.get("total_gold", 0))
	var f18_int := int(gs1.get("interest_gold", 0))

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 51402)
	rd.call("add_item", "filler_piggy_bank")
	rd.set("current_act", 3)
	var layers2 := rd.call("ensure_map_initialized") as Array
	var n4_b := (layers2[4] as Array)[0] as MapNode
	n4_b.node_type = MapNode.NodeType.BATTLE; n4_b.col = 4; n4_b.wave_num = 18
	rd.call("select_pending_node", n4_b)
	TowerActConfig.apply_boss_relic(rd, "relic_greed_chalice")
	rd.set("current_wave", 18)
	rd.set("gold", 300); rd.set("wave_start_lives", 5); rd.set("wave_mowers_used", 0); rd.set("wave_yeti_gold", 0)
	rd.set("next_wave_mod", {"id": "calm"}); rd.set("next_env_hazard", {"id": "clear"})
	TowerActConfig.finalize_battle_settlement(rd, 4, 0)
	var gs2: Dictionary = (rd.get("last_wave_settlement") as Dictionary).get("gold_settlement", {})
	var chalice_tot := int(gs2.get("total_gold", 0))
	var chalice_int := int(gs2.get("interest_gold", 0))

	_ok(r, helper_ok and f18_int == 15 and f18_tot == 102 and (f18_tot + 55) == 157 and chalice_int == 25 and chalice_tot == 99,
		"V2-P1-4: 利息剥离幕/圣物倍率且存钱罐/金杯结算数值精确",
		"helper=%s f18=%d(int=%d) ch=%d(int=%d)" % [str(helper_ok), f18_tot, f18_int, chalice_tot, chalice_int])
	await r.get_tree().process_frame


static func _test_v2_p1_5_miser_solar_cap(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "miser", ["peashooter", "wallnut"], "day_frontyard", "normal", 51501)
	rd.call("add_item", "solar_capacitor")
	rd.call("add_item", "sun_prism")
	var gm := await r.call("_spawn_game") as GameManager
	var cap_ok := false; var mid_ok := false; var ocd_ok := false
	var hud_cap := false; var hud_uncap := false
	if gm != null:
		var pea := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
		pea.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
		pea.grid_pos = Vector2i(0, 2)
		gm.add_child(pea)

		gm.current_sun = 800
		cap_ok = is_equal_approx(pea.get_effective_stat("attack_damage"), 20.0 * 1.90)
		var sum_hi := BrainTraitRuntimeFx.build_hud_summary(gm.brain_runtime)
		hud_cap = str(sum_hi.get("status", "")).contains("1.9×")

		gm.current_sun = 400
		mid_ok = is_equal_approx(pea.get_effective_stat("attack_damage"), 20.0 * 1.665)
		var sum_mid := BrainTraitRuntimeFx.build_hud_summary(gm.brain_runtime)
		hud_uncap = not str(sum_mid.get("status", "")).contains("1.9×")

		rd.set("selected_brain_id", "ocd")
		gm.brain_runtime.brain_id = "ocd"
		gm.brain_runtime.ocd_stacks = 8
		gm.current_sun = 800
		ocd_ok = is_equal_approx(pea.get_effective_stat("attack_damage"), 20.0 * 1.84)
		await r.call("_free_game", gm)

	_ok(r, cap_ok and mid_ok and ocd_ok and hud_cap and hud_uncap,
		"V2-P1-5: 守财奴×阳能组合伤害封顶1.90×、未超限不误截且其余大脑不受限",
		"cap=%s mid=%s ocd=%s hud=%s/%s" % [str(cap_ok), str(mid_ok), str(ocd_ok), str(hud_cap), str(hud_uncap)])
