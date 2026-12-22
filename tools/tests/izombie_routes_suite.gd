extends RefCounted

const SCENE: PackedScene = preload("res://scenes/izombie_game.tscn")
const SEED: int = 625813


static func run(r: Node) -> void:
	IZombieMode.enter(4, SEED)
	var mgr := _spawn(r)
	IZombiePotionRuntime.belt.assign([IZombiePotionCatalog.RAGE, IZombiePotionCatalog.GEL])
	IZombieMode.zomboss_coins = 400
	for row: int in range(5):
		mgr._eat_brain(row, null)
	var original_coins: int = IZombieMode.zomboss_coins
	var shop := mgr.open_supply_shop()
	var tab := shop._root.find_child("IZPlanningTab", true, false) as Button
	tab.pressed.emit()
	var route := shop._root.find_child("IZRoute1", true, false) as Button
	var offers := IZombieRoutePlanner.fork_boards(5, mgr.hand_ids)
	var copies := IZombieRoutePlanner.fork_boards(5, mgr.hand_ids)
	var ok_routes: bool = route != null and offers.size() == 2 and offers == copies and offers[0] != offers[1] and IZombieRoutePlanner.fork_boards(8, mgr.hand_ids).size() == 2
	r.call("_ok", ok_routes, "IZR-1: 第 5 / 8 关有两个确定性候选，补给站按钮可用")
	if not ok_routes:
		mgr.free()
		return
	var preview_save: Dictionary = IZombieSaveService.read_checkpoint().get("routes", {})
	mgr.free()
	var preview_restored := IZombieSaveService.restore_checkpoint()
	mgr = _spawn(r)
	shop = mgr.get_node("SupplyShop") as IZombieShopOverlay
	tab = shop._root.find_child("IZPlanningTab", true, false) as Button
	tab.pressed.emit()
	route = shop._root.find_child("IZRoute1", true, false) as Button
	r.call("_ok", preview_restored and preview_save.get("offers", []).size() == 2 and IZombieRoutePlanner.fork_boards(5, mgr.hand_ids) == offers and IZombieMode.zomboss_coins == original_coins,
		"IZR-13: 打开后尚未改选就离开，续玩恢复预览而不重复发币")
	var picked: Dictionary = offers[1].duplicate(true)
	route.pressed.emit()
	var pinned := IZombieRoutePlanner.snapshot()
	r.call("_ok", pinned["picked"] == 1 and mgr.stage_state == IZombieGameManager.StageState.STAGE_CLEAR, "IZR-2: 从补给站选择路线 B 并保存，未自动进入战斗")
	var cannot_afford: Dictionary = {"rows": [{"clear_cost": 75, "sun_yield": 150, "hard_counters_required": ["screendoor"], "weaknesses": ["imp"]}]}
	var only_expensive: Array[String] = ["imp", "screendoor"]
	var close_valid: Array[String] = ["imp", "screendoor", "polevault"]
	var with_vault := cannot_afford.duplicate(true)
	with_vault["rows"][0]["hard_counters_required"].append("polevault")
	r.call("_ok", not IZombieRoutePlanner._affordable_opening(cannot_afford, only_expensive, 75) and IZombieRoutePlanner._affordable_opening(with_vault, close_valid, 75), "IZR-3: 低费卡与可支付克制卡必须覆盖同一首路")
	var injection := shop._root.find_child("IZInjection", true, false) as Button
	injection.pressed.emit()
	var dialog := shop._root.find_child("IZConfirm", true, false) as ConfirmationDialog
	var deferred: bool = dialog != null and IZombieMode.zomboss_coins == original_coins
	if dialog != null:
		dialog.confirmed.emit()
	var paid_once := original_coins - IZombieLabRuntime.INJECTION_COST
	r.call("_ok", deferred and IZombieLabRuntime.injection_stage == 5 and IZombieMode.zomboss_coins == paid_once and not IZombieLabRuntime.buy_injection(), "IZR-4: 先手注射确认前不扣币，确认后不能重复购买")
	var bad_hand: Array[String] = ["polevault", "screendoor", "bucket"]
	r.call("_ok", not IZombieLabRuntime.buy_fusion(bad_hand) and IZombieMode.zomboss_coins == paid_once, "IZR-5: 不能封掉最后的低费选择或扣费")
	var fusion := shop._root.find_child("IZFusion", true, false) as Button
	if fusion != null and not fusion.disabled:
		fusion.pressed.emit()
		dialog = shop._root.find_child("IZConfirm", true, false) as ConfirmationDialog
		if dialog != null: dialog.confirmed.emit()
	var bought: bool = IZombieLabRuntime.fused and IZombieLabRuntime.FUSION_ID in mgr.hand_ids and not "polevault" in mgr.hand_ids and not "screendoor" in mgr.hand_ids
	r.call("_ok", bought and IZombieMode.zomboss_coins == paid_once - IZombieLabRuntime.FUSION_COST and not IZombieLabRuntime.buy_fusion(mgr.hand_ids), "IZR-6: 融合一次，保留低费卡，原材料本局下架")
	var expected_coins: int = IZombieMode.zomboss_coins
	mgr.free()
	var restored := IZombieSaveService.restore_checkpoint()
	mgr = _spawn(r)
	r.call("_ok", restored and mgr.has_node("SupplyShop") and IZombieRoutePlanner.snapshot() == pinned and IZombieRoutePlanner.fork_boards(5, mgr.hand_ids) == offers and IZombieMode.zomboss_coins == expected_coins, "IZR-7: 补给站续玩保留两张阵型与选择且不重发奖励")
	var carry: int = IZombieMode.carry_sun
	mgr.go_next_stage()
	var expected_sun: int = IZombieMode.get_stage_base_sun(5) + carry + IZombieLabRuntime.INJECTION_SUN
	r.call("_ok", mgr.current_board == picked and mgr.current_sun == expected_sun and IZombieLabRuntime.potion_limit() == 1, "IZR-8: 进入选择的阵型，先手注射增加阳光并限制用药")
	IZombiePotionRuntime.uses = 1
	r.call("_ok", not IZombiePotionRuntime.can_cast(1), "IZR-9: 第一瓶后不能用第二瓶")
	var point: Vector2 = mgr.grid_manager.grid_to_world(0, 5)
	var launch: Dictionary = mgr.try_deploy_zombie(IZombieLabRuntime.FUSION_ID, point)
	var zb: ZombieBase = launch.get("zombie") as ZombieBase
	var normalized := IZombieRogueRuntime.get_effective_cost(IZombieLabRuntime.FUSION_ID)
	var before_jump: bool = zb != null and zb.has_meta("iz_vault_shield") and zb.current_armor_health == 0.0
	if zb != null:
		ZombieGadgetHelper.start_vault(zb, zb.position.x - 60.0, 0.2, 38.0, "", "")
		ZombieTraits.process_special_state(zb, 0.3)
	r.call("_ok", launch.get("ok", false) and before_jump and is_equal_approx(zb.current_armor_health, 180.0)
		and is_equal_approx(zb.strip_metal_armor(500.0), 180.0) and IZombieLabRuntime.injection_spent and mgr.current_sun == expected_sun - normalized,
		"IZR-10: 融合按标价部署，落地才加护甲，第一只付费僵尸消耗实验效果")
	mgr.free()
	restored = IZombieSaveService.restore_checkpoint()
	mgr = _spawn(r)
	r.call("_ok", restored and mgr.current_board == picked and mgr.current_sun == expected_sun and not IZombieLabRuntime.injection_spent and IZombieMode.zomboss_coins == expected_coins, "IZR-11: 战斗中重进按关初重放，不再扣币或滚动奖励")
	mgr.free()
	IZombieLabRuntime.restore({})
	IZombieRoutePlanner.restore({})
	r.call("_ok", not IZombieLabRuntime.fused and IZombieLabRuntime.injection_stage == 0 and IZombieRoutePlanner.offers.is_empty() and IZombieLabRuntime.potion_limit() == 2, "IZR-12: 旧档缺字段时保留默认行为")


static func _spawn(r: Node) -> IZombieGameManager:
	var mgr := SCENE.instantiate() as IZombieGameManager
	r.get_tree().root.add_child(mgr)
	return mgr
