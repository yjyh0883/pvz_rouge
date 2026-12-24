extends RefCounted

const BATTLE_SCENE: PackedScene = preload("res://scenes/izombie_game.tscn")
const MENU_SCENE: PackedScene = preload("res://scenes/main_menu.tscn")
const SEED: int = 625813


static func run(r: Node) -> void:
	print("\n--- [Suite IZombieTower] 十关连战与战间检查点 ---")
	var board_errors: Array[String] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var hand: Array[String] = IZombieCatalog.get_default_hand()
	for floor_index: int in range(1, IZombieMode.MAX_STAGES + 1):
		for sample: int in range(20):
			rng.seed = SEED + sample + floor_index * 7919
			var board: Dictionary = IZombieRowAssembler.assemble_board(floor_index, hand, rng)
			var validation: Dictionary = IZombieRowAssembler.validate_board(board, hand)
			if not validation["ok"] or board["stage"] != floor_index:
				board_errors.append("%d/%d: %s" % [floor_index, sample, str(validation["reasons"])])
	r.call("_ok", board_errors.is_empty() and IZombieMode.MAX_STAGES == 10, "IZT-1: 10 关各抽样 20 个阵型，满足基础手牌反制、经济与跨行约束", str(board_errors))

	IZombieMode.enter(5, SEED)
	IZombieMode.carry_sun = 45
	var mgr: IZombieGameManager = _enter_battle(r)
	var initial_board: Dictionary = mgr.current_board.duplicate(true)
	mgr.current_sun = 999
	mgr.free()
	var restored: bool = IZombieSaveService.restore_checkpoint()
	mgr = _enter_battle(r)
	r.call("_ok", restored and mgr.current_board == initial_board and mgr.current_sun == 255, "IZT-2: 战斗中退出后恢复同一关阵型与入场阳光")
	var rejected: Dictionary = mgr.try_deploy_zombie("gargantuar", mgr.grid_manager.grid_to_world(0, 5))
	r.call("_ok", rejected.get("reason") == "card_unavailable", "IZT-3: 未招募的精锐卡无法部署")

	mgr.current_sun = 185
	for row: int in range(GridManager.ROWS):
		mgr._eat_brain(row, null)
	var shop: IZombieShopOverlay = mgr.open_supply_shop()
	r.call("_ok", shop != null and IZombieMode.stage_index == 5 and IZombieMode.carry_sun == 150 and IZombieMode.brains_eaten_total == 5, "IZT-4: 第 5 关吞完 5 脑后进入补给站并结转 150 阳光")
	if shop == null:
		mgr.free()
		return

	var offers: Dictionary = IZombieMode.supply_offers.duplicate(true)
	var coins_after_clear: int = IZombieMode.zomboss_coins
	var card: Dictionary = offers["cards"][0]
	var relic: Dictionary = offers["relics"][0]
	var card_id: String = card["zombie_id"]
	var relic_id: String = relic["id"]
	var picked: bool = _press(shop._root, "确立流派")
	var recruited: bool = _press(shop._root, "招募 %d币" % int(card["shop_price"]))
	var bought: bool = _press(shop._root, "购买 %d币" % int(relic["price"]))
	var coins_after_purchase: int = coins_after_clear - int(card["shop_price"]) - int(relic["price"])
	mgr.free()
	var menu: Control = MENU_SCENE.instantiate() as Control
	r.get_tree().root.add_child(menu)
	menu.call("_on_izombie_pressed")
	menu.call("_on_izombie_pressed")
	var dialog: IZombiePreviewDialog = menu.get_node_or_null("IZombieContinueDialog") as IZombiePreviewDialog
	var dialog_count: int = menu.find_children("IZombieContinueDialog*", "CanvasLayer", false, false).size()
	r.call("_ok", dialog_count == 1 and dialog != null and _press(dialog, "返回")
		and not IZombieSaveService.read_checkpoint().is_empty(), "IZT-9: 主菜单只打开一个续玩弹窗，返回后保留检查点")
	menu.free()
	var continued: bool = IZombieSaveService.restore_checkpoint()
	mgr = _enter_battle(r)
	shop = mgr.get_node_or_null("SupplyShop") as IZombieShopOverlay
	r.call("_ok", picked and recruited and bought and continued and shop != null and mgr.current_board.is_empty()
		and IZombieMode.supply_offers == offers and IZombieMode.zomboss_coins == coins_after_purchase
		and IZombieMode.brains_eaten_total == 5 and IZombieRogueRuntime.doctrine_id == "swarm"
		and card_id in mgr.hand_ids and IZombieRogueRuntime.has_relic(relic_id), "IZT-5: 补给站续玩保留商品、流派、购买和余额，每关仅结算一次")
	var advanced: bool = shop != null and _press(shop._root, "出发第 6 关 ▶")
	r.call("_ok", advanced and IZombieMode.stage_index == 6 and mgr.current_sun == 360
		and is_equal_approx(IZombieMode.plant_stat_mult, 1.17) and card_id in mgr.hand_ids
		and IZombieSaveService.read_checkpoint().get("supply", {}).is_empty(), "IZT-6: 下一关消耗结转阳光并写入新战斗检查点")
	for floor_index: int in range(6, IZombieMode.MAX_STAGES + 1):
		if IZombieMode.stage_index != floor_index:
			break
		for row: int in range(GridManager.ROWS):
			mgr._eat_brain(row, null)
		if floor_index < IZombieMode.MAX_STAGES:
			mgr.go_next_stage()
	r.call("_ok", mgr.stage_state == IZombieGameManager.StageState.RUN_VICTORY and IZombieMode.brains_eaten_total == 30
		and IZombieSaveService.read_checkpoint().is_empty(), "IZT-7: 第 10 关触发通关且删除检查点")
	mgr.free()

	IZombieMode.enter(1, SEED)
	mgr = _enter_battle(r)
	mgr.current_sun = 0
	mgr._check_bankruptcy(0.1)
	r.call("_ok", mgr.stage_state == IZombieGameManager.StageState.DEFEAT and IZombieSaveService.read_checkpoint().is_empty(), "IZT-8: 败北后删除检查点")
	mgr.free()
	await _test_grave_drop(r)


static func _test_grave_drop(r: Node) -> void:
	IZombieMode.enter(1, SEED)
	IZombieRogueRuntime.set_doctrine("armor")
	IZombieRogueRuntime.add_relic("first_free")
	var mgr: IZombieGameManager = _enter_battle(r)
	var board: Dictionary = {"rows": [
		{"plants": [{"id": "potato_mine", "col": 1}]},
		{"plants": [{"id": "chomper", "col": 1}]},
		{"plants": [{"id": "sunflower", "col": 1}]},
		{}, {},
	]}
	mgr.start_stage(1, board)
	var tree: SceneTree = r.get_tree()
	await tree.process_frame
	await tree.process_frame
	var sun_before: int = mgr.current_sun
	var mine_gap: Vector2 = mgr.grid_manager.grid_to_world(0, 2)
	var picked: bool = _press(mgr.hud, "墓碑 [R]") and mgr.placement_helper.selected_zombie_id == IZombieGraveDrop.SELECTION_ID
	var rejected: bool = not IZombieGraveDrop.try_cast(mgr, mgr.grid_manager.grid_to_world(0, 1)) \
		and not IZombieGraveDrop.try_cast(mgr, mgr.grid_manager.grid_to_world(0, 5)) \
		and not IZombieGraveDrop.try_cast(mgr, mgr.grid_manager.grid_to_world(3, 2)) \
		and not IZombieGraveDrop.try_cast(mgr, Vector2(220.0, 99.0))
	r.call("_ok", picked and rejected and mgr.current_sun == sun_before and IZombieRogueRuntime.grave_drop_cd_remaining == 0.0,
		"IZT-10: 墓碑技能进入瞄准，拒绝占位格、白线外、空行及越界目标")
	mgr.current_sun = IZombieGraveDrop.SUN_COST - 1
	var too_expensive: bool = not IZombieGraveDrop.try_cast(mgr, mine_gap)
	mgr.current_sun = sun_before
	var cast: bool = IZombieGraveDrop.try_cast(mgr, mine_gap)
	var decoy: ZombieBase = tree.get_first_node_in_group(IZombieBoardHelper.DECOY_GROUP) as ZombieBase
	if decoy != null:
		EventBus.zombie_reached_house.emit(decoy)
	var accepted: bool = cast and decoy != null and is_equal_approx(decoy.current_health, DataRegistry.get_zombie("basic").max_health * 0.5)
	r.call("_ok", too_expensive and accepted and mgr.current_sun == sun_before - IZombieGraveDrop.SUN_COST
		and IZombieRogueRuntime.grave_drop_cd_remaining == IZombieGraveDrop.COOLDOWN and mgr.selected_zombie_id.is_empty()
		and not IZombieRogueRuntime.stage_first_free_used and IZombieRogueRuntime.stage_row_shield_used.is_empty()
		and IZombieMode.zombies_deployed_total == 0 and IZombieMode.brains_eaten_total == 0 and IZombieMode.zomboss_coins == 0,
		"IZT-11: 合法施放扣 35 阳光，诱饵无法吞脑或消耗投卡增益")
	var separate: bool = not IZombieGraveDrop.try_cast(mgr, mine_gap) and mgr.activate_horn()
	await tree.create_timer(2.0).timeout
	r.call("_ok", separate and mgr.grid_manager.get_plant_at(0, 1) == null and not is_instance_valid(decoy)
		and IZombieRogueRuntime.grave_drop_cd_remaining > 0.0, "IZT-12: 诱饵实际触发土豆雷，技能冷却与号角独立")

	mgr.start_stage(2, board)
	await tree.process_frame
	await tree.process_frame
	var reset: bool = IZombieRogueRuntime.grave_drop_cd_remaining == 0.0
	var next_cast: bool = IZombieGraveDrop.try_cast(mgr, mgr.grid_manager.grid_to_world(1, 2))
	await tree.process_frame
	await tree.process_frame
	var chomper: Chomper = mgr.grid_manager.get_plant_at(1, 1) as Chomper
	r.call("_ok", reset and next_cast and chomper != null and chomper.is_chewing,
		"IZT-13: 新楼层重置技能，诱饵实际被大嘴花吞食并触发咀嚼")

	IZombieRogueRuntime.tick_active_skills(tree, IZombieGraveDrop.COOLDOWN)
	mgr.brains_eaten = [true, true, false, true, true]
	var expiry_cast: bool = IZombieGraveDrop.try_cast(mgr, mgr.grid_manager.grid_to_world(2, 2))
	var sunflower: PlantBase = mgr.grid_manager.get_plant_at(2, 1) as PlantBase
	var ready_to_harvest: bool = mgr.is_global_safe_harvest()
	var decoy_sun_before: int = mgr.current_sun
	await tree.create_timer(IZombieGraveDrop.LIFETIME + 0.2).timeout
	r.call("_ok", expiry_cast and not ready_to_harvest and tree.get_first_node_in_group(IZombieBoardHelper.DECOY_GROUP) == null
		and is_instance_valid(sunflower) and is_equal_approx(sunflower.current_health, sunflower.max_effective_health)
		and mgr.current_sun == decoy_sun_before, "IZT-14: 诱饵无法伤植返阳或开启收菜，6 秒后自行消失")
	mgr.free()


static func _enter_battle(r: Node) -> IZombieGameManager:
	var mgr: IZombieGameManager = BATTLE_SCENE.instantiate() as IZombieGameManager
	r.get_tree().root.add_child(mgr)
	return mgr


static func _press(root: Node, label: String) -> bool:
	for node: Node in root.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.text == label and not button.disabled:
			button.pressed.emit()
			return true
	return false
