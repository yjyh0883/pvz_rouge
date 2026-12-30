extends RefCounted
class_name AndroidSceneScenarios

## 18 个 Android 常用画面仿真场景（严守 <=300 行，无静态 Autoload 引用）

const SCENARIOS: Array[Dictionary] = [
	{"id": "01_main_menu", "category": "核心主流程", "title": "主菜单", "ref_note": ""},
	{"id": "02_hero_step1_brain", "category": "核心主流程", "title": "战前筹备 · 一、选大脑", "ref_note": ""},
	{"id": "03_hero_difficulty", "category": "核心主流程", "title": "战前筹备 · 难度选择弹窗", "ref_note": ""},
	{"id": "04_hero_step2_plants", "category": "核心主流程", "title": "战前筹备 · 二、选植物", "ref_note": "对照截图3"},
	{"id": "05_map_overview", "category": "路线与选卡", "title": "远征路线图 · 全览", "ref_note": ""},
	{"id": "06_map_inspector", "category": "路线与选卡", "title": "远征路线图 · 节点情报侧栏", "ref_note": ""},
	{"id": "07_map_settings", "category": "路线与选卡", "title": "路线图 · 设置弹窗", "ref_note": "对照截图1"},
	{"id": "08_seed_chooser", "category": "路线与选卡", "title": "战前出战选卡弹窗", "ref_note": ""},
	{"id": "09_battle_midgame", "category": "战斗与弹窗", "title": "实战战斗画面（中局 6 卡 + 工具）", "ref_note": ""},
	{"id": "10_battle_settings", "category": "战斗与弹窗", "title": "战斗中 · 设置弹窗", "ref_note": "对照截图2"},
	{"id": "11_battle_boss_hud", "category": "战斗与弹窗", "title": "战斗中 · Boss 血条与 10 卡竖槽", "ref_note": ""},
	{"id": "12_settlement", "category": "商店与事件", "title": "战后结算与战利品三选一", "ref_note": ""},
	{"id": "13_shop_main", "category": "商店与事件", "title": "整备商店主界面", "ref_note": ""},
	{"id": "14_shop_detail", "category": "商店与事件", "title": "商店 · 商品详情大字弹层", "ref_note": ""},
	{"id": "15_map_event", "category": "商店与事件", "title": "路线奇遇事件弹窗", "ref_note": ""},
	{"id": "16_almanac_plant", "category": "图鉴与系统", "title": "植物图鉴 · 基础与生态", "ref_note": ""},
	{"id": "16b_almanac_plant_growth", "category": "图鉴与系统", "title": "植物图鉴 · 升阶与构筑", "ref_note": "双页签"},
	{"id": "16c_almanac_plant_special", "category": "图鉴与系统", "title": "植物图鉴 · 长名/玉米炮/锁定混排", "ref_note": "比例与防泄露"},
	{"id": "16d_almanac_zombie", "category": "图鉴与系统", "title": "僵尸图鉴 · 自适应与短评", "ref_note": "四页签同步"},
	{"id": "16e_almanac_item", "category": "图鉴与系统", "title": "饰品图鉴 · 三位数角标与自适应", "ref_note": "四页签同步"},
	{"id": "17_display_adapt", "category": "图鉴与系统", "title": "画面与 UI 适配弹窗", "ref_note": ""},
	{"id": "18_game_over", "category": "图鉴与系统", "title": "胜利结局结算画面", "ref_note": ""},
]


static func get_all_scenarios() -> Array[Dictionary]:
	var all: Array[Dictionary] = SCENARIOS.duplicate()
	var stack_mod: GDScript = load("res://tools/android_board/android_stack_scenarios.gd") as GDScript
	if stack_mod != null:
		all.append_array(stack_mod.call("get_scenarios") as Array[Dictionary])
	var go_mod: GDScript = load("res://tools/android_board/android_gameover_scenarios.gd") as GDScript
	if go_mod != null:
		all.append_array(go_mod.call("get_scenarios") as Array[Dictionary])
	return all


static func wait_frames(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.process_frame


static func cleanup_subvp(sub_vp: SubViewport, tree: SceneTree) -> void:
	for ch: Node in sub_vp.get_children():
		_dispose_boss_controllers(ch)
		sub_vp.remove_child(ch)
		ch.queue_free()
	var root_keep: Array[String] = ["EventBus", "DataRegistry", "RunData", "CheatPanel", "AudioManager", "CaptureAndroidScreens"]
	for ch: Node in tree.root.get_children():
		if not (String(ch.name) in root_keep):
			_dispose_boss_controllers(ch)
			tree.root.remove_child(ch)
			ch.queue_free()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(tree)
	MobileViewportHelper.reset_back_state()
	MobileTouchHelper.reset_drag()
	await wait_frames(tree, 2)


static func _dispose_boss_controllers(node: Node) -> void:
	if node == null or not is_instance_valid(node): return
	if node is BossFsmController: (node as BossFsmController).fsm.dispose()
	for ch: Node in node.get_children(): _dispose_boss_controllers(ch)


static func run_scenario(spec: Dictionary, sub_vp: SubViewport, tree: SceneTree, rd: Node, dr: Node) -> Dictionary:
	var sid: String = str(spec["id"])
	var stack_mod: GDScript = load("res://tools/android_board/android_stack_scenarios.gd") as GDScript
	if stack_mod != null and bool(stack_mod.call("has_id", sid)):
		return await stack_mod.call("run_scenario", sid, sub_vp, tree, rd, dr)
	var go_mod: GDScript = load("res://tools/android_board/android_gameover_scenarios.gd") as GDScript
	if go_mod != null and bool(go_mod.call("has_id", sid)):
		return await go_mod.call("run_scenario", sid, sub_vp, tree, rd, dr)
	var skip_world: bool = false
	match sid:
		"01_main_menu":
			rd.call("reset_run")
			var mm: Node = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
			sub_vp.add_child(mm)
			await wait_frames(tree, 28)
		"02_hero_step1_brain":
			rd.call("reset_run")
			var hs: HeroSelectUI = (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
			sub_vp.add_child(hs)
			await wait_frames(tree, 2)
			hs.set_step(1)
			await wait_frames(tree, 6)
		"03_hero_difficulty":
			rd.call("reset_run")
			var hs2: HeroSelectUI = (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
			sub_vp.add_child(hs2)
			await wait_frames(tree, 2)
			hs2.set_step(1)
			hs2.open_difficulty_select()
			await wait_frames(tree, 6)
		"04_hero_step2_plants":
			rd.call("reset_run")
			var hs3: HeroSelectUI = (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
			sub_vp.add_child(hs3)
			await wait_frames(tree, 2)
			hs3.set_step(2)
			hs3._preview_plant_id = "sunflower"
			hs3._refresh_selection()
			await wait_frames(tree, 6)
		"05_map_overview":
			_setup_map_run(rd)
			var ls: LevelSelectUI = (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
			sub_vp.add_child(ls)
			await wait_frames(tree, 8)
		"06_map_inspector":
			_setup_map_run(rd)
			var ls2: LevelSelectUI = (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
			sub_vp.add_child(ls2)
			await wait_frames(tree, 4)
			var n2: MapNode = _find_available_combat_node(ls2)
			if n2 != null:
				ls2._on_node_clicked(n2)
			await wait_frames(tree, 6)
		"07_map_settings":
			_setup_map_run(rd)
			var ls3: LevelSelectUI = (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
			sub_vp.add_child(ls3)
			await wait_frames(tree, 4)
			ls3._clear_pinned_node()
			MobileUiInspectHelper.open_map_settings(ls3)
			await wait_frames(tree, 6)
		"08_seed_chooser":
			_setup_map_run(rd)
			var ls4: LevelSelectUI = (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
			sub_vp.add_child(ls4)
			await wait_frames(tree, 4)
			var n4: MapNode = _find_available_combat_node(ls4)
			var enc: MapNode = RunTimeEncounter.at_arrival(rd, n4) if n4 != null else null
			SeedChooserOverlay.open_for_node(ls4, enc, Callable(), false)
			await wait_frames(tree, 6)
		"09_battle_midgame":
			skip_world = true
			var gm: GameManager = await _spawn_midgame_battle(sub_vp, tree, rd, dr, false)
			if gm != null:
				HudLayoutHelper.apply_top_bar_layout(gm.hud)
			await wait_frames(tree, 6)
		"10_battle_settings":
			skip_world = true
			var gm2: GameManager = await _spawn_midgame_battle(sub_vp, tree, rd, dr, false)
			if gm2 != null and gm2.hud != null:
				gm2.hud._toggle_settings()
				var sm: SettingsMenu = gm2.hud.settings_menu
				if sm != null:
					if sm.get_parent() != sub_vp:
						sm.reparent(sub_vp, false)
					await wait_frames(tree, 1)
					MobileViewportHelper.apply_centered_layout(sm)
					PvzOptionsStyleHelper.layout_side_buttons_for_mode(sm.side_buttons, true)
			await wait_frames(tree, 5)
		"11_battle_boss_hud":
			skip_world = true
			var gm3: GameManager = await _spawn_midgame_battle(sub_vp, tree, rd, dr, true)
			if gm3 != null:
				_spawn_demo_boss(gm3, dr, "frontyard_bucket_breaker", 1)
				HudLayoutHelper.apply_top_bar_layout(gm3.hud)
			await wait_frames(tree, 10)
		"12_settlement":
			_setup_map_run(rd)
			rd.set("gold", 120)
			var st: Dictionary = {
				"wave": 3, "node_type": MapNode.NodeType.BATTLE, "node_name": "前院清道战", "act_name": "第一幕 · 阳光前院",
				"is_perfect": true, "base_exp": 45, "env_bonus": 15, "perfect_bonus": 20, "total_exp": 80,
				"gold_settlement": {"grade": "S", "grade_label": "完胜", "base_gold": 35, "perf_gold": 15, "hazard_gold": 10, "interest_gold": 12, "total_gold": 72},
				"exp_result": {"gained_levels": 0},
			}
			rd.set("last_wave_settlement", st)
			var ov: BattleSettlementOverlay = BattleSettlementOverlay.new()
			sub_vp.add_child(ov)
			ov.open_settlement(st)
			await wait_frames(tree, 36)
		"13_shop_main":
			_setup_shop_run(rd)
			var shop: ShopUI = (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
			sub_vp.add_child(shop)
			await wait_frames(tree, 8)
		"14_shop_detail":
			_setup_shop_run(rd)
			var moss: ItemData = dr.call("get_item", "tidal_moss_stone") as ItemData
			var shop2: ShopUI = (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
			sub_vp.add_child(shop2)
			await wait_frames(tree, 4)
			var offer: Dictionary = {"kind": "item", "item_id": "tidal_moss_stone", "name": moss.item_name if moss else "潮汐苔藓石", "rarity": moss.rarity if moss else "common", "price": 30, "orig_price": 30, "icon_path": moss.icon_path if moss else "", "sold": false, "locked": false}
			if not shop2.current_offers.is_empty(): shop2.current_offers[0] = offer
			else: shop2.current_offers.append(offer)
			MobileUiInspectHelper.show_shop_offer_detail(shop2, offer)
			await wait_frames(tree, 6)
		"15_map_event":
			_setup_shop_run(rd)
			var c_deck: Array[Dictionary] = [
				{"plant_id": "peashooter", "star": 4, "exp": 0},
				{"plant_id": "sunflower", "star": 2, "exp": 1},
				{"plant_id": "wallnut", "star": 2, "exp": 0},
				{"plant_id": "snow_pea", "star": 1, "exp": 0},
				{"plant_id": "cherry_bomb", "star": 1, "exp": 0},
				{"plant_id": "garlic", "star": 1, "exp": 0},
			]
			var c_lo: Array[String] = ["peashooter", "sunflower", "wallnut", "snow_pea"]
			rd.set("deck", c_deck)
			rd.set("battle_loadout", c_lo)
			CampRestOverlay.open(sub_vp, rd, Callable(), false)
			await wait_frames(tree, 6)
		"16_almanac_plant":
			var alm: PlantAlmanacOverlay = PlantAlmanacOverlay.new()
			sub_vp.add_child(alm)
			await wait_frames(tree, 2)
			alm.select_plant("peashooter")
			await wait_frames(tree, 6)
		"16b_almanac_plant_growth":
			var alm_g: PlantAlmanacOverlay = PlantAlmanacOverlay.new()
			sub_vp.add_child(alm_g)
			await wait_frames(tree, 2)
			alm_g.select_plant("peashooter")
			alm_g.set_detail_tab("growth")
			await wait_frames(tree, 6)
		"16c_almanac_plant_special":
			var alm_s: PlantAlmanacOverlay = PlantAlmanacOverlay.new()
			sub_vp.add_child(alm_s)
			await wait_frames(tree, 2)
			alm_s.select_plant("cob_cannon")
			await wait_frames(tree, 6)
		"16d_almanac_zombie":
			var alm_z: ZombieAlmanacOverlay = ZombieAlmanacOverlay.open(sub_vp, 60)
			await wait_frames(tree, 2)
			alm_z.select_zombie("basic")
			await wait_frames(tree, 6)
		"16e_almanac_item":
			var alm_i: ItemAlmanacOverlay = ItemAlmanacOverlay.open(sub_vp, 60, "all")
			await wait_frames(tree, 6)
		"17_display_adapt":
			DisplayAdaptOverlay.open(sub_vp)
			await wait_frames(tree, 6)
		"18_game_over":
			_setup_map_run(rd)
			rd.set("last_run_victory", true)
			rd.set("total_zombies_killed", 148)
			rd.set("total_sun_collected", 3250)
			rd.set("current_act", 3)
			rd.set("cleared_acts", [1, 2, 3])
			rd.set("boss_relics", ["relic_butter_crown", "relic_burn_bridges"])
			CardInscriptionService.apply_to_slot(rd, 1, "vanguard", 0)
			var da: Array = rd.get("deck") as Array
			if da.size() >= 4:
				(da[1] as Dictionary)["star"] = 2; (da[2] as Dictionary)["star"] = 2; (da[3] as Dictionary)["star"] = 3
			var it_arr: Array[String] = []
			for it_v: ItemData in dr.call("get_all_items"):
				if it_v != null and not EndingRouteService.is_ending_item(it_v):
					it_arr.append(it_v.item_id)
					if it_arr.size() >= 5: break
			rd.set("owned_items", it_arr)
			BattleMetricsService.reset_run_history()
			for _bi: int in range(12):
				BattleMetricsService.begin_battle(rd, null, {"id": "calm"}, 1)
				BattleMetricsService.tick(105.0); BattleMetricsService.finish_battle(true, 4, 0)
			RunMetaHelper.set_settlement_unlocks(rd, ["首通标准难度", "已解锁进阶 A1"])
			var go: GameOverUI = (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
			sub_vp.add_child(go)
			await wait_frames(tree, 4)
			go.finish_intro_immediately()
			await wait_frames(tree, 6)
	return {"skip_world": skip_world}


static func _setup_map_run(rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut", "snow_pea", "potato_mine", "squash"], "day_frontyard", "normal", 202612)
	rd.set("gold", 45)
	rd.set("last_wave_settlement", {})
	rd.call("ensure_map_initialized")


static func _setup_shop_run(rd: Node) -> void:
	_setup_map_run(rd)
	rd.set("gold", 180)
	rd.set("pending_level_ups", 0)
	var dm: Array[int] = [2]
	rd.set("damaged_mower_rows", dm)
	rd.set("run_lives", 4)
	rd.set("saved_shop_offers", [])
	var dr: Node = Engine.get_main_loop().root.get_node_or_null("DataRegistry") if Engine.get_main_loop() is SceneTree else null
	if dr != null:
		for iid: String in ["sun_prism", "dave_taco"]:
			var it: ItemData = dr.call("get_item", iid) as ItemData
			if it != null and not (iid in (rd.get("owned_items") as Array)):
				rd.call("acquire_item", it)
	ItemRelicBonusHelper.mark_dave_taco_used(rd)


static func _find_available_combat_node(ls: LevelSelectUI) -> MapNode:
	if ls == null:
		return null
	var fallback: MapNode = null
	for layer_v: Variant in ls.map_data:
		for n_v: Variant in (layer_v as Array):
			var n: MapNode = n_v as MapNode
			if n != null and n.is_available:
				if fallback == null:
					fallback = n
				if n.is_combat_node():
					return n
	return fallback


static func _spawn_midgame_battle(sub_vp: SubViewport, tree: SceneTree, rd: Node, dr: Node, ten_cards: bool) -> GameManager:
	var base_deck: Array[String] = ["sunflower", "peashooter", "wallnut", "snow_pea", "potato_mine", "squash"]
	rd.call("start_brain_run", "bipolar", base_deck, "day_frontyard", "normal", 202619)
	if ten_cards:
		rd.set("card_slots", 10)
		for extra_id: String in ["repeater", "cherry_bomb", "spikeweed", "tall_nut"]:
			rd.call("add_plant_card", extra_id, 1, true)
		rd.set("battle_loadout", [])
	var owned: Array = rd.get("owned_items") as Array
	for item_id: String in ["gold_watering_can", "zen_fertilizer"]:
		if not (item_id in owned): owned.append(item_id)
	var gm: GameManager = (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	sub_vp.add_child(gm)
	await wait_frames(tree, 3)
	var banner: Node = gm.get_node_or_null("StartBannerOverlay")
	if banner != null: banner.queue_free()
	if gm.zombie_spawner != null: gm.zombie_spawner.set_process(false)
	if gm.wave_director != null: gm.wave_director.set_process(false)
	gm.current_sun = 165
	EventBus.sun_changed.emit(165, 0)
	_place_demo_plant(gm, dr, "sunflower", 1, 0); _place_demo_plant(gm, dr, "sunflower", 2, 0)
	_place_demo_plant(gm, dr, "peashooter", 1, 1); _place_demo_plant(gm, dr, "snow_pea", 2, 1)
	_place_demo_plant(gm, dr, "wallnut", 1, 3); _place_demo_plant(gm, dr, "squash", 0, 2)
	if not ten_cards:
		_spawn_demo_zombie(gm, dr, "basic", 1, 860.0); _spawn_demo_zombie(gm, dr, "cone", 2, 950.0); _spawn_demo_zombie(gm, dr, "bucket", 3, 1020.0)
	return gm


static func _place_demo_plant(gm: GameManager, dr: Node, pid: String, row: int, col: int) -> void:
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var path: String = "res://scenes/plants/%s.tscn" % pid
	if pd == null or not ResourceLoader.exists(path): return
	var p: PlantBase = (load(path) as PackedScene).instantiate() as PlantBase
	p.setup(pd, 1, gm.grid_manager.get_terrain_at(row, col), 0)
	if gm.grid_manager.place_plant(p, row, col): gm.add_child(p); p.set_process(false)
	else: p.queue_free()


static func _spawn_demo_zombie(gm: GameManager, dr: Node, zid: String, row: int, x_pos: float) -> ZombieBase:
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var path: String = "res://scenes/zombies/%s.tscn" % zid
	if zd == null or not ResourceLoader.exists(path): return null
	var zb: ZombieBase = (load(path) as PackedScene).instantiate() as ZombieBase
	zb.custom_speed_mult = 0.0; zb.setup(zd)
	zb.position = Vector2(x_pos, gm.grid_manager.grid_to_world(row, 6).y)
	gm.add_child(zb); zb.set_process(false)
	return zb


static func _spawn_demo_boss(gm: GameManager, dr: Node, zid: String, act_idx: int) -> void:
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var path: String = "res://scenes/zombies/%s.tscn" % zid
	if zd == null or not ResourceLoader.exists(path): return
	var zb: ZombieBase = (load(path) as PackedScene).instantiate() as ZombieBase
	zb.is_boss = true; zb.custom_speed_mult = 0.0; zb.setup(zd)
	zb.position = Vector2(960.0, gm.grid_manager.grid_to_world(2, 7).y)
	var theme: ThemeData = dr.call("get_theme", "day_frontyard") as ThemeData
	var cfg: BossSkillConfig = BossSkillConfig.resolve_debug_boss(act_idx, zid, theme)
	var ctrl: BossFsmController = BossFsmController.attach_to_boss(zb, theme, cfg)
	gm.add_child(zb); zb.set_process(false)
	if ctrl != null: ctrl.set_process(false)
