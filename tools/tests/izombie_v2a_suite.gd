extends RefCounted
class_name IZombieV2ASuite

## 「我是僵尸」V2-A 回归测试：兵营升阶/刷新、亡语炼金+8新遗物、4实验/3融合、存档往返与V1兼容

const SCENE: PackedScene = preload("res://scenes/izombie_game.tscn")
const SEED: int = 812026


static func _ok(r: Node, cond: bool, title: String, extra: String = "") -> void:
	r.call("_ok", cond, title, extra)


static func run(r: Node) -> void:
	print("\n--- [Suite IZombieV2A] 兵营升阶、亡语炼金、16遗物与4实验3融合 ---")
	await _test_upgrades_and_reroll(r)
	await _test_alchemy_and_relics(r)
	await _test_lab_and_fusions(r)
	await _test_save_and_legacy(r)
	IZombieMode.exit()
	IZombieSaveService.clear()
	await r.get_tree().process_frame


static func _spawn(r: Node) -> IZombieGameManager:
	var mgr: IZombieGameManager = SCENE.instantiate() as IZombieGameManager
	r.get_tree().root.add_child(mgr)
	return mgr


static func _test_upgrades_and_reroll(r: Node) -> void:
	IZombieMode.enter(2, SEED)
	IZombieMode.zomboss_coins = 2000
	var mgr: IZombieGameManager = _spawn(r)
	await r.get_tree().process_frame
	IZombieMode.supply_offers = IZombieRogueRuntime.roll_shop_offers(2, SEED, 0)
	var old_offers: Dictionary = IZombieMode.supply_offers.duplicate(true)
	var rr_cost0: int = IZombieUpgradeService.get_reroll_cost()
	var rr_ok: bool = IZombieUpgradeService.reroll_shop(2, SEED)
	var rr_cost1: int = IZombieUpgradeService.get_reroll_cost()
	var rr_changed: bool = rr_cost0 == 25 and rr_cost1 == 40 and IZombieMode.supply_offers != old_offers

	var up_ok: bool = IZombieUpgradeService.buy_upgrade("imp") \
		and IZombieUpgradeService.buy_upgrade("basic") \
		and IZombieUpgradeService.buy_upgrade("polevault") \
		and IZombieUpgradeService.buy_upgrade("bucket") \
		and IZombieUpgradeService.buy_upgrade("digger") \
		and IZombieUpgradeService.buy_upgrade("balloon") \
		and IZombieUpgradeService.buy_upgrade("jackinthebox") \
		and IZombieUpgradeService.buy_upgrade("dancing") \
		and IZombieUpgradeService.buy_upgrade("cone")
	IZombieMode.zomboss_coins = 999
	mgr.current_sun = 2000

	# imp ★2: death +10 sun
	var imp_z: ZombieBase = mgr.try_deploy_zombie("imp", mgr.grid_manager.grid_to_world(0, 5))["zombie"] as ZombieBase
	var sun0: int = mgr.current_sun
	IZombieUpgradeService.on_zombie_died(mgr, imp_z)
	var imp_ok: bool = mgr.current_sun == sun0 + 10

	# basic ★2: kill sun producer +20 sun
	var sf: Node = IZombieBoardHelper.spawn_board_plant(mgr, mgr.grid_manager, mgr._plant_scene_cache, "sunflower", 0, 0)
	var b_z: ZombieBase = mgr.try_deploy_zombie("basic", mgr.grid_manager.grid_to_world(0, 5))["zombie"] as ZombieBase
	b_z.set_meta(IZombiePotionCombat.BITING, true)
	var sun_b0: int = mgr.current_sun
	IZombieCombatHooks.on_lethal_bite(sf as Node2D, b_z)
	var basic_ok: bool = mgr.current_sun == sun_b0 + 20

	# polevault ★2: 1.2s 90% DR after vault landing
	var pv_z: ZombieBase = mgr.try_deploy_zombie("polevault", mgr.grid_manager.grid_to_world(1, 5))["zombie"] as ZombieBase
	IZombieUpgradeService.on_polevault_landed(pv_z)
	var dr_dmg: float = IZombiePotionCombat.absorb(pv_z, 100.0)
	var pv_ok: bool = is_equal_approx(dr_dmg, 10.0)

	# bucket ★2: first magnet pull halves armor, second strips fully
	var bk_z: ZombieBase = mgr.try_deploy_zombie("bucket", mgr.grid_manager.grid_to_world(2, 5))["zombie"] as ZombieBase
	var bk_arm0: float = bk_z.current_armor_health
	var mag: MagnetShroom = (load("res://scenes/plants/magnet_shroom.tscn") as PackedScene).instantiate() as MagnetShroom
	mag.setup(DataRegistry.get_plant("magnet_shroom"), 1, 0, 0)
	mgr.add_child(mag)
	mag.position = bk_z.position
	mag.call("_strip_target", bk_z, 1)
	var bk_half_ok: bool = absf(bk_z.current_armor_health - bk_arm0 * 0.5) < 1.0
	mag.call("_strip_target", bk_z, 1)
	var bk_full_ok: bool = is_equal_approx(bk_z.current_armor_health, 0.0)
	mag.queue_free()

	# digger ★2: emerge +80 shield & faster bite
	var dg_z: ZombieBase = mgr.try_deploy_zombie("digger", mgr.grid_manager.grid_to_world(3, 5))["zombie"] as ZombieBase
	IZombieCombatHooks.on_digger_emerge(dg_z)
	var dg_ok: bool = dg_z.current_armor_health >= 80.0 and float(dg_z.trait_state.get("affix_bite_mult", 1.0)) <= 0.78

	# balloon ★2: wind shield blocks first hit
	var bl_z: ZombieBase = mgr.try_deploy_zombie("balloon", mgr.grid_manager.grid_to_world(4, 5))["zombie"] as ZombieBase
	var bl_ok: bool = is_equal_approx(IZombiePotionCombat.absorb(bl_z, 50.0), 0.0) and is_equal_approx(IZombiePotionCombat.absorb(bl_z, 50.0), 50.0)

	# jack ★2: 185px radius & +25 sun
	var jk_z: ZombieBase = mgr.try_deploy_zombie("jackinthebox", mgr.grid_manager.grid_to_world(1, 5))["zombie"] as ZombieBase
	var sun_j0: int = mgr.current_sun
	var jk_r_ok: bool = is_equal_approx(IZombieUpgradeService.get_jack_radius(jk_z), 185.0)
	IZombieUpgradeService.on_jack_detonated(jk_z)
	var jk_ok: bool = jk_r_ok and mgr.current_sun == sun_j0 + 25

	# dancing ★2: +120 shield + backup dancer +60 shield
	var dn_z: ZombieBase = mgr.try_deploy_zombie("dancing", mgr.grid_manager.grid_to_world(2, 5))["zombie"] as ZombieBase
	var dn_dancer: ZombieBase = IZombieBoardHelper.create_zombie(load("res://scenes/zombies/backup_dancer.tscn") as PackedScene, DataRegistry.get_zombie("backup_dancer"), 2, dn_z.position)
	mgr.add_child(dn_dancer)
	IZombieUpgradeService.apply_dancer_buffs(dn_dancer)
	var dn_ok: bool = dn_z.current_armor_health >= 120.0 and dn_dancer.current_armor_health >= 60.0

	# cone ★2: +22% HP/armor & +10% speed
	var cn_zd: ZombieData = DataRegistry.get_zombie("cone")
	var cn_z: ZombieBase = mgr.try_deploy_zombie("cone", mgr.grid_manager.grid_to_world(3, 5))["zombie"] as ZombieBase
	var cn_ok: bool = absf(cn_z.current_health / cn_zd.max_health - 1.22) < 0.02 and absf(cn_z.current_armor_health / cn_zd.armor_health - 1.22) < 0.02 and cn_z.speed_factors.get_product() >= 1.09

	mgr.free()
	_ok(r, rr_ok and rr_changed and up_ok and imp_ok and basic_ok and pv_ok and bk_half_ok and bk_full_ok and dg_ok and bl_ok and jk_ok and dn_ok and cn_ok,
		"IZV2A-1: 兵营★2升阶(9项质变+通用强化)与商店递增刷新生效",
		"rr=%s/%s imp=%s bas=%s pv=%s bk=%s/%s dg=%s bl=%s jk=%s dn=%s cn=%s" % [str(rr_ok), str(rr_changed), str(imp_ok), str(basic_ok), str(pv_ok), str(bk_half_ok), str(bk_full_ok), str(dg_ok), str(bl_ok), str(jk_ok), str(dn_ok), str(cn_ok)])


static func _test_alchemy_and_relics(r: Node) -> void:
	IZombieMode.enter(4, SEED)
	var doc_ok: bool = IZombieRogueCatalog.DOCTRINES.size() == 4 and str(IZombieRogueCatalog.DOCTRINES[3]["id"]) == "alchemy"
	var rel_ok: bool = IZombieRogueCatalog.RELICS.size() == 16
	IZombieRogueRuntime.set_doctrine("alchemy")
	for rid: String in ["grave_amp", "shroud_recycle", "alchemy_buckle", "frost_cleats", "miner_lamp", "disco_spotlight", "para_chute", "acid_catalyst"]:
		IZombieRogueRuntime.add_relic(rid)

	var mgr: IZombieGameManager = _spawn(r)
	await r.get_tree().process_frame
	mgr.current_sun = 2000
	var lim_cd_ok: bool = IZombiePotionRuntime.get_stage_limit() == 3 and absf(IZombiePotionRuntime.get_cooldown() - 3.9) < 0.05
	var buckle_ok: bool = IZombiePotionRuntime.get_belt_size() == 4 and IZombiePotionRuntime.get_brain_milestone() == 6
	var grave_ok: bool = is_equal_approx(IZombieRogueRuntime.get_grave_cooldown(), 15.0) and is_equal_approx(IZombieRogueRuntime.get_grave_lifetime(), 9.0)
	var acid_ok: bool = is_equal_approx(IZombieRogueRuntime.get_acid_bonus_share(), 0.10) and is_equal_approx(IZombieRogueRuntime.get_catalyst_damage(), 220.0)
	var disco_ok: bool = IZombieRogueRuntime.get_effective_cost("dancing") == 215

	# para_chute & frost_cleats slow mult
	var pv_z: ZombieBase = mgr.try_deploy_zombie("polevault", mgr.grid_manager.grid_to_world(0, 5))["zombie"] as ZombieBase
	var cn_z: ZombieBase = mgr.try_deploy_zombie("cone", mgr.grid_manager.grid_to_world(1, 5))["zombie"] as ZombieBase
	var slow_ok: bool = is_equal_approx(IZombieRogueRuntime.get_slow_mult(pv_z), 0.0) and is_equal_approx(IZombieRogueRuntime.get_slow_mult(cn_z), 0.5)

	# miner_lamp: digger killing sun plant +15 sun (use land row 1; row 2 is water in Act 2)
	var sf: Node = IZombieBoardHelper.spawn_board_plant(mgr, mgr.grid_manager, mgr._plant_scene_cache, "sunflower", 1, 0)
	var dg_z: ZombieBase = mgr.try_deploy_zombie("digger", mgr.grid_manager.grid_to_world(1, 5))["zombie"] as ZombieBase
	dg_z.set_meta(IZombiePotionCombat.BITING, true)
	var ms0: int = mgr.current_sun
	IZombieCombatHooks.on_lethal_bite(sf as Node2D, dg_z)
	var miner_ok: bool = mgr.current_sun == ms0 + 15

	# alchemy splash (every 2nd >=75 paid death) & shroud_recycle (5 paid deaths -> +45 sun)
	var target_p: PlantBase = IZombieBoardHelper.spawn_board_plant(mgr, mgr.grid_manager, mgr._plant_scene_cache, "wallnut", 3, 4) as PlantBase
	var hp_p0: float = target_p.current_health
	var d_pos: Vector2 = target_p.position + Vector2(30.0, 0.0)
	var s_rec0: int = mgr.current_sun
	var deploy_pos: Vector2 = mgr.grid_manager.grid_to_world(3, 5)
	for i: int in range(5):
		var zc: ZombieBase = mgr.try_deploy_zombie("cone", deploy_pos)["zombie"] as ZombieBase
		zc.position = d_pos
		IZombieRogueRuntime.on_paid_zombie_died(mgr, zc)
	var splash_ok: bool = target_p.current_health < hp_p0 - target_p.max_effective_health * 0.30
	var shroud_ok: bool = mgr.current_sun == s_rec0 - 5 * 75 + 45

	mgr.free()
	_ok(r, doc_ok and rel_ok and lim_cd_ok and buckle_ok and grave_ok and acid_ok and disco_ok and slow_ok and miner_ok and splash_ok and shroud_ok,
		"IZV2A-2: 第4流派亡语炼金与8件新遗物(合计16件)全部生效",
		"doc=%s rel=%s lim=%s bck=%s grv=%s acid=%s dsc=%s slow=%s mnr=%s spl=%s shr=%s" % [str(doc_ok), str(rel_ok), str(lim_cd_ok), str(buckle_ok), str(grave_ok), str(acid_ok), str(disco_ok), str(slow_ok), str(miner_ok), str(splash_ok), str(shroud_ok)])


static func _test_lab_and_fusions(r: Node) -> void:
	# 1) culture experiment: adds potion, -20 on first brain only
	IZombieMode.enter(4, SEED)
	IZombieMode.zomboss_coins = 500
	IZombieMode.supply_offers = IZombieRogueRuntime.roll_shop_offers(4, SEED)
	var pot_id: String = str(IZombieMode.supply_offers["potions"][0]["id"])
	var cul_buy: bool = IZombieLabRuntime.buy_experiment(IZombieLabCatalog.EXP_CULTURE, pot_id)
	var cul_belt: bool = pot_id in IZombiePotionRuntime.belt
	IZombieMode.advance_stage()
	var pen_sun: int = IZombieLabRuntime.begin_stage()
	var b1: int = IZombieMode.record_brain_eaten()
	var b2: int = IZombieMode.record_brain_eaten()
	var cul_ok: bool = cul_buy and cul_belt and pen_sun == 0 and b1 == 10 and b2 == 30

	# 2) advance_line: white_line_col 5->4 and doctrine suppressed
	IZombieMode.enter(4, SEED)
	IZombieRogueRuntime.set_doctrine("alchemy")
	IZombieMode.zomboss_coins = 500
	IZombieMode.supply_offers = IZombieRogueRuntime.roll_shop_offers(4, SEED)
	var adv_buy: bool = IZombieLabRuntime.buy_experiment(IZombieLabCatalog.EXP_ADVANCE_LINE)
	IZombieMode.advance_stage()
	var adv_ok: bool = adv_buy and IZombieLabRuntime.get_white_line_col({"white_line_col": 5}) == 4 and IZombieRogueRuntime.get_potion_limit_bonus() == 0

	# 3) berserk_serum: -35 start sun & +22% HP/armor
	IZombieMode.enter(4, SEED)
	IZombieMode.zomboss_coins = 500
	IZombieMode.supply_offers = IZombieRogueRuntime.roll_shop_offers(4, SEED)
	var bsk_buy: bool = IZombieLabRuntime.buy_experiment(IZombieLabCatalog.EXP_BERSERK)
	IZombieMode.advance_stage()
	var mgr: IZombieGameManager = _spawn(r)
	await r.get_tree().process_frame
	mgr.start_stage(5)
	var bsk_sun_start: int = mgr.current_sun
	var cn_zd: ZombieData = DataRegistry.get_zombie("cone")
	var cn_z: ZombieBase = mgr.try_deploy_zombie("cone", mgr.grid_manager.grid_to_world(0, 5))["zombie"] as ZombieBase
	var bsk_sun_exp: int = IZombieMode.get_stage_base_sun(5) - 35
	var bsk_hp_ratio: float = (cn_z.current_health / cn_zd.max_health) if cn_z != null else 0.0
	var bsk_ok: bool = bsk_buy and bsk_sun_start == bsk_sun_exp and absf(bsk_hp_ratio - 1.22) < 0.02

	# 4) iz_bucket_catapult fusion +180 metal armor & 4.25s shoot cd (clear berserk experiment so base armor=180)
	IZombieLabRuntime.experiment_id = ""
	IZombieLabRuntime.experiment_stage = 0
	IZombieMode.zomboss_coins = 500
	IZombieRogueRuntime.unlock_extra_card("catapult")
	mgr.sync_hand_from_runtime()
	IZombieMode.supply_offers = IZombieRogueRuntime.roll_shop_offers(5, SEED)
	var bc_ok_buy: bool = IZombieLabRuntime.buy_fusion_recipe(IZombieLabCatalog.FUSE_BUCKET_CATAPULT, mgr.hand_ids)
	mgr.sync_hand_from_runtime()
	mgr.current_sun = 1000
	var bc_z: ZombieBase = mgr.try_deploy_zombie(IZombieLabCatalog.FUSE_BUCKET_CATAPULT, mgr.grid_manager.grid_to_world(1, 5)).get("zombie", null) as ZombieBase
	var bc_ok: bool = bc_ok_buy and bc_z != null and is_equal_approx(bc_z.current_armor_health, 180.0) and is_equal_approx(bc_z.strip_metal_armor(500.0), 180.0)
	mgr.free()

	# 5) iz_digger_jack fusion: 900 dmg burst on emerge once
	IZombieMode.enter(4, SEED)
	IZombieMode.zomboss_coins = 500
	var mgr2: IZombieGameManager = _spawn(r)
	await r.get_tree().process_frame
	mgr2.start_stage(4)
	IZombieMode.supply_offers = IZombieRogueRuntime.roll_shop_offers(4, SEED)
	var dj_ok_buy: bool = IZombieLabRuntime.buy_fusion_recipe(IZombieLabCatalog.FUSE_DIGGER_JACK, mgr2.hand_ids)
	mgr2.sync_hand_from_runtime()
	mgr2.current_sun = 1000
	var dj_z: ZombieBase = mgr2.try_deploy_zombie(IZombieLabCatalog.FUSE_DIGGER_JACK, mgr2.grid_manager.grid_to_world(1, 5))["zombie"] as ZombieBase
	var wn: PlantBase = IZombieBoardHelper.spawn_board_plant(mgr2, mgr2.grid_manager, mgr2._plant_scene_cache, "wallnut", 1, 0) as PlantBase
	dj_z.position = wn.position + Vector2(20.0, 0.0)
	var wn_hp0: float = wn.current_health
	IZombieCombatHooks.on_digger_emerge(dj_z)
	var wn_hp1: float = wn.current_health
	IZombieCombatHooks.on_digger_emerge(dj_z)
	var dj_ok: bool = dj_ok_buy and absf((wn_hp0 - wn_hp1) - 900.0) < 2.0 and is_equal_approx(wn.current_health, wn_hp1)
	mgr2.free()

	_ok(r, cul_ok and adv_ok and bsk_ok and bc_ok and dj_ok,
		"IZV2A-3: 全部4项实验与新增融合(抱桶投石/爆破矿工)生效",
		"cul=%s adv=%s bsk=%s(buy=%s sun=%d/%d hp=%.2f) bc=%s(buy=%s) dj=%s" % [str(cul_ok), str(adv_ok), str(bsk_ok), str(bsk_buy), mgr.current_sun if is_instance_valid(mgr) else -1, bsk_sun_exp, bsk_hp_ratio, str(bc_ok), str(bc_ok_buy), str(dj_ok)])


static func _test_save_and_legacy(r: Node) -> void:
	IZombieMode.enter(4, SEED)
	IZombieRogueRuntime.set_doctrine("alchemy")
	IZombieRogueRuntime.add_relic("alchemy_buckle")
	IZombiePotionRuntime.belt.assign([IZombiePotionCatalog.RAGE, IZombiePotionCatalog.GEL, IZombiePotionCatalog.ACID, IZombiePotionCatalog.CLOAK])
	IZombieUpgradeService.upgraded_cards.assign(["imp", "bucket"])
	IZombieUpgradeService.shop_reroll_count = 1
	IZombieMode.supply_offers = IZombieRogueRuntime.roll_shop_offers(4, SEED, 1)
	IZombieLabRuntime.fused = true
	IZombieLabRuntime.fused_id = IZombieLabCatalog.FUSE_DIGGER_JACK
	IZombieLabRuntime.experiment_id = IZombieLabCatalog.EXP_CULTURE
	IZombieLabRuntime.experiment_stage = 5
	var saved: bool = IZombieSaveService.save_checkpoint()
	IZombieMode.exit()
	var restored: bool = IZombieSaveService.restore_checkpoint()
	var rt_ok: bool = saved and restored and IZombieRogueRuntime.doctrine_id == "alchemy" \
		and IZombiePotionRuntime.belt.size() == 4 \
		and IZombieUpgradeService.upgraded_cards == ["imp", "bucket"] \
		and IZombieUpgradeService.shop_reroll_count == 1 \
		and IZombieLabRuntime.fused_id == IZombieLabCatalog.FUSE_DIGGER_JACK \
		and IZombieLabRuntime.experiment_id == IZombieLabCatalog.EXP_CULTURE

	# Legacy V1 save without new fields
	var legacy: Dictionary = IZombieSaveService.read_checkpoint()
	legacy.erase("upgrades")
	(legacy["lab"] as Dictionary).erase("experiment_id")
	(legacy["lab"] as Dictionary).erase("experiment_stage")
	(legacy["lab"] as Dictionary).erase("fused_id")
	var f: FileAccess = FileAccess.open(IZombieSaveService.SAVE_FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify(legacy))
	f.close()
	var leg_ok: bool = IZombieSaveService.restore_checkpoint() and IZombieUpgradeService.upgraded_cards.is_empty() and IZombieLabRuntime.fused_id == IZombieLabRuntime.FUSION_ID
	_ok(r, rt_ok and leg_ok, "IZV2A-4: V2-A存档往返(含4格药带/升阶/刷新/实验/融合)与旧V1兼容正常",
		"rt=%s leg=%s" % [str(rt_ok), str(leg_ok)])
