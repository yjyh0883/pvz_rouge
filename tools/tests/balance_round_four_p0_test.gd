extends RefCounted
class_name BalanceRoundFourP0Test

## 第四轮平衡 P0（确定性机制与契约修复）专项回归测试

const NEW_UNIQUE_ITEMS: Array[String] = [
	"zen_bug_spray", "zen_fertilizer", "brain_magnet",
	"living_trowel", "bugle_pocketwatch", "parabolic_rangefinder",
	"lawn_engine_badge", "emp_armor_core", "amber_lure",
	"anchor_amulet", "lotus_cradle", "spore_bell",
	"lucky_dice", "hail_anvil",
]


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


static func run(r: Node) -> void:
	print("\n---------- W. 第四轮平衡 P0 专项回归 ----------")
	await _test_newspaper_overkill(r)
	await _test_early_boss_caps_and_cob(r)
	_test_unique_items_and_shop_roof(r)
	_test_pricing_multipliers(r)
	await _test_plant_parity(r)
	await _test_supernova_unified_true_damage(r)
	RunData.reset_run()
	BuildCombatEngine.reset_wave_counters()
	await r.get_tree().process_frame


static func _test_newspaper_overkill(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 64001)
	var zd: ZombieData = DataRegistry.get_zombie("newspaper")
	var ps: PackedScene = load("res://scenes/zombies/newspaper.tscn") as PackedScene
	var host := Node2D.new()
	r.get_tree().root.add_child(host)

	var z_pea := ps.instantiate() as ZombieBase
	z_pea.position = Vector2(900, 300); z_pea.setup(zd); host.add_child(z_pea)
	var z_trap := ps.instantiate() as ZombieBase
	z_trap.position = Vector2(900, 300); z_trap.setup(zd); host.add_child(z_trap)
	var z_crush := ps.instantiate() as ZombieBase
	z_crush.position = Vector2(900, 300); z_crush.setup(zd); host.add_child(z_crush)
	await r.get_tree().process_frame

	z_pea.take_damage(1800.0, "normal")
	var pea_blocked: bool = z_pea.is_active and z_pea.armor_broken and is_equal_approx(z_pea.current_health, 200.0)
	z_trap.take_damage(1800.0, "trap")
	var trap_killed: bool = not z_trap.is_active
	z_crush.take_damage(1800.0, "crush")
	var crush_killed: bool = not z_crush.is_active

	RunData.add_item("curse_iron_carapace")
	var curse_crush_ok: bool = is_equal_approx(CurseItemEffects.get_armor_hit_mult("crush", RunData), 1.0)

	host.queue_free()
	await r.get_tree().process_frame
	_ok(r, pea_blocked and trap_killed and crush_killed and curse_crush_ok,
		"R4-P0-1: 读报僵尸普通直射防溢出保留，窝瓜(trap)/巨坚果(crush)穿透直杀且冥甲咒不扣滚压",
		"pea=%s trap=%s crush=%s curse=%s" % [str(pea_blocked), str(trap_killed), str(crush_killed), str(curse_crush_ok)])


static func _test_early_boss_caps_and_cob(r: Node) -> void:
	RunData.start_brain_run("ocd", ["explode_o_nut", "cob_cannon"], "day_frontyard", "normal", 64002)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		_ok(r, false, "R4-P0-2: 游戏场景加载")
		return
	gm.zombie_spawner.set_process(false)
	gm.wave_director.set_process(false)
	BuildCombatEngine.reset_wave_counters()

	var bb_zd: ZombieData = DataRegistry.get_zombie("frontyard_bucket_breaker")
	var bb_ps: PackedScene = load("res://scenes/zombies/frontyard_bucket_breaker.tscn") as PackedScene

	var z1 := bb_ps.instantiate() as ZombieBase
	z1.is_boss = true; z1.row = 2; z1.position = Vector2(700, 360)
	z1.setup(bb_zd); gm.add_child(z1)
	var max1: float = ZombieAffix.get_effective_max_total_hp(z1)
	var enut := (load("res://scenes/plants/explode_o_nut.tscn") as PackedScene).instantiate() as ExplodeONut
	enut.grid_pos = Vector2i(4, 2); enut.position = Vector2(680, 360)
	enut.setup(DataRegistry.get_plant("explode_o_nut"), 1, 0, 0); gm.add_child(enut)
	enut.call("_detonate")
	var rem1: float = z1.current_health + z1.current_armor_health
	var enut_capped: bool = z1.is_active and absf(rem1 - max1 * 0.50) < 1.0

	var z2 := bb_ps.instantiate() as ZombieBase
	z2.is_boss = true; z2.row = 2; z2.position = Vector2(700, 360)
	z2.setup(bb_zd); gm.add_child(z2)
	var max2: float = ZombieAffix.get_effective_max_total_hp(z2)
	var cob := (load("res://scenes/plants/cob_cannon.tscn") as PackedScene).instantiate() as CobCannon
	cob.grid_pos = Vector2i(1, 2); cob.position = Vector2(360, 360)
	cob.setup(DataRegistry.get_plant("cob_cannon"), 4, 0, 0); gm.add_child(cob)
	var grave_cell: Cell = gm.grid_manager.get_cell(2, 5)
	grave_cell.set_terrain_type(TerrainRule.TerrainType.GRAVE)
	var missile := CobMissile.new()
	missile.setup(Vector2(360, 300), grave_cell.position, 1800.0, 155.0 * 1.25, cob)
	gm.add_child(missile)
	var before_ash: int = BuildCombatEngine.wave_ash_kills
	z2.position = grave_cell.position + Vector2(10, 0)
	missile.call("_deal_aoe_damage")
	var rem2: float = z2.current_health + z2.current_armor_health
	var cob_capped: bool = z2.is_active and absf(rem2 - max2 * 0.45) < 1.0
	var cob_stunned: bool = z2.is_stunned
	var grave_broken: bool = grave_cell.terrain_type == TerrainRule.TerrainType.GRASS
	var no_ash_hook: bool = BuildCombatEngine.wave_ash_kills == before_ash

	var cob_t3: Dictionary = PlantGrowthService.get_tier_trait("cob_cannon", 3)
	var cob_t4: Dictionary = PlantGrowthService.get_tier_trait("cob_cannon", 4)
	var traits_ok: bool = (not cob_t3.is_empty()) and (not cob_t4.is_empty()) and str(cob_t3["title"]) == "重型玉米弹" and str(cob_t4["title"]) == "裂空核爆"

	cob.queue_free(); missile.queue_free()
	await r.call("_free_game", gm)
	_ok(r, enut_capped and cob_capped and cob_stunned and grave_broken and no_ash_hook and traits_ok,
		"R4-P0-2: 爆炸坚果38%限伤、加农炮45%限伤/炸墓/4阶眩晕/不触发余震且补齐3/4阶特性",
		"enut=%s(%.1f/%.1f) cob=%s(%.1f/%.1f) stun=%s grave=%s noash=%s tr=%s" % [str(enut_capped), rem1, max1 * 0.62, str(cob_capped), rem2, max2 * 0.55, str(cob_stunned), str(grave_broken), str(no_ash_hook), str(traits_ok)])


static func _test_unique_items_and_shop_roof(r: Node) -> void:
	var all_unique := true
	var bad_id := ""
	for iid in NEW_UNIQUE_ITEMS:
		var it: ItemData = DataRegistry.get_item(iid)
		if it == null or not PostBattleLootHelper.is_unique_item(iid) or PostBattleLootHelper.can_offer_item(it, [iid]):
			all_unique = false
			bad_id = iid
			break
	var heavy_ok: bool = PostBattleLootHelper.can_offer_item(DataRegistry.get_item("heavy_pea"), ["heavy_pea"])
	var shop_src := FileAccess.get_file_as_string("res://scripts/roguelike/shop_service.gd")
	var no_cabbage: bool = not ("cabbage_pult" in shop_src)
	_ok(r, all_unique and heavy_ok and no_cabbage,
		"R4-P0-3: 14件机制饰品全部唯一禁重刷、heavy_pea保留可叠2件且商店移除cabbage_pult",
		"uniq=%s(bad=%s) heavy=%s no_cab=%s" % [str(all_unique), bad_id, str(heavy_ok), str(no_cabbage)])


static func _test_pricing_multipliers(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 64003)
	var it := ItemData.new()
	it.price = 100
	var prices: Dictionary = {}
	for rar in ["common", "rare", "epic", "legend"]:
		it.rarity = rar
		prices[rar] = EconomyService.get_item_offer_price(it, 1)
	var ok_p: bool = int(prices["common"]) == 100 and int(prices["rare"]) == 115 and int(prices["epic"]) == 130 and int(prices["legend"]) == 140
	_ok(r, ok_p, "R4-P0-4: 饰品品质定价倍率 common=1.00 / rare=1.15 / epic=1.30 / legend=1.40", str(prices))


static func _test_plant_parity(r: Node) -> void:
	var host := Node2D.new()
	r.get_tree().root.add_child(host)
	var pm := (load("res://scenes/plants/potato_mine.tscn") as PackedScene).instantiate() as PotatoMine
	pm.setup(DataRegistry.get_plant("potato_mine"), 3, 0, 0); host.add_child(pm)
	var pm3_ok: bool = is_equal_approx(pm.get_arm_duration(), 7.0)
	pm.star_level = 4
	var pm4_ok: bool = is_equal_approx(pm.get_arm_duration(), 4.0)
	var pm_desc_ok: bool = str(PlantGrowthService.get_tier_trait("potato_mine", 3)["desc"]).contains("7s") and str(PlantGrowthService.get_tier_trait("potato_mine", 4)["desc"]).contains("4s")

	var mp_desc_ok: bool = str(PlantGrowthService.get_tier_trait("melon_pult", 3)["desc"]).contains("50%") and str(PlantGrowthService.get_tier_trait("melon_pult", 4)["desc"]).contains("60%")
	var wm_desc_ok: bool = str(PlantGrowthService.get_tier_trait("winter_melon", 3)["desc"]).contains("45%") and str(PlantGrowthService.get_tier_trait("winter_melon", 4)["desc"]).contains("55%")
	var lob_src := FileAccess.get_file_as_string("res://scripts/plants/lob_pult.gd")
	var lob_ok: bool = lob_src.contains("0.60 if star_level >= 4 else (0.50 if star_level >= 3 else 0.325)") and lob_src.contains("0.55 if star_level >= 4 else (0.45 if star_level >= 3 else 0.325)")

	host.queue_free()
	await r.get_tree().process_frame
	_ok(r, pm3_ok and pm4_ok and pm_desc_ok and mp_desc_ok and wm_desc_ok and lob_ok,
		"R4-P0-5: 土豆雷7s/4s、西瓜50%/60%、冰瓜45%/55%实装与升阶描述一致",
		"pm=%s/%s/%s mp=%s wm=%s lob=%s" % [str(pm3_ok), str(pm4_ok), str(pm_desc_ok), str(mp_desc_ok), str(wm_desc_ok), str(lob_ok)])


static func _test_supernova_unified_true_damage(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 64004)
	RunData.add_item("sun_supernova")
	RunData.apply_stat_deltas({"damage_pct": 0.50})
	PowerCurseItemEffects.reset_wave_counters(RunData)
	BattleClock.reset()
	BattleMetricsService.reset_run_history()
	BattleMetricsService.begin_battle(RunData, null, {"id": "calm"}, 1)

	var gm_scr := GDScript.new()
	gm_scr.source_code = "extends Node2D\nvar current_sun: int = 350\n"
	gm_scr.reload()
	var gm_dummy := Node2D.new()
	gm_dummy.set_script(gm_scr)
	r.get_tree().root.add_child(gm_dummy)

	var z_ps := load("res://scenes/zombies/bucket.tscn") as PackedScene
	var zb := z_ps.instantiate() as ZombieBase
	zb.position = Vector2(820, 300); zb.custom_hp_mult = 5.0
	zb.setup(DataRegistry.get_zombie("bucket"))
	r.get_tree().root.add_child(zb)
	var bb_ps := load("res://scenes/zombies/frontyard_bucket_breaker.tscn") as PackedScene
	var boss := bb_ps.instantiate() as ZombieBase
	boss.is_boss = true; boss.position = Vector2(840, 300)
	boss.setup(DataRegistry.get_zombie("frontyard_bucket_breaker"))
	r.get_tree().root.add_child(boss)
	await r.get_tree().process_frame

	var expected_dmg: float = 180.0 * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)) * 0.60)
	var hp0: float = zb.current_health
	var arm0: float = zb.current_armor_health
	var b_max: float = ZombieAffix.get_effective_max_total_hp(boss)
	var b_arm0: float = boss.current_armor_health
	var b_hp0: float = boss.current_health
	var f1: int = PowerCurseItemEffects.on_sun_collected(gm_dummy, 120, RunData)
	var metrics_snap: Dictionary = BattleMetricsService.finish_battle(true, 4, 0)
	var by_t: Dictionary = metrics_snap.get("damage_by_type", {}) as Dictionary
	var true_logged: bool = float(by_t.get("true", 0.0)) > 0.0
	var zb_ok: bool = is_equal_approx(zb.current_armor_health, arm0) and absf((hp0 - zb.current_health) - expected_dmg) < 1.0
	var boss_loss: float = (b_arm0 + b_hp0) - (boss.current_armor_health + boss.current_health)
	var boss_ok: bool = boss_loss <= b_max * 0.38 + 1.0 and absf(boss_loss - minf(expected_dmg, b_max * 0.38)) < 1.0
	var f_icd: int = PowerCurseItemEffects.on_sun_collected(gm_dummy, 10, RunData)
	var pool_kept: bool = int(RunModifierHelper.get_mods(RunData).get("supernova_pool", 0)) == 80
	BattleClock.advance_ms(850)
	var f2: int = PowerCurseItemEffects.on_sun_collected(gm_dummy, 10, RunData)

	gm_dummy.queue_free(); zb.queue_free(); boss.queue_free()
	await r.get_tree().process_frame
	_ok(r, f1 == 1 and f_icd == 0 and f2 == 1 and pool_kept and zb_ok and boss_ok and true_logged,
		"R4-P0-6: 超新星真伤走take_damage并入统计、60%伤加、0.8s ICD留池且遵守早期Boss 38%限伤",
		"f=%d/%d/%d pool=%s zb=%s boss=%s(%.1f/%.1f) log=%s" % [f1, f_icd, f2, str(pool_kept), str(zb_ok), str(boss_ok), boss_loss, b_max * 0.38, str(true_logged)])
