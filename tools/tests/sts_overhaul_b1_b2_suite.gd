extends RefCounted
class_name StsOverhaulB1B2Suite

## 杀戮尖塔化改造 Batch 1 + Batch 2 综合验收测试套件


static func _ok(r: Node, cond: bool, name: String, detail: String = "") -> void:
	r.call("_ok", cond, name, detail)


static func run(r: Node) -> void:
	print("\n---------- 杀戮尖塔化改造 Batch 1 + Batch 2 综合验收 ----------")
	_test_b1_elite_draw_bag(r)
	_test_b1_act1_offensive_pity(r)
	await _test_b1_filler_and_shop_only_pools(r)
	_test_b1_shop_promos(r)
	await _test_b2_lawn_potions(r)
	await _test_b2_tool_upgrades_and_cob_move(r)
	_test_b2_drawback_boss_relics(r)


static func _test_b1_elite_draw_bag(r: Node) -> void:
	var no_dup_ok: bool = true
	var detail: String = ""
	for act_i: int in [1, 2]:
		for s_i: int in range(15):
			var layers: Array = MapGenerator.generate_run_map("day_frontyard", 8100 + act_i * 100 + s_i * 13, "normal", act_i, {"ascension": 1})
			var seen: Array[String] = []
			var pool_cnt: int = 0
			for ev_v: Variant in BossRosterCatalog.ELITE_VARIANTS:
				var ev: Dictionary = ev_v as Dictionary
				if act_i <= int(ev.get("max_act", 99)) and act_i >= int(ev.get("min_act", 1)):
					pool_cnt += 1
			for l_v: Variant in layers:
				for mn_v: Variant in (l_v as Array):
					var mn: MapNode = mn_v as MapNode
					if mn != null and mn.node_type == MapNode.NodeType.ELITE:
						var vid: String = str(mn.wave_mod.get("elite_variant_id", ""))
						if seen.size() < pool_cnt and (vid in seen):
							no_dup_ok = false
							detail = "act=%d seed=%d dup=%s seen=%s" % [act_i, s_i, vid, str(seen)]
						seen.append(vid)
	# Wrap-around avoids back-to-back repeat
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9001
	var all_a2: Array[String] = []
	for ev_v: Variant in BossRosterCatalog.ELITE_VARIANTS:
		var ev: Dictionary = ev_v as Dictionary
		if 2 <= int(ev.get("max_act", 99)) and 2 >= int(ev.get("min_act", 1)):
			all_a2.append(str(ev["id"]))
	var wrap_ok: bool = true
	if all_a2.size() > 1:
		var last_id: String = all_a2[all_a2.size() - 1]
		for _k: int in range(10):
			var pick: Dictionary = BossRosterCatalog.roll_elite_variant(rng, 2, 5, all_a2)
			if str(pick.get("id", "")) == last_id:
				wrap_ok = false
	_ok(r, no_dup_ok and wrap_ok, "B1-1: 同幕精英不放回抽袋不重复且耗尽回绕不连撞", detail)


static func _test_b1_act1_offensive_pity(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var pity_ok: bool = true
	for w: int in [1, 2, 3]:
		rd.call("start_brain_run", "ocd", ["sunflower", "wallnut"], "day_frontyard", "normal", 7700 + w)
		rd.set("current_act", 1)
		rd.set("current_wave", w)
		for s: int in range(15):
			var rng: RandomNumberGenerator = RunRngService.derive_rng(7700 + w * 100 + s, "pity", w)
			var picks: Array[Dictionary] = PostBattleLootHelper.roll_battle_plant_rewards(rd, false, 3, rng)
			var has_off: bool = false
			for p: Dictionary in picks:
				if ItemPoolPolicy.is_offensive_plant(dr.call("get_plant", str(p["plant_id"])) as PlantData):
					has_off = true
			if not has_off:
				pity_ok = false
	var excl_ok: bool = (
		not ItemPoolPolicy.is_offensive_plant(dr.call("get_plant", "blover") as PlantData)
		and not ItemPoolPolicy.is_offensive_plant(dr.call("get_plant", "ice_shroom") as PlantData)
		and not ItemPoolPolicy.is_offensive_plant(dr.call("get_plant", "torchwood") as PlantData)
		and ItemPoolPolicy.is_offensive_plant(dr.call("get_plant", "peashooter") as PlantData)
	)
	_ok(r, pity_ok and excl_ok, "B1-2: 第1幕前3波非进攻卡组必出进攻植物且排除纯辅助/控场")


static func _test_b1_filler_and_shop_only_pools(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	var load_ok: bool = true
	for fid: String in ItemPoolPolicy.FILLER_ITEM_IDS:
		var it: ItemData = dr.call("get_item", fid) as ItemData
		if it == null or it.rarity != "common" or not ResourceLoader.exists(it.icon_path):
			load_ok = false
	# Immediate & passive effects
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 8201)
	var max_l0: int = RunModifierHelper.get_max_lives(rd)
	rd.call("acquire_item", dr.call("get_item", "filler_spare_sod") as ItemData)
	var sod_ok: bool = RunModifierHelper.get_max_lives(rd) == max_l0 + 1
	var g0: int = int(rd.get("gold"))
	rd.call("acquire_item", dr.call("get_item", "filler_coin_jar") as ItemData)
	var jar_ok: bool = int(rd.get("gold")) == g0 + 80
	rd.call("acquire_item", dr.call("get_item", "filler_lucky_petal") as ItemData)
	var petal_ok: bool = ItemPoolPolicy.get_battle_bonus_gold(rd) == 12
	(rd.get("damaged_mower_rows") as Array).append(2)
	rd.call("acquire_item", dr.call("get_item", "filler_toolkit_spare") as ItemData)
	var kit_ok: bool = (rd.get("damaged_mower_rows") as Array).is_empty() and ItemPoolPolicy.get_mower_discount(rd) == 10
	rd.call("acquire_item", dr.call("get_item", "filler_piggy_bank") as ItemData)
	var pig_ok: bool = ItemRelicBonusHelper.get_interest_cap(rd) == 15
	rd.call("acquire_item", dr.call("get_item", "filler_sun_can") as ItemData)
	var can_ok: bool = ItemPoolPolicy.get_start_sun_bonus(rd) == 45
	rd.call("acquire_item", dr.call("get_item", "filler_fertilizer_bag") as ItemData)
	var g_fert: int = int(rd.get("gold"))
	rd.call("add_plant_card", "wallnut", 1, true)
	var fert_ok: bool = int(rd.get("gold")) == g_fert + 10
	# Channel isolation
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 8202)
	rd.set("current_wave", 6)
	var elite_clean: bool = true
	for i: int in range(30):
		var rng: RandomNumberGenerator = RunRngService.derive_rng(8300 + i, "el_iso", i)
		var el: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(rd, 2, rng)
		for eo: Dictionary in el:
			var iid: String = str(eo.get("item_id", ""))
			if ItemPoolPolicy.is_filler(iid) or ItemPoolPolicy.is_shop_only(iid):
				elite_clean = false
	var boss_clean: bool = true
	for rel: Dictionary in BossRelicChoiceService.all_relics(TowerActConfig.BOSS_RELICS):
		if ItemPoolPolicy.is_filler(str(rel.get("id", ""))):
			boss_clean = false
	var event_clean: bool = true
	for i: int in range(30):
		var rng2: RandomNumberGenerator = RunRngService.derive_rng(8400 + i, "ev_iso", i)
		rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 8400 + i)
		MapEventRewardHelper.grant_random_item(rd, rng2)
		for oid: Variant in (rd.get("owned_items") as Array):
			if ItemPoolPolicy.is_shop_only(str(oid)):
				event_clean = false
	var shop_no_jar: bool = true
	for i: int in range(25):
		var rng3: RandomNumberGenerator = RunRngService.derive_rng(8500 + i, "sh_jar", i)
		for so: Dictionary in ShopService.roll_shop_offers(5, "day_frontyard", 5, 1.0, rng3):
			if str(so.get("item_id", "")) == "filler_coin_jar":
				shop_no_jar = false
	# Warm gloves spawns 1 free carrier
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 8209)
	rd.call("acquire_item", dr.call("get_item", "filler_warm_gloves") as ItemData)
	var gm: GameManager = await _spawn_gm(r)
	var carrier_found: bool = false
	for rr: int in range(GridManager.ROWS):
		for cc: int in range(GridManager.COLS):
			var c: Cell = gm.grid_manager.get_cell(rr, cc)
			if c != null and c.has_carrier():
				carrier_found = true
	await r.call("_free_game", gm)
	_ok(r, load_ok and sod_ok and jar_ok and petal_ok and kit_ok and pig_ok and can_ok and fert_ok and carrier_found
		and elite_clean and boss_clean and event_clean and shop_no_jar,
		"B1-3: 8件填充饰品效果生效、零钱罐不进商店且填充/商店专属池严格隔离",
		"ld=%s eff=%s%s%s%s%s%s%s wg=%s el=%s br=%s ev=%s nj=%s" % [load_ok, sod_ok, jar_ok, petal_ok, kit_ok, pig_ok, can_ok, fert_ok, carrier_found, elite_clean, boss_clean, event_clean, shop_no_jar])


static func _test_b1_shop_promos(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var triggered: int = 0
	var no_repeat_ok: bool = true
	for i: int in range(120):
		rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 8600 + i)
		var offers: Array[Dictionary] = ShopService.roll_shop_offers(3, "day_frontyard", 5, 1.0, RunRngService.derive_rng(8600 + i, "so", i))
		var p: Dictionary = ShopPromoHelper.roll_and_apply(rd, offers, RunRngService.derive_rng(8600 + i, "sp", i))
		if not p.is_empty():
			triggered += 1
	var rate_ok: bool = triggered >= 18 and triggered <= 55
	# Test all 5 forced promos preserve offers.size()==5 and sale_n==1 & 50% floor
	var all_ok: bool = true
	for pid: String in ["flash_50", "bogo_seed", "storewide_85", "mystery_box", "free_service"]:
		rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 8700)
		rd.call("add_item", "dave_taco")
		rd.set("gold", 200)
		var offers: Array[Dictionary] = ShopService.roll_shop_offers(4, "day_frontyard", 5, 1.0, RunRngService.derive_rng(8701, pid, 4))
		PostBattleLootHelper.apply_on_sale_tag(offers, RunRngService.derive_rng(8702, pid, 4))
		var res: Dictionary = ShopPromoHelper.roll_and_apply(rd, offers, RunRngService.derive_rng(8703, pid, 4), pid)
		if res.is_empty() or offers.size() != 5:
			all_ok = false
		var sale_n: int = 0
		for o: Dictionary in offers:
			if bool(o.get("on_sale", false)): sale_n += 1
			var orig_p: int = int(o.get("orig_price", o.get("price", 25)))
			var floor_p: int = maxi(5, EconomyService.round_to_5(float(orig_p) * 0.50))
			if int(o.get("price", orig_p)) < floor_p:
				all_ok = false
		if sale_n != 1:
			all_ok = false
		if pid == "bogo_seed":
			var did_bogo: bool = false
			for o: Dictionary in offers:
				if bool(o.get("bogo_seed", false)):
					did_bogo = ShopPromoHelper.apply_bogo_if_needed(rd, o)
					if ShopPromoHelper.apply_bogo_if_needed(rd, o): all_ok = false
			if not did_bogo: all_ok = false
		elif pid == "mystery_box":
			var mb: Dictionary = ShopPromoHelper.buy_mystery_box(rd, RunRngService.derive_rng(8709, "mb", 4))
			var mb2: Dictionary = ShopPromoHelper.buy_mystery_box(rd)
			if not bool(mb.get("ok", false)) or bool(mb2.get("ok", false)): all_ok = false
		elif pid == "free_service":
			if int(rd.get("free_rerolls")) < 1: all_ok = false
	_ok(r, rate_ok and no_repeat_ok and all_ok, "B1-4: 戴夫5类惊喜促销触发率/底价50%/买一赠一/盲盒不挤占5格货架", "trig=%d/120 all=%s" % [triggered, all_ok])


static func _test_b2_lawn_potions(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "puff_shroom"], "day_frontyard", "normal", 8801)
	var gm: GameManager = await _spawn_gm(r)
	LawnPotionService.reset_battle()
	for _i: int in range(6):
		LawnPotionService.spawn_random_potion(gm.grid_manager, RunRngService.derive_rng(8800 + _i, "lp", _i), IZombiePotionCatalog.RAGE)
	var cap_ok: bool = LawnPotionService.count_active() == LawnPotionService.MAX_ACTIVE_POTIONS
	# Clear & place specific rage potion at (6, 2)
	LawnPotionService.reset_battle()
	LawnPotionService._place_entry(gm.grid_manager, Vector2i(6, 2), IZombiePotionCatalog.RAGE, false, 0.0)
	var textures_ok := true
	var paths: Dictionary = {}
	for pid: String in LawnPotionService.POTION_IDS:
		var tex: Texture2D = LawnPotionVisual.get_bottle_texture(pid)
		textures_ok = textures_ok and tex != null
		if tex != null:
			textures_ok = textures_ok and tex.get_width() >= 64 and tex.get_height() >= 80 and not paths.has(tex.resource_path)
			paths[tex.resource_path] = true
	var rage_visual: Node = LawnPotionService.get_entry(Vector2i(6, 2)).get("node") as Node
	textures_ok = textures_ok and is_instance_valid(rage_visual) and rage_visual.get("bottle_texture") == LawnPotionVisual.get_bottle_texture(IZombiePotionCatalog.RAGE)
	_ok(r, textures_ok and paths.size() == 4, "B2-1V: 四类草坪药瓶独立透明贴图加载，真实瓶节点使用对应资源")

	var puff_ps: PackedScene = load("res://scenes/plants/puff_shroom.tscn") as PackedScene
	var puff: PlantBase = puff_ps.instantiate() as PlantBase
	puff.setup(dr.call("get_plant", "puff_shroom") as PlantData, 1, 0, 0)
	gm.grid_manager.place_plant(puff, 2, 6); gm.add_child(puff)
	var low_res: String = LawnPotionService.on_plant_placed(gm.grid_manager, puff, puff.plant_data, Vector2i(6, 2))
	var puddle_ok: bool = low_res == "withered_to_puddle" and bool(LawnPotionService.get_entry(Vector2i(6, 2)).get("is_puddle", false))
	# >=75 sun plant absorbs potion cleanly, locks cell, no refund even with Lv.2 Sun Shovel
	ToolUpgradeService.set_level(rd, "shovel", 2)
	LawnPotionService._place_entry(gm.grid_manager, Vector2i(7, 2), IZombiePotionCatalog.GEL, false, 0.0)
	var pea_ps: PackedScene = load("res://scenes/plants/peashooter.tscn") as PackedScene
	var pea: PlantBase = pea_ps.instantiate() as PlantBase
	pea.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	gm.grid_manager.place_plant(pea, 2, 7); gm.add_child(pea)
	var hi_res: String = LawnPotionService.on_plant_placed(gm.grid_manager, pea, pea.plant_data, Vector2i(7, 2))
	var gel_ok: bool = (
		hi_res == "absorbed_debuff"
		and LawnPotionService.is_cell_locked(gm.grid_manager.get_cell(2, 7))
		and is_equal_approx(TacticalItemEffects.get_shovel_refund_ratio(pea, rd), 0.0)
		and not bool(GloveSwapHelper.can_pick_plant(pea)["ok"])
		and is_equal_approx(LawnPotionPlantFx.absorb_bone_gel_shield(pea, 100.0), 0.0)
	)
	# Ash & row flame destroy potions
	LawnPotionService._place_entry(gm.grid_manager, Vector2i(6, 0), IZombiePotionCatalog.CLOAK, false, 0.0)
	var row_hit: int = LawnPotionService.destroy_in_row(gm.grid_manager, 0)
	LawnPotionService.reset_battle()
	var ice_gp := Vector2i(5, 2)
	var puddle_gp := Vector2i(6, 2)
	var dry_gp := Vector2i(8, 0)
	var ice_cell: Cell = gm.grid_manager.get_cell(ice_gp.y, ice_gp.x)
	var puddle_cell: Cell = gm.grid_manager.get_cell(puddle_gp.y, puddle_gp.x)
	ice_cell.set_terrain_type(TerrainRule.TerrainType.ICE)
	puddle_cell.set_terrain_type(TerrainRule.TerrainType.ICE)
	var ice_ok := LawnPotionService._place_entry(gm.grid_manager, ice_gp, IZombiePotionCatalog.RAGE, false, 0.0)
	var puddle_spawn_ok := LawnPotionService._place_entry(gm.grid_manager, puddle_gp, IZombiePotionCatalog.GEL, true, 11.0)
	var dry_ok := LawnPotionService._place_entry(gm.grid_manager, dry_gp, IZombiePotionCatalog.CLOAK, false, 0.0)
	var ice_vis: CanvasItem = LawnPotionService.get_entry(ice_gp).get("node") as CanvasItem
	var puddle_vis: CanvasItem = LawnPotionService.get_entry(puddle_gp).get("node") as CanvasItem
	ice_cell.set_terrain_type(TerrainRule.TerrainType.WATER)
	puddle_cell.set_terrain_type(TerrainRule.TerrainType.WATER)
	var sunk_ok := LawnPotionService.get_entry(ice_gp).is_empty() and LawnPotionService.get_entry(puddle_gp).is_empty() and not ice_vis.visible and not puddle_vis.visible
	var wet_rejected := not LawnPotionService._place_entry(gm.grid_manager, ice_gp, IZombiePotionCatalog.RAGE, false, 0.0) and not LawnPotionService._place_entry(gm.grid_manager, puddle_gp, IZombiePotionCatalog.GEL, true, 11.0)
	var neighbor_ok := not LawnPotionService.get_entry(dry_gp).is_empty()
	_ok(r, ice_ok and puddle_spawn_ok and dry_ok and sunk_ok and wet_rejected and neighbor_ok, "B2-1W: 冰格破裂变水立即移除瓶/药渍，水格拒绝新药剂，邻格保留")
	await r.call("_free_game", gm)
	LawnPotionService.reset_battle()
	_ok(r, cap_ok and puddle_ok and gel_ok and row_hit == 1,
		"B2-1: 草坪药水上限4瓶/低费枯萎留渍/高费吸收重弊锁铲锁手套/火爆辣椒清行",
		"cap=%s pud=%s gel=%s row=%d" % [cap_ok, puddle_ok, gel_ok, row_hit])


static func _test_b2_tool_upgrades_and_cob_move(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	ToolUpgradeService.reset_battle_state()
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 8901)
	var lv1_ok: bool = (
		is_equal_approx(ToolUpgradeService.get_shovel_refund_ratio(rd), 0.0)
		and is_equal_approx(ToolUpgradeService.get_glove_cooldown(10.0, rd), 10.0)
		and ToolUpgradeService.get_glove_max_weight(rd) == 1
		and is_equal_approx(ToolUpgradeService.get_chrono_cooldown(rd), 16.0)
	)
	ToolUpgradeService.upgrade_tool(rd, "shovel")
	ToolUpgradeService.upgrade_tool(rd, "glove")
	ToolUpgradeService.upgrade_tool(rd, "chrono")
	ToolUpgradeService.upgrade_tool(rd, "mower")
	var lv2_ok: bool = (
		is_equal_approx(ToolUpgradeService.get_shovel_refund_ratio(rd), 0.35)
		and is_equal_approx(ToolUpgradeService.get_glove_cooldown(10.0, rd), 8.5)
		and is_equal_approx(ToolUpgradeService.get_glove_land_heal_ratio(rd), 0.08)
		and ToolUpgradeService.get_glove_max_weight(rd) == 2
		and is_equal_approx(ToolUpgradeService.get_chrono_duration(rd), 4.0)
		and is_equal_approx(ToolUpgradeService.get_chrono_cooldown(rd), 14.0)
		and is_equal_approx(ToolUpgradeService.get_chrono_plant_speed_bonus(rd), 1.10)
		and ToolUpgradeService.get_mower_repair_discount(rd) == 5
	)
	ToolUpgradeService.upgrade_tool(rd, "shovel")
	ToolUpgradeService.upgrade_tool(rd, "glove")
	ToolUpgradeService.upgrade_tool(rd, "chrono")
	ToolUpgradeService.upgrade_tool(rd, "mower")
	var burst_1: bool = ToolUpgradeService.try_consume_chrono_burst(rd)
	var burst_2: bool = ToolUpgradeService.try_consume_chrono_burst(rd)
	BattleClock.tick(16.5)
	var burst_3: bool = ToolUpgradeService.try_consume_chrono_burst(rd)
	rd.set("current_act", 1)
	var mow_a1_1: bool = ToolUpgradeService.try_consume_free_mower_repair(rd)
	var mow_a1_2: bool = ToolUpgradeService.try_consume_free_mower_repair(rd)
	rd.set("current_act", 2)
	var mow_a2_1: bool = ToolUpgradeService.try_consume_free_mower_repair(rd)
	var mow_a2_2: bool = ToolUpgradeService.try_consume_free_mower_repair(rd)
	var lv3_ok: bool = (
		is_equal_approx(ToolUpgradeService.get_shovel_refund_ratio(rd), 0.55)
		and is_equal_approx(ToolUpgradeService.get_glove_cooldown(10.0, rd), 7.0)
		and is_equal_approx(ToolUpgradeService.get_glove_cooldown(10.0, rd, true), 9.0)
		and ToolUpgradeService.get_glove_max_weight(rd) == 3
		and ToolUpgradeService.is_swap_unlocked(rd)
		and is_equal_approx(ToolUpgradeService.get_chrono_duration(rd), 4.5)
		and is_equal_approx(ToolUpgradeService.get_chrono_cooldown(rd), 12.0)
		and ToolUpgradeService.has_chrono_burst_effect(rd)
		and is_equal_approx(ToolUpgradeService.get_chrono_burst_cd_reduce(), 1.0)
		and burst_1 and not burst_2 and burst_3
		and mow_a1_1 and not mow_a1_2 and mow_a2_1 and not mow_a2_2
	)
	# Cob Cannon 2-cell glove move at Lv.3 + golden fertile AND condition (full HP && >=15s)
	var gm: GameManager = await _spawn_gm(r)
	var cob_ps: PackedScene = load("res://scenes/plants/cob_cannon.tscn") as PackedScene
	var cob: PlantBase = cob_ps.instantiate() as PlantBase
	cob.set_meta("bypass_upgrade_req", true)
	cob.setup(dr.call("get_plant", "cob_cannon") as PlantData, 1, 0, 0)
	gm.grid_manager.place_plant(cob, 2, 1); gm.add_child(cob)
	var can_pick_lv3: bool = bool(GloveSwapHelper.can_pick_plant(cob)["ok"])
	var moved_ok: bool = CarrierHelper.move_plant_with_carrier(gm.grid_manager, cob, Vector2i(1, 2), Vector2i(4, 2)) and cob.grid_pos == Vector2i(4, 2)
	var pea_f: PlantBase = (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	pea_f.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	gm.add_child(pea_f)
	var f_early: bool = ToolUpgradeService.is_golden_fertile_eligible(pea_f)
	BattleClock.tick(15.5)
	var f_full_late: bool = ToolUpgradeService.is_golden_fertile_eligible(pea_f)
	pea_f.current_health = pea_f.max_effective_health * 0.5
	var f_dmg_late: bool = ToolUpgradeService.is_golden_fertile_eligible(pea_f)
	var fertile_ok: bool = not f_early and f_full_late and not f_dmg_late
	await r.call("_free_game", gm)
	# Hyperactive starts with Lv.2 Sun Shovel (50%), Lv.3 -> 70%, +living_trowel capped at 75%
	rd.call("start_brain_run", "hyperactive", ["puff_shroom", "peashooter"], "day_frontyard", "normal", 8902)
	var hyp_lv2_ok: bool = ToolUpgradeService.get_level("shovel", rd) == 2 and is_equal_approx(ToolUpgradeService.get_shovel_refund_ratio(rd), 0.50)
	ToolUpgradeService.upgrade_tool(rd, "shovel")
	var hyp_lv3_ok: bool = is_equal_approx(ToolUpgradeService.get_shovel_refund_ratio(rd), 0.70)
	rd.call("add_item", "living_trowel")
	var p_cap: PlantBase = (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	p_cap.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	var hyp_cap_ok: bool = is_equal_approx(TacticalItemEffects.get_shovel_refund_ratio(p_cap, rd), 0.75)
	p_cap.free()
	# Tactician glove Lv.1/2/3 CD: 5.0 / 4.5 / 4.0 and swap adds no extra CD
	rd.call("start_brain_run", "tactician", ["peashooter", "wallnut"], "day_frontyard", "normal", 8903)
	var tac_l1: bool = is_equal_approx(ToolUpgradeService.get_glove_cooldown(5.0, rd, true), 5.0)
	ToolUpgradeService.upgrade_tool(rd, "glove")
	var tac_l2: bool = is_equal_approx(ToolUpgradeService.get_glove_cooldown(5.0, rd, true), 4.5)
	ToolUpgradeService.upgrade_tool(rd, "glove")
	var tac_l3: bool = is_equal_approx(ToolUpgradeService.get_glove_cooldown(5.0, rd, true), 4.0)
	ToolUpgradeService.reset_battle_state()
	_ok(r, lv1_ok and lv2_ok and lv3_ok and can_pick_lv3 and moved_ok and fertile_ok and hyp_lv2_ok and hyp_lv3_ok and hyp_cap_ok and tac_l1 and tac_l2 and tac_l3,
		"B2-2: 园艺工具削弱后Lv.1→2→3梯度/ICD/每幕推车/肥沃格AND/多动与操盘手联动",
		"l1=%s l2=%s l3=%s pick=%s mv=%s fert=%s hyp=%s%s%s tac=%s%s%s" % [lv1_ok, lv2_ok, lv3_ok, can_pick_lv3, moved_ok, fertile_ok, hyp_lv2_ok, hyp_lv3_ok, hyp_cap_ok, tac_l1, tac_l2, tac_l3])


static func _test_b2_drawback_boss_relics(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 8950)
	var guar_ok: bool = true
	for i: int in range(20):
		var picks: Array[Dictionary] = TowerActConfig.roll_boss_relic_choices([], 3, RunRngService.derive_rng(8950 + i, "br", i))
		var has_db: bool = false
		for d: Dictionary in picks:
			if str(d.get("category", "")) == "drawback":
				has_db = true
		if not has_db:
			guar_ok = false
	TowerActConfig.apply_boss_relic(rd, "relic_fixed_roster")
	var cd_ok: bool = RunModifierHelper.get_card_cd_mult(rd) <= 0.76 and bool(RunModifierHelper.get_mods(rd).get("no_battle_plant_draft", false))
	TowerActConfig.apply_boss_relic(rd, "relic_black_market_seal")
	var bm_ok: bool = bool(RunModifierHelper.get_mods(rd).get("disable_shop_reroll", false)) and is_equal_approx(ItemRelicBonusHelper.get_battle_gold_mult(rd, true), 0.80)
	_ok(r, guar_ok and cd_ok and bm_ok, "B2-3: Boss圣物保底1件代价型且精兵简政/黑市密令约束生效", "guar=%s cd=%s bm=%s" % [guar_ok, cd_ok, bm_ok])


static func _spawn_gm(r: Node) -> GameManager:
	var gm: GameManager = (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.get_tree().root.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	return gm
