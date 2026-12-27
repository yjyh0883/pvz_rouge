extends RefCounted
class_name IZombieV2BSuite

const BATTLE_SCENE: PackedScene = preload("res://scenes/izombie_game.tscn")
const SEED: int = 840219


static func _ok(r: Node, cond: bool, title: String, extra: String = "") -> void:
	r.call("_ok", cond, title, extra)


static func _spawn(r: Node) -> IZombieGameManager:
	var mgr: IZombieGameManager = BATTLE_SCENE.instantiate() as IZombieGameManager
	r.get_tree().root.add_child(mgr)
	return mgr


static func run(r: Node) -> void:
	print("\n--- [Suite IZombieV2B] 我是僵尸 V2-B 三幕地形、精英卡、Boss与无尽 ---")
	await _test_modules_and_terrain(r)
	await _test_carriers_garlic_and_cards(r)
	await _test_boss_director(r)
	await _test_endless_and_save(r)
	IZombieMode.exit()
	IZombieSaveService.clear()


static func _test_modules_and_terrain(r: Node) -> void:
	IZombieRowAssembler.clear_cache()
	var mods: Array[Dictionary] = IZombieRowAssembler.get_all_modules()
	var water_n: int = 0
	var night_n: int = 0
	for m: Dictionary in mods:
		if str(m.get("lane", "land")) == "water":
			water_n += 1
		elif str(m.get("id", "")).begins_with("night_"):
			night_n += 1
	var count_ok: bool = mods.size() >= 48 and water_n == 12 and night_n == 11

	# Validate Stages 1..10 terrain & row lane matching
	IZombieMode.enter(4, SEED)
	var hand: Array[String] = IZombieCatalog.get_default_hand()
	var b4: Dictionary = IZombieRowAssembler.assemble_board(4, hand)
	var v4: Dictionary = IZombieRowAssembler.validate_board(b4, hand)
	var b4_ok: bool = int(b4.get("water_row", -1)) == 2 and bool(v4.get("ok", false)) \
		and str((b4["rows"][2] as Dictionary).get("lane", "")) == "water"

	var mgr: IZombieGameManager = _spawn(r)
	await r.get_tree().process_frame
	var duck_hand_ok: bool = "duck_tube" in mgr.hand_ids
	var water_cell_ok: bool = mgr.grid_manager.get_terrain_at(2, 0) == TerrainRule.TerrainType.WATER \
		and mgr.grid_manager.get_terrain_at(1, 0) == TerrainRule.TerrainType.GRASS
	mgr.current_sun = 1000
	var land_on_water_bad: bool = not bool(mgr.try_deploy_zombie("cone", mgr.grid_manager.grid_to_world(2, 5)).get("ok", false))
	var duck_on_land_bad: bool = not bool(mgr.try_deploy_zombie("duck_tube", mgr.grid_manager.grid_to_world(1, 5)).get("ok", false))
	var duck_res: Dictionary = mgr.try_deploy_zombie("duck_tube", mgr.grid_manager.grid_to_world(2, 8))
	var duck_ok: bool = bool(duck_res.get("ok", false))
	var bal_res: Dictionary = mgr.try_deploy_zombie("balloon", mgr.grid_manager.grid_to_world(2, 6))
	var bal_ok: bool = bool(bal_res.get("ok", false))
	var clamped_x: float = IZombieStageThemeHelper.clamp_spawn_x(mgr.grid_manager, 2, "duck_tube", 2000.0)
	var span: Vector2 = ZombieDuckTube.pool_span(mgr.grid_manager, 2)
	var clamp_ok: bool = span.y > span.x and clamped_x <= span.y - 30.0 + 0.01

	# Move to land Stage 7 -> duck_tube removed & row 2 returns to GRASS
	mgr.start_stage(7)
	await r.get_tree().process_frame
	var s7_ok: bool = not ("duck_tube" in mgr.hand_ids) and mgr.grid_manager.get_terrain_at(2, 0) == TerrainRule.TerrainType.GRASS
	mgr.free()
	_ok(r, count_ok and b4_ok and duck_hand_ok and water_cell_ok and land_on_water_bad and duck_on_land_bad and duck_ok and bal_ok and clamp_ok and s7_ok,
		"IZV2B-1: 48模块(12水+11夜)+运河水域适配+水陆准入校验",
		"cnt=%d(w=%d,n=%d) b4=%s dh=%s wc=%s l2w=%s d2l=%s dk=%s bl=%s clp=%s s7=%s" % [mods.size(), water_n, night_n, str(b4_ok), str(duck_hand_ok), str(water_cell_ok), str(land_on_water_bad), str(duck_on_land_bad), str(duck_ok), str(bal_ok), str(clamp_ok), str(s7_ok)])


static func _test_carriers_garlic_and_cards(r: Node) -> void:
	IZombieMode.enter(4, SEED)
	var custom_board: Dictionary = {
		"stage": 4,
		"water_row": 2,
		"rows": [
			{"id": "t0", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "t1", "plants": [{"col": 0, "id": "sunflower"}, {"col": 4, "id": "garlic"}]},
			{"id": "t2", "lane": "water", "plants": [{"col": 0, "id": "sunflower", "carrier": "lily_pad"}, {"col": 2, "id": "peashooter", "carrier": "lily_pad"}]},
			{"id": "t3", "plants": [{"col": 0, "id": "sunflower"}, {"col": 3, "id": "wallnut", "shell": "pumpkin"}]},
			{"id": "t4", "plants": [{"col": 0, "id": "sunflower"}]},
		],
	}
	var mgr: IZombieGameManager = _spawn(r)
	await r.get_tree().process_frame
	mgr.start_stage(4, custom_board)
	await r.get_tree().process_frame

	var c20: Cell = mgr.grid_manager.get_cell(2, 0)
	var c33: Cell = mgr.grid_manager.get_cell(3, 3)
	var car_ok: bool = c20 != null and c20.has_carrier() and c20.is_occupied
	var sh_ok: bool = c33 != null and c33.has_shell() and c33.is_occupied

	# Garlic on row 1 must divert land cone zombie to row 0 (NEVER water row 2)
	var garlic: Garlic = mgr.grid_manager.get_cell(1, 4).current_plant as Garlic
	mgr.current_sun = 1000
	var garlic_safe: bool = true
	for _i: int in range(8):
		var cz: ZombieBase = mgr.try_deploy_zombie("cone", mgr.grid_manager.grid_to_world(1, 5)).get("zombie") as ZombieBase
		if cz == null or garlic == null:
			garlic_safe = false
			break
		garlic.divert_zombie(cz)
		if int(cz.row) == 2 or int(cz.row) != 0:
			garlic_safe = false
		cz.is_active = false
		cz.queue_free()

	# Stage 3 shop guarantees dolphin_rider or canal_harpooner
	var offers3: Dictionary = IZombieRogueRuntime.roll_shop_offers(3, SEED)
	var has_aq_offer: bool = false
	for cv: Variant in offers3.get("cards", []):
		var zid: String = str((cv as Dictionary).get("zombie_id", ""))
		if zid == "dolphin_rider" or zid == "canal_harpooner":
			has_aq_offer = true
	var extra_compat: bool = IZombieRogueCatalog.EXTRA_CARDS.size() == 6 and IZombieRogueCatalog.V2_EXTRA_CARDS.size() == 3
	var v2_deploy_ok: bool = true
	for vz: String in ["dolphin_rider", "canal_harpooner", "pansidong_rappler"]:
		if IZombieRogueCatalog.get_extra_card(vz).is_empty() or not IZombieRogueRuntime.unlock_extra_card(vz):
			v2_deploy_ok = false
	mgr.sync_hand_from_runtime()
	mgr.current_sun = 1000
	var d_ok: bool = bool(mgr.try_deploy_zombie("dolphin_rider", mgr.grid_manager.grid_to_world(2, 5)).get("ok", false))
	var h_ok: bool = bool(mgr.try_deploy_zombie("canal_harpooner", mgr.grid_manager.grid_to_world(2, 5)).get("ok", false)) \
		and bool(mgr.try_deploy_zombie("canal_harpooner", mgr.grid_manager.grid_to_world(0, 5)).get("ok", false))
	var p_ok: bool = bool(mgr.try_deploy_zombie("pansidong_rappler", mgr.grid_manager.grid_to_world(0, 5)).get("ok", false))
	mgr.free()
	_ok(r, car_ok and sh_ok and garlic_safe and has_aq_offer and extra_compat and v2_deploy_ok and d_ok and h_ok and p_ok,
		"IZV2B-2: 睡莲/南瓜壳生成+大蒜避水+第3关水路保底+3张V2精英卡",
		"car=%s sh=%s gar=%s aq=%s exc=%s v2=%s d=%s h=%s p=%s" % [str(car_ok), str(sh_ok), str(garlic_safe), str(has_aq_offer), str(extra_compat), str(v2_deploy_ok), str(d_ok), str(h_ok), str(p_ok)])


static func _test_boss_director(r: Node) -> void:
	IZombieMode.enter(10, SEED)
	var board10: Dictionary = {
		"stage": 10,
		"water_row": -1,
		"rows": [
			{"id": "b0", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "b1", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "b2", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "b3", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "b4", "plants": [{"col": 0, "id": "sunflower"}]},
		],
	}
	var mgr: IZombieGameManager = _spawn(r)
	await r.get_tree().process_frame
	mgr.start_stage(10, board10)
	await r.get_tree().process_frame
	var boss_on: bool = IZombieBossDirector.active and mgr.hud._stage_label.text.find("终局Boss") >= 0
	var drops_order: Array[String] = []
	for bi: int in range(4):
		mgr._eat_brain(bi, null)
		var pending_now: bool = IZombieBossDirector.has_pending_drops()
		var blocked_harvest: bool = not mgr.is_global_safe_harvest()
		if not pending_now or not blocked_harvest:
			drops_order.append("ERR")
		IZombieBossDirector.tick(mgr, IZombieBossDirector.TELEGRAPH_SEC + 0.1)
	var spawned_ids: Array[String] = []
	for want: String in IZombieBossDirector.BOSS_DROPS:
		var found: bool = false
		for pv: Variant in mgr.grid_manager.get_all_plants():
			var pd: PlantData = (pv as Node).get("plant_data") as PlantData
			if pd != null and pd.plant_id == want:
				found = true
				break
		if found:
			spawned_ids.append(want)
	mgr.free()
	_ok(r, boss_on and drops_order.is_empty() and spawned_ids == IZombieBossDirector.BOSS_DROPS,
		"IZV2B-3: 第10关戴夫Boss确定性4次空投预警与禁提前收菜",
		"on=%s errs=%s spawned=%s" % [str(boss_on), str(drops_order), str(spawned_ids)])


static func _test_endless_and_save(r: Node) -> void:
	IZombieMode.enter(10, SEED)
	var mgr: IZombieGameManager = _spawn(r)
	await r.get_tree().process_frame
	for row_i: int in range(5):
		mgr._eat_brain(row_i, null)
	var vict_ok: bool = mgr.stage_state == IZombieGameManager.StageState.RUN_VICTORY
	mgr.enter_endless()
	await r.get_tree().process_frame
	var s11_ok: bool = IZombieMode.endless_mode and IZombieMode.stage_index == 11 \
		and mgr.grid_manager.get_terrain_at(2, 0) == TerrainRule.TerrainType.GRASS \
		and mgr.hud._stage_label.text.find("无尽攻城 11关") >= 0
	var mut11: Dictionary = IZombieStageThemeHelper.get_endless_mutator(11, true, SEED)
	var m11_ok: bool = not mut11.is_empty()
	var saved_ok: bool = IZombieSaveService.save_checkpoint()
	var chk: Dictionary = IZombieSaveService.read_checkpoint()
	var chk_ok: bool = saved_ok and bool(chk.get("endless", false)) and int(chk.get("stage", 0)) == 11

	IZombieMode.exit()
	var rest_ok: bool = IZombieSaveService.restore_checkpoint() and IZombieMode.endless_mode and IZombieMode.stage_index == 11
	mgr.start_stage(12)
	await r.get_tree().process_frame
	var s12_ok: bool = mgr.grid_manager.get_terrain_at(2, 0) == TerrainRule.TerrainType.WATER and ("duck_tube" in mgr.hand_ids)
	mgr.free()
	var hist_prev: bool = RunHistoryService.enabled
	RunHistoryService.enabled = true
	var rec: Dictionary = RunHistoryService.record_izombie_run(false, 12, 50, ["imp"], SEED, 55, 400, 30)
	RunHistoryService.enabled = hist_prev
	var hist_ok: bool = bool(rec.get("izombie_endless", false)) and str(rec.get("grade_label", "")) == "无尽第 12 关"
	_ok(r, vict_ok and s11_ok and m11_ok and chk_ok and rest_ok and s12_ok and hist_ok,
		"IZV2B-4: 无尽模式11/12关地形轮换、词缀、存档往返与对局记录",
		"vict=%s s11=%s m11=%s chk=%s rest=%s s12=%s hist=%s" % [str(vict_ok), str(s11_ok), str(m11_ok), str(chk_ok), str(rest_ok), str(s12_ok), str(hist_ok)])
