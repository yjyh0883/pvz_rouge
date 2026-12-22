extends RefCounted
class_name IZombieCardsSuite

## 「我是僵尸」原版 PvZ1 双态卡面接入 + Phase 2 肉鸽闭环回归测试


static func _ok(r: Node, cond: bool, title: String, extra: String = "") -> void:
	r.call("_ok", cond, title, extra)


static func run(r: Node) -> void:
	print("\n--- [Suite IZombieCards] 原版僵尸卡面与 Phase 2 肉鸽闭环 ---")

	# 1. 22 张双态卡面全部存在且 AtlasTexture 裁切正确
	IZombieCardAssets.clear_cache()
	var ids := IZombieCardAssets.get_all_known_ids()
	var bad_cards: Array[String] = []
	for zid in ids:
		var t_on := IZombieCardAssets.get_card_texture(zid, true) as AtlasTexture
		var t_off := IZombieCardAssets.get_card_texture(zid, false) as AtlasTexture
		if t_on == null or t_off == null:
			bad_cards.append(zid + ":null")
		elif t_on.region != Rect2(0, 0, 100, 60) or t_off.region != Rect2(0, 60, 100, 60):
			bad_cards.append(zid + ":region")
		elif t_on.atlas == null or t_on.atlas.get_size() != Vector2(100, 120):
			bad_cards.append(zid + ":size")
	_ok(r, ids.size() == 22 and bad_cards.is_empty(), "IZC-1: 22 张原版双态僵尸卡面(100×120)与亮/灰 AtlasTexture 全就绪", str(bad_cards))

	# 2. 6 张扩展卡在 DataRegistry 与 scenes/zombies/ 齐备
	var extra_ok := IZombieRogueCatalog.EXTRA_CARDS.size() == 6
	for c in IZombieRogueCatalog.EXTRA_CARDS:
		var zid := str(c["zombie_id"])
		if DataRegistry.get_zombie(zid) == null or not ResourceLoader.exists("res://scenes/zombies/%s.tscn" % zid) or not IZombieCardAssets.has_card_art(zid):
			extra_ok = false
	_ok(r, extra_ok, "IZC-2: 6 张扩展精锐僵尸卡(flag/newspaper/pogo/catapult/zomboni/gargantuar)场景与卡面齐全")

	# 3. 实时场景：双态卡面绑定、灰态切换、扩展卡招募双行布局、流派/遗物/狂暴号角/补给站
	var iz_scene := load("res://scenes/izombie_game.tscn") as PackedScene
	IZombieMode.enter(1, 20261221)
	var mgr := iz_scene.instantiate() as IZombieGameManager
	r.get_tree().root.add_child(mgr)
	await r.get_tree().process_frame
	await r.get_tree().process_frame

	mgr.current_sun = 100
	mgr._refresh_hud()
	await r.get_tree().process_frame
	var imp_art := mgr.hud._card_art_rects.get("imp") as TextureRect
	var dan_art := mgr.hud._card_art_rects.get("dancing") as TextureRect
	var imp_on_ok := imp_art != null and (imp_art.texture is AtlasTexture) and (imp_art.texture as AtlasTexture).region == Rect2(0, 0, 100, 60)
	var dan_off_ok := dan_art != null and (dan_art.texture is AtlasTexture) and (dan_art.texture as AtlasTexture).region == Rect2(0, 60, 100, 60)
	_ok(r, imp_on_ok and dan_off_ok, "IZC-3: 阳光100☀时低费卡(小鬼)显示亮态、高费卡(舞王)自动切原版灰态卡面")

	# 流派：尸海增殖（降费 10☀ + 第 3 只必双生）
	IZombieRogueRuntime.set_doctrine("swarm")
	mgr.current_sun = 500
	var z_cnt0 := r.get_tree().get_nodes_in_group("zombies").size()
	mgr.try_deploy_zombie("imp", mgr.grid_manager.grid_to_world(0, 5))
	mgr.try_deploy_zombie("imp", mgr.grid_manager.grid_to_world(0, 5))
	var sun_after_2 := mgr.current_sun
	mgr.try_deploy_zombie("imp", mgr.grid_manager.grid_to_world(0, 5))
	var z_cnt1 := r.get_tree().get_nodes_in_group("zombies").size()
	_ok(r, sun_after_2 == 470 and (z_cnt1 - z_cnt0) == 4, "IZC-4: 尸海增殖小鬼降费至15☀，第3只确定性双生(共生成4只)", "sun=%d dz=%d" % [sun_after_2, z_cnt1 - z_cnt0])

	# 流派：重甲推进（每行首只 +150 护盾）+ 遗物先遣免费（首只 ≤75☀ 免费）+ 狂暴号角
	IZombieRogueRuntime.reset_run()
	IZombieRogueRuntime.set_doctrine("armor")
	IZombieRogueRuntime.add_relic("first_free")
	IZombieRogueRuntime.add_relic("iron_horn")
	mgr.current_sun = 300
	var res_free := mgr.try_deploy_zombie("basic", mgr.grid_manager.grid_to_world(1, 5))
	var zb_b := res_free.get("zombie") as ZombieBase
	var shield_ok := zb_b != null and zb_b.current_armor_health >= 150.0
	var free_ok := mgr.current_sun == 300 and IZombieRogueRuntime.stage_first_free_used
	var horn_ok: bool = mgr.activate_horn() and is_equal_approx(IZombieRogueRuntime.get_horn_max_cd(), 12.6) and zb_b != null and zb_b.speed_factors.get_product() > 1.3
	_ok(r, shield_ok and free_ok and horn_ok, "IZC-5: 重甲首只+150护盾、先遣首只免费、狂暴号角走 speed_factors 加速且受战鼓缩冷",
		"sh=%s free=%s horn=%s" % [str(shield_ok), str(free_ok), str(horn_ok)])

	# 扩展卡招募 -> HUD 自动切换双行网格并可部署巨人/冰车
	IZombieRogueRuntime.unlock_extra_card("gargantuar")
	IZombieRogueRuntime.unlock_extra_card("zomboni")
	mgr.sync_hand_from_runtime()
	await r.get_tree().process_frame
	mgr.current_sun = 1000
	var gar_res := mgr.try_deploy_zombie("gargantuar", mgr.grid_manager.grid_to_world(2, 5))
	var zom_res := mgr.try_deploy_zombie("zomboni", mgr.grid_manager.grid_to_world(3, 5))
	var compact_ok := mgr.hud._cards_host.get_child_count() > 0 and mgr.hud._cards_host.get_child(0) is GridContainer
	_ok(r, compact_ok and bool(gar_res.get("ok", false)) and bool(zom_res.get("ok", false)), "IZC-6: 招募扩展卡后卡栏自动切双行网格并可正常部署巨人与冰车")

	# 僵王补给站弹窗打开/选流派/关闭流程
	IZombieMode.zomboss_coins = 200
	IZombieRogueRuntime.doctrine_id = ""
	mgr._on_stage_cleared()
	var shop_ov := mgr.open_supply_shop()
	await r.get_tree().process_frame
	var shop_ok := shop_ov != null and is_instance_valid(shop_ov)
	if shop_ok:
		shop_ov.queue_free()
	await r.get_tree().process_frame
	_ok(r, shop_ok, "IZC-7: 僵王补给站浮层可正常创建并释放")

	mgr.queue_free()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	_ok(r, not IZombieMode.is_active() and IZombieRogueRuntime.doctrine_id == "" and IZombieRogueRuntime.relics.is_empty(), "IZC-8: 退出场景后肉鸽运行态干净归位")
