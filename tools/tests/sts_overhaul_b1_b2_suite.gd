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
	# Deterministic empty dry fixture: the default node may contain lava.
	for gp: Vector2i in [Vector2i(6,2), Vector2i(7,2), Vector2i(5,0), Vector2i(6,3), Vector2i(7,3), Vector2i(8,4), Vector2i(6,0), Vector2i(8,0)]:
		gm.grid_manager.get_cell(gp.y, gp.x).set_terrain_type(TerrainRule.TerrainType.GRASS)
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
	var puff_placed := gm.grid_manager.place_plant(puff, 2, 6)
	var bottle_gone_now := LawnPotionService.get_entry(Vector2i(6, 2)).is_empty() and is_instance_valid(rage_visual) and not (rage_visual as CanvasItem).visible
	gm.add_child(puff)
	var low_ok: bool = puff_placed and bottle_gone_now and puff.is_active and puff.get_meta(LawnPotionService.META_POISONED, "") == IZombiePotionCatalog.RAGE and puff.tint_comp.has_factor("lawn_potion")
	low_ok = low_ok and is_equal_approx(LawnPotionPlantFx.get_plant_stat_mult(puff, "attack_cooldown"), 0.8)
	low_ok = low_ok and not LawnPotionService._place_entry(gm.grid_manager, Vector2i(6, 2), IZombiePotionCatalog.GEL, false, 0.0)
	# The bottle never coexists with a plant, regardless of seed cost.
	# >=75 sun plant absorbs potion cleanly, locks cell, no refund even with Lv.2 Sun Shovel
	ToolUpgradeService.set_level(rd, "shovel", 2)
	LawnPotionService._place_entry(gm.grid_manager, Vector2i(7, 2), IZombiePotionCatalog.GEL, false, 0.0)
	var pea_ps: PackedScene = load("res://scenes/plants/peashooter.tscn") as PackedScene
	var pea: PlantBase = pea_ps.instantiate() as PlantBase
	pea.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	gm.grid_manager.place_plant(pea, 2, 7); gm.add_child(pea)
	var gel_ok: bool = (
		LawnPotionService.get_entry(Vector2i(7, 2)).is_empty() and pea.tint_comp.has_factor("lawn_potion")
		and LawnPotionService.is_cell_locked(gm.grid_manager.get_cell(2, 7))
		and is_equal_approx(TacticalItemEffects.get_shovel_refund_ratio(pea, rd), 0.0)
		and not bool(GloveSwapHelper.can_pick_plant(pea)["ok"])
		and is_equal_approx(LawnPotionPlantFx.absorb_bone_gel_shield(pea, 100.0), 0.0)
	)
	# Normal card placement: 50-sun sunflower absorbs a residual puddle.
	var sun_gp := Vector2i(5, 0)
	gm.grid_manager.get_cell(sun_gp.y, sun_gp.x).set_terrain_type(TerrainRule.TerrainType.GRASS)
	var cloak_spawn := LawnPotionService._place_entry(gm.grid_manager, sun_gp, IZombiePotionCatalog.CLOAK, true, 11.0)
	gm.current_sun = 1000
	gm.try_place_selected_at(sun_gp, 1)
	var sf := gm.grid_manager.get_cell(sun_gp.y, sun_gp.x).current_plant as PlantBase
	var cloak_ok := cloak_spawn and is_instance_valid(sf) and sf.is_active and LawnPotionService.get_entry(sun_gp).is_empty()
	if cloak_ok:
		cloak_ok = sf.tint_comp.has_factor("lawn_potion") and LawnPotionPlantFx.is_ranged_immune(sf) and is_equal_approx(LawnPotionPlantFx.get_plant_stat_mult(sf, "attack_damage"), 0.8)
		var old_tint := sf.tint_comp.get_factor("lawn_potion")
		LawnPotionPlantFx.refresh_absorbed_tint(sf)
		cloak_ok = cloak_ok and sf.tint_comp.get_factor("lawn_potion") == old_tint
	# Existing occupied cells, including carriers, reject direct spawning.
	# A two-cell unit landing over two bottles clears both; first dose wins.
	var cob_gp := Vector2i(6, 3)
	LawnPotionService._place_entry(gm.grid_manager, cob_gp, IZombiePotionCatalog.RAGE, false, 0.0)
	LawnPotionService._place_entry(gm.grid_manager, cob_gp + Vector2i.RIGHT, IZombiePotionCatalog.GEL, false, 0.0)
	var cob := (load("res://scenes/plants/cob_cannon.tscn") as PackedScene).instantiate() as PlantBase
	cob.setup(dr.call("get_plant", "cob_cannon") as PlantData, 1, 0, 0)
	cob.set_meta("bypass_upgrade_req", true)
	var cob_placed := gm.grid_manager.place_plant(cob, cob_gp.y, cob_gp.x)
	gm.add_child(cob)
	var multi_ok: bool = cob_placed and LawnPotionService.get_entry(cob_gp).is_empty() and LawnPotionService.get_entry(cob_gp + Vector2i.RIGHT).is_empty() and cob.get_meta(LawnPotionService.META_POISONED, "") == IZombiePotionCatalog.RAGE
	var cat_gp := Vector2i(8, 4)
	var cat_spawn := LawnPotionService._place_entry(gm.grid_manager, cat_gp, IZombiePotionCatalog.CATALYST, false, 0.0)
	var cat := pea_ps.instantiate() as PlantBase
	cat.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	var before_sun := gm.current_sun
	var cat_placed := gm.grid_manager.place_plant(cat, cat_gp.y, cat_gp.x)
	gm.add_child(cat)
	var cat_ok := cat_spawn and cat_placed and cat.is_active and cat.tint_comp.has_factor("lawn_potion") and LawnPotionService.get_entry(cat_gp).is_empty() and gm.current_sun == before_sun + 30
	_ok(r, low_ok and gel_ok and cloak_ok and multi_ok and cat_ok, "B2-1A: all costs and all four potion types absorb immediately; multi-cell first dose; real card placement", "low=%s gel=%s cloak=%s cob=%s cat=%s" % [low_ok, gel_ok, cloak_ok, multi_ok, cat_ok])
	# Ash & row flame destroy potions
	LawnPotionService._place_entry(gm.grid_manager, Vector2i(6, 0), IZombiePotionCatalog.CLOAK, false, 0.0)
	var row_hit: int = LawnPotionService.destroy_in_row(gm.grid_manager, 0)
	LawnPotionService.reset_battle()
	var ice_gp := Vector2i(5, 2)
	var puddle_gp := Vector2i(6, 1)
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
	# Underground digger skips surface potion; surfaced digger drinks it; gargantuar/giga_gargantuar spawn no flying head on death.
	var dig_gp := Vector2i(8, 3)
	var dig_cell: Cell = gm.grid_manager.get_cell(dig_gp.y, dig_gp.x)
	dig_cell.set_terrain_type(TerrainRule.TerrainType.GRASS)
	if dig_cell.current_plant != null and is_instance_valid(dig_cell.current_plant): dig_cell.current_plant.free()
	dig_cell.current_plant = null; dig_cell.is_occupied = false; dig_cell.remove_meta(LawnPotionService.META_CELL_LOCK_MS)
	var dig_placed := LawnPotionService._place_entry(gm.grid_manager, dig_gp, IZombiePotionCatalog.RAGE, false, 0.0)
	var dig_sc := load("res://scenes/zombies/digger.tscn") as PackedScene
	var dig_z := dig_sc.instantiate() as ZombieBase
	dig_z.setup(dr.call("get_zombie", "digger") as ZombieData)
	dig_z.row = dig_gp.y
	dig_z.position = gm.grid_manager.grid_to_world(dig_gp.y, dig_gp.x)
	dig_z.set_process(false)
	gm.add_child(dig_z)
	LawnPotionService.tick(gm.grid_manager, 0.05)
	var dig_skip_ok := dig_placed and ZombieExtendedTraits.is_underground(dig_z) and not LawnPotionService.get_entry(dig_gp).is_empty()
	dig_z.trait_state["digger_phase"] = "surface_left"
	LawnPotionService.tick(gm.grid_manager, 0.05)
	var dig_drink_ok := LawnPotionService.get_entry(dig_gp).is_empty() and dig_z.has_meta(IZombiePotionCombat.RAGE)
	dig_z.is_active = false
	dig_z.free()
	var garg_ok := true
	for gid: String in ["gargantuar", "giga_gargantuar"]:
		var gl := ZombieVisualAssets.get_sprite_layout(gid)
		var gd := ZombieVisualAssets.get_death_frames(gid)
		var fx_holder := Node2D.new()
		gm.add_child(fx_holder)
		ZombieDeathFX.spawn_normal_death(fx_holder, Vector2(600, 300), null, Color.WHITE, Vector2.ONE, false, gid)
		var no_head_fx := fx_holder.get_child_count() == 1
		fx_holder.free()
		garg_ok = garg_ok and str(gl.get("head_part", "")) == "" and (not gd.has_animation("head_drop")) and no_head_fx
	_ok(r, dig_skip_ok and dig_drink_ok and garg_ok, "B2-1D: 矿工地下钻行不吸地表药水(出土后正常吸收)，巨人/红眼巨人死亡不飞头", "skip=%s drink=%s garg=%s" % [dig_skip_ok, dig_drink_ok, garg_ok])
	await r.call("_free_game", gm)
	LawnPotionService.reset_battle()
	_ok(r, cap_ok and low_ok and gel_ok and row_hit == 1,
		"B2-1: potion cap, all-cost absorption, no overlap, no refund, ash removal",
		"cap=%s low=%s gel=%s row=%d" % [cap_ok, low_ok, gel_ok, row_hit])
	await _test_b2_lawn_potion_scaling_and_mechanics(r)


static func _test_b2_lawn_potion_scaling_and_mechanics(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	# 1. Difficulty tiers & Ascension boundaries & Travel round independence
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "casual", 9001)
	var d0 := LawnPotionScalingHelper.resolve_tier_index(rd)
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9001)
	RunMetaHelper.set_ascension(rd, 6); var a6 := LawnPotionScalingHelper.resolve_tier_index(rd)
	RunMetaHelper.set_ascension(rd, 7); var a7 := LawnPotionScalingHelper.resolve_tier_index(rd)
	RunMetaHelper.set_ascension(rd, 11); var a11 := LawnPotionScalingHelper.resolve_tier_index(rd)
	RunMetaHelper.set_ascension(rd, 12); var a12 := LawnPotionScalingHelper.resolve_tier_index(rd)
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "hard", 9001)
	var d2 := LawnPotionScalingHelper.resolve_tier_index(rd)
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "nightmare", 9001)
	var d3 := LawnPotionScalingHelper.resolve_tier_index(rd)
	rd.set("current_act", 1)
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 1}); var tr1 := LawnPotionScalingHelper.resolve_progress_stage(rd)
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 6}); var tr6 := LawnPotionScalingHelper.resolve_progress_stage(rd)
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 7}); var tr7 := LawnPotionScalingHelper.resolve_progress_stage(rd)
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 12}); var tr12 := LawnPotionScalingHelper.resolve_progress_stage(rd)
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 13}); var tr13 := LawnPotionScalingHelper.resolve_progress_stage(rd)
	RunModifierHelper.set_mod(rd, "travel", {"active": true, "round": 19}); var tr19 := LawnPotionScalingHelper.resolve_progress_stage(rd)
	RunModifierHelper.set_mod(rd, "travel", {})
	var tier_ok := d0 == 0 and a6 == 1 and a7 == 2 and a11 == 2 and a12 == 3 and d2 == 2 and d3 == 3 and tr1 == 1 and tr6 == 1 and tr7 == 2 and tr12 == 2 and tr13 == 3 and tr19 == 3
	_ok(r, tier_ok, "B2-1S: 四档难度/升阶(A6/A7/A11/A12)/旅行轮数(1/6/7/12/13/19)分档准确且不回退")

	# 2. Combat mechanics: GEL formula + caps + magnet, CLOAK ranged immunity + range 50% + Boss cap,
	#    Cob reload +25%, RAGE bite mult + 2.2x speed cap, CATALYST death blast & 0-cost refund
	rd.call("start_brain_run", "ocd", ["peashooter", "wallnut", "puff_shroom", "cob_cannon"], "day_frontyard", "normal", 9002)
	RunMetaHelper.set_ascension(rd, 0); rd.set("current_act", 3)
	var gm: GameManager = await _spawn_gm(r)
	var params := LawnPotionScalingHelper.get_battle_params(rd)
	var basic_z: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	basic_z.setup(dr.call("get_zombie", "basic") as ZombieData); basic_z.custom_hp_mult = 1.0; gm.add_child(basic_z)
	LawnPotionZombieFx.apply_to_zombie(basic_z, IZombiePotionCatalog.GEL, false, rd)
	var basic_sh := float(basic_z.get_meta(IZombiePotionCombat.SHIELD, 0.0))
	var bucket_z: ZombieBase = (load("res://scenes/zombies/bucket.tscn") as PackedScene).instantiate() as ZombieBase
	bucket_z.setup(dr.call("get_zombie", "bucket") as ZombieData); bucket_z.custom_hp_mult = 4.0; gm.add_child(bucket_z)
	LawnPotionZombieFx.apply_to_zombie(bucket_z, IZombiePotionCatalog.GEL, false, rd)
	var bucket_sh := float(bucket_z.get_meta(IZombiePotionCombat.SHIELD, 0.0))
	var garg_z: ZombieBase = (load("res://scenes/zombies/gargantuar.tscn") as PackedScene).instantiate() as ZombieBase
	garg_z.setup(dr.call("get_zombie", "gargantuar") as ZombieData); garg_z.custom_hp_mult = 5.0; gm.add_child(garg_z)
	LawnPotionZombieFx.apply_to_zombie(garg_z, IZombiePotionCatalog.GEL, false, rd)
	var garg_sh := float(garg_z.get_meta(IZombiePotionCombat.SHIELD, 0.0))
	garg_z.is_boss = true; garg_z.remove_meta(IZombiePotionCombat.SHIELD)
	LawnPotionZombieFx.apply_to_zombie(garg_z, IZombiePotionCatalog.CLOAK, false, rd)
	var boss_cloak := float(garg_z.get_meta(IZombiePotionCombat.CLOAK, 0.0))
	var gel_z_ok := basic_sh <= 100.0 and bucket_sh > 500.0 and bucket_sh < 1000.0 and is_equal_approx(garg_sh, 2200.0) and boss_cloak <= 2.0
	# Puddle must NOT downgrade stronger shield
	LawnPotionZombieFx.apply_to_zombie(garg_z, IZombiePotionCatalog.GEL, false, rd)
	var before_puddle_sh := float(garg_z.get_meta(IZombiePotionCombat.SHIELD, 0.0))
	LawnPotionZombieFx.apply_to_zombie(garg_z, IZombiePotionCatalog.GEL, true, rd)
	var no_downgrade_ok := is_equal_approx(float(garg_z.get_meta(IZombiePotionCombat.SHIELD, 0.0)), before_puddle_sh)

	# RAGE bite mult & 2.2x speed cap (fast unit not slowed down)
	LawnPotionZombieFx.apply_to_zombie(basic_z, IZombiePotionCatalog.RAGE, false, rd)
	var bite_ok := is_equal_approx(IZombiePotionCombat.bite_speed(basic_z), 1.40)
	basic_z.speed_factors.set_factor("test_fast", 2.5)
	var cap_no_slow := is_equal_approx(LawnPotionZombieFx.compute_capped_speed_factor(basic_z, IZombiePotionCombat.RAGE, 1.4), 1.0)
	basic_z.is_active = false; bucket_z.is_active = false; garg_z.is_active = false
	basic_z.free(); bucket_z.free(); garg_z.free()

	# Plant GEL caps & Cob reload +25% & CLOAK ranged immunity + range 50%
	var gnut: PlantBase = (load("res://scenes/plants/giant_wallnut.tscn") as PackedScene).instantiate() as PlantBase
	gnut.setup(dr.call("get_plant", "giant_wallnut") as PlantData, 4, 0, 0); gm.add_child(gnut)
	var gnut_sh := LawnPotionScalingHelper.compute_plant_gel_shield(gnut)
	gnut.free()
	var cob_r: CobCannon = (load("res://scenes/plants/cob_cannon.tscn") as PackedScene).instantiate() as CobCannon
	cob_r.setup(dr.call("get_plant", "cob_cannon") as PlantData, 1, 0, 0); gm.add_child(cob_r)
	var r0 := cob_r._get_reload_duration()
	cob_r.set_meta(LawnPotionPlantFx.META_POISONED, IZombiePotionCatalog.GEL)
	var r1 := cob_r._get_reload_duration()
	cob_r.free()
	var pea_c: Peashooter = (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as Peashooter
	pea_c.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0); gm.add_child(pea_c)
	pea_c.set_meta(LawnPotionPlantFx.META_POISONED, IZombiePotionCatalog.CLOAK)
	pea_c.set_meta(LawnPotionPlantFx.META_CLOAK_UNTIL_MS, BattleClock.now_ms() + 4000)
	var hp0 := pea_c.current_health
	var att_r := Node.new(); att_r.set_meta("_is_ranged_attack", true)
	pea_c.take_damage(50.0, att_r); att_r.free()
	var ranged_blk := is_equal_approx(pea_c.current_health, hp0)
	pea_c.take_damage(50.0, null)
	var melee_hit := pea_c.current_health < hp0
	var rng_half := is_equal_approx(pea_c._get_effective_range(), 450.0)
	pea_c.free()

	# CATALYST death blast (defender half dmg, deduplicated multi-cell, escape/timeout skipped) & 0-cost refund
	var cell_p := gm.grid_manager.get_cell(1, 5); cell_p.set_terrain_type(TerrainRule.TerrainType.GRASS)
	var cell_u := gm.grid_manager.get_cell(0, 5); cell_u.set_terrain_type(TerrainRule.TerrainType.GRASS)
	var p_mid: PlantBase = (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	p_mid.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	gm.grid_manager.place_plant(p_mid, 1, 5); gm.add_child(p_mid)
	var p_up: PlantBase = (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	p_up.setup(dr.call("get_plant", "wallnut") as PlantData, 1, 0, 0)
	gm.grid_manager.place_plant(p_up, 0, 5); gm.add_child(p_up)
	var m_hp0 := p_mid.current_health; var u_hp0 := p_up.current_health
	var cat_z: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	cat_z.setup(dr.call("get_zombie", "basic") as ZombieData)
	cat_z.position = gm.grid_manager.grid_to_world(1, 5); gm.add_child(cat_z)
	LawnPotionZombieFx.apply_to_zombie(cat_z, IZombiePotionCatalog.CATALYST, false, rd)
	var blast_hits := LawnPotionService.on_zombie_died(gm.grid_manager, cat_z)
	var repeat_hits := LawnPotionService.on_zombie_died(gm.grid_manager, cat_z)
	var blast_ok := blast_hits == 2 and repeat_hits == 0 and is_equal_approx(m_hp0 - p_mid.current_health, 66.0) and is_equal_approx(u_hp0 - p_up.current_health, 440.0)
	cat_z.is_active = false; cat_z.free()
	var puff0: PlantBase = (load("res://scenes/plants/puff_shroom.tscn") as PackedScene).instantiate() as PlantBase
	puff0.setup(dr.call("get_plant", "puff_shroom") as PlantData, 1, 0, 0); puff0.set_meta("actual_sun_paid", 0)
	var zero_ref := LawnPotionScalingHelper.compute_plant_catalyst_refund(puff0)
	puff0.free()
	await r.call("_free_game", gm)
	_ok(r, gel_z_ok and no_downgrade_ok and bite_ok and cap_no_slow and is_equal_approx(gnut_sh, 4000.0) and r1 > r0 * 1.20 and ranged_blk and melee_hit and rng_half and blast_ok and zero_ref == 0,
		"B2-1M: 骨胶折算盾/上限/不降级、狂热啃咬与2.2x限幅、玉米炮装填+25%、隐雾免远程/射程50%、催化死亡炸防半伤及0费不返阳",
		"gz=%s nd=%s b=%s c=%s gnut=%.0f r=%.1f->%.1f rng=%s bl=%s zr=%d" % [gel_z_ok, no_downgrade_ok, bite_ok, cap_no_slow, gnut_sh, r0, r1, rng_half, blast_ok, zero_ref])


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
