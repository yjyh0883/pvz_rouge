extends RefCounted

const BATTLE: PackedScene = preload("res://scenes/izombie_game.tscn")
const POTION = preload("res://scripts/izombie/izombie_potion_catalog.gd")
const STOCK = preload("res://scripts/izombie/izombie_potion_runtime.gd")
const EFFECT = preload("res://scripts/izombie/izombie_potion_combat.gd")
const FIELD = preload("res://scripts/izombie/izombie_potion_field.gd")


static func run(r: Node) -> void:
	print("\n--- [Suite IZombiePotions] Milestone A ---")
	_test_economy(r)
	await _test_shop(r)
	await _test_belt_and_acid(r)
	_test_zombie_effects(r)
	_test_catalyst(r)


static func _test_economy(r: Node) -> void:
	var gate_ok: bool = true
	var catalyst_found: bool = false
	for seed_value: int in range(100, 180):
		var early: Array[Dictionary] = POTION.roll_offers(3, seed_value)
		var later: Array[Dictionary] = POTION.roll_offers(4, seed_value)
		gate_ok = gate_ok and early.size() == 2 and early[0]["id"] != early[1]["id"] and early == POTION.roll_offers(3, seed_value)
		for offer: Dictionary in early:
			gate_ok = gate_ok and offer["id"] != POTION.CATALYST
		for offer: Dictionary in later:
			catalyst_found = catalyst_found or offer["id"] == POTION.CATALYST
	r.call("_ok", gate_ok and catalyst_found, "IZP-1: 每关固定两个不同药剂，第 4 关起出现催化液")
	STOCK.reset_run()
	STOCK.reward_brain(8)
	STOCK.reward_brain(16)
	STOCK.reward_brain(24)
	r.call("_ok", STOCK.belt == [POTION.RAGE, POTION.GEL, POTION.ELIXIR] and STOCK.reward_brain(32) == 15,
		"IZP-2: 吞脑里程碑轮换发放，满 3 格折算 15 币")
	STOCK.reset_run()
	STOCK.restore([POTION.GEL, POTION.GEL, POTION.GEL], [])
	r.call("_ok", STOCK.belt.size() == 2 and STOCK.reward_brain(16) == 15 and not STOCK.can_store(POTION.GEL), "IZP-3: 单种至多 2 瓶，重复的免费药剂折算")
	STOCK.reset_run()
	STOCK.grant_stage_supply(5)
	var no_early: bool = STOCK.belt.is_empty()
	STOCK.grant_stage_supply(6)
	STOCK.grant_stage_supply(7)
	var no_repeat: bool = STOCK.belt == [POTION.RAGE]
	STOCK.belt.clear()
	STOCK.grant_stage_supply(7)
	r.call("_ok", no_early and no_repeat and STOCK.belt == [POTION.GEL], "IZP-4: 第 6 关起空腰带兜底，按奇偶轮换")


static func _test_shop(r: Node) -> void:
	var mgr: IZombieGameManager = _enter(r, 4)
	IZombieRogueRuntime.add_relic("brain_greed")
	IZombieMode.brains_eaten_total = 7
	mgr._eat_brain(0, null)
	r.call("_ok", IZombieRogueCatalog.get_relic("brain_greed")["price"] == 75 and IZombieMode.zomboss_coins == 40 and STOCK.belt == [POTION.RAGE],
		"IZP-5: 贪婪脑宴 75 币、每脑 +10，实战第 8 脑发放首瓶")
	IZombieMode.zomboss_coins = 300
	mgr._on_stage_cleared()
	var shop: IZombieShopOverlay = mgr.open_supply_shop()
	var offer: Dictionary = IZombieMode.supply_offers["potions"][0]
	var id: String = offer["id"]
	var before: int = IZombieMode.zomboss_coins
	_press(shop._root, "PotionShelfTab")
	var bought: bool = _press(shop._root, "BuyPotion_" + id)
	var repeated: bool = _press(shop._root, "BuyPotion_" + id)
	var inventory: Array[String] = STOCK.belt.duplicate()
	mgr.free()
	var restored: bool = IZombieSaveService.restore_checkpoint()
	r.call("_ok", bought and not repeated and restored and STOCK.belt == inventory and STOCK.bought_at_supply == [id]
		and IZombieMode.zomboss_coins == before - int(offer["price"]) and IZombieMode.supply_offers["potions"][0] == offer,
		"IZP-6: 实际货架购买只扣一次，检查点恢复腰带、商品与售出状态")
	var legacy: Dictionary = IZombieSaveService.read_checkpoint()
	legacy.erase("potions")
	legacy.erase("potion_purchases")
	legacy["supply"].erase("potions")
	var file: FileAccess = FileAccess.open(IZombieSaveService.SAVE_FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	var legacy_ok: bool = IZombieSaveService.restore_checkpoint()
	r.call("_ok", legacy_ok and STOCK.belt.is_empty() and IZombieMode.supply_offers["potions"].size() == 2, "IZP-7: 旧检查点补齐确定性货架，腰带使用空默认值")
	IZombieMode.exit()
	await r.get_tree().process_frame


static func _test_belt_and_acid(r: Node) -> void:
	var mgr: IZombieGameManager = _enter(r)
	await r.get_tree().process_frame
	var belt_ui: IZombiePotionBar = mgr.get_node("PotionBar") as IZombiePotionBar
	STOCK.belt.assign([POTION.ACID, POTION.ACID, POTION.GEL])
	belt_ui._process(0.0)
	var armed: bool = _press(belt_ui, "PotionSlot1") and belt_ui._slot == 0
	_key(belt_ui, KEY_ESCAPE)
	var canceled: bool = belt_ui._slot == -1 and STOCK.belt.size() == 3
	_key(belt_ui, KEY_Z)
	_key(belt_ui, KEY_TAB)
	var horizontal: bool = belt_ui._horizontal
	var sonar: PlantBase = mgr.grid_manager.get_plant_at(1, 2) as PlantBase
	var wall: PlantBase = mgr.grid_manager.get_plant_at(1, 1) as PlantBase
	var neighbor: PlantBase = mgr.grid_manager.get_plant_at(0, 2) as PlantBase
	var invalid: bool = not FIELD.cast(mgr, 0, Vector2.ZERO, true) and STOCK.uses == 0
	var solar_before: int = mgr.current_sun
	sonar.current_health = 0.85 * sonar.max_effective_health
	_click(belt_ui, mgr, sonar.position, MOUSE_BUTTON_LEFT)
	r.call("_ok", armed and canceled and horizontal and invalid and belt_ui._slot == -1 and STOCK.belt.size() == 2
		and is_equal_approx(wall.current_health, 0.60 * wall.max_effective_health)
		and is_equal_approx(sonar.current_health, 0.60 * sonar.max_effective_health)
		and is_equal_approx(neighbor.current_health, neighbor.max_effective_health) and mgr.current_sun == solar_before + 25,
		"IZP-8: 腰带点击与按键瞄准，Esc 取消，Tab 横置，酸雾按最大生命和产阳阈值结算")
	var throttled: bool = not FIELD.cast(mgr, 0, wall.position, true) and STOCK.remaining_cd == 6.0
	STOCK.tick(6.0)
	wall.current_health = 4.0
	var used_again: bool = FIELD.cast(mgr, 0, wall.position, true)
	STOCK.tick(6.0)
	var limited: bool = not STOCK.can_cast(0) and STOCK.uses == 2 and STOCK.belt == [POTION.GEL]
	r.call("_ok", throttled and used_again and limited and wall.is_active and is_equal_approx(wall.current_health, 1.0),
		"IZP-9: 冷却 6 秒、每关最多两瓶，酸雾最低保留 1 HP")
	STOCK.reset_stage()
	STOCK.belt.assign([POTION.ACID])
	mgr.brains_eaten[0] = true
	var rejected: bool = not FIELD.cast(mgr, 0, neighbor.position, true)
	_key(belt_ui, KEY_Z)
	_click(belt_ui, mgr, neighbor.position, MOUSE_BUTTON_RIGHT)
	r.call("_ok", rejected and belt_ui._slot == -1 and STOCK.belt.size() == 1 and STOCK.uses == 0, "IZP-10: 酸雾不可选已清空行，右键取消不消耗")
	mgr.free()


static func _test_zombie_effects(r: Node) -> void:
	var mgr: IZombieGameManager = _enter(r)
	var lead: ZombieBase = _spawn(mgr, "basic", 1, 720.0)
	var second: ZombieBase = _spawn(mgr, "cone", 0, 760.0)
	var third: ZombieBase = _spawn(mgr, "basic", 2, 735.0)
	var fourth: ZombieBase = _spawn(mgr, "bucket", 2, 790.0)
	var balloon: ZombieBase = _spawn(mgr, "balloon", 1, 780.0)
	STOCK.belt.assign([POTION.RAGE])
	lead.speed_factors.set_factor("test_horn", 1.35)
	lead.speed_factors.set_factor("test_doctrine", 1.25)
	var hit: bool = FIELD.cast(mgr, 0, lead.position, false)
	var empowered: bool = hit and EFFECT.bite_speed(lead) == 1.5 and second.has_meta(EFFECT.RAGE) and third.has_meta(EFFECT.RAGE) \
		and not fourth.has_meta(EFFECT.RAGE) and not balloon.has_meta(EFFECT.RAGE) and is_equal_approx(lead.speed_factors.get_product(), 2.2)
	EFFECT.tick(lead, 5.0)
	var tired: bool = lead.speed_factors.get_factor(EFFECT.FATIGUE) == 0.8 and EFFECT.bite_speed(lead) == 1.0
	EFFECT.tick(lead, 2.0)
	r.call("_ok", empowered and tired and not lead.speed_factors.has_factor(EFFECT.FATIGUE), "IZP-11: 肾上腺选最近 3 名地面友军，合成移速封顶 2.2，5 秒强化与 2 秒虚弱")

	STOCK.reset_stage()
	STOCK.belt.assign([POTION.GEL])
	fourth.apply_slow(0.4, 3.0)
	fourth.apply_stun(3.0, "ice_aftershock")
	var gel: bool = FIELD.cast(mgr, 0, fourth.position, false)
	var magnet: MagnetShroom = mgr.grid_manager.get_plant_at(3, 2) as MagnetShroom
	magnet._strip_target(fourth, 1)
	var shield_kept: bool = fourth.current_armor_health == 0.0 and fourth.get_meta(EFFECT.SHIELD, 0.0) == 220.0
	var hp: float = fourth.current_health
	fourth.take_damage(250.0, "fume")
	r.call("_ok", gel and shield_kept and not fourth.is_slowed and not fourth.is_stunned and is_equal_approx(fourth.current_health, hp - 30.0),
		"IZP-12: 骨胶清冰冻减速，磁力菇仅吸铁甲，穿透伤害可耗尽独立护盾")
	EFFECT.apply_to_zombie(fourth, POTION.GEL)
	EFFECT.apply_to_zombie(fourth, POTION.GEL)
	var shield: float = float(fourth.get_meta(EFFECT.SHIELD))
	var miner: ZombieBase = _spawn(mgr, "digger", 2, 890.0)
	r.call("_ok", shield == 220.0 and FIELD.find_targets(mgr, POTION.GEL, miner.position, false).is_empty()
		and FIELD.find_targets(mgr, POTION.ELIXIR, miner.position, false).is_empty(), "IZP-13: 骨胶不叠层，两种回复药剂不能选地下矿工")

	STOCK.reset_stage()
	STOCK.belt.assign([POTION.ELIXIR])
	fourth.current_health = 10.0
	var healed: bool = FIELD.cast(mgr, 0, fourth.position, false) and is_equal_approx(fourth.current_health, 10.0 + fourth.zombie_data.max_health * 0.45)
	var sunflower: PlantBase = mgr.grid_manager.get_plant_at(1, 2) as PlantBase
	var sun_shroom: PlantBase = mgr.grid_manager.get_plant_at(2, 2) as PlantBase
	var before: int = mgr.current_sun
	sun_shroom.take_damage(9999.0, fourth)
	var preserved: bool = fourth.has_meta(EFFECT.SUN_MARK)
	EFFECT.bite_plant(fourth, sunflower, 9999.0)
	r.call("_ok", healed and fourth.current_armor_health == 0.0 and fourth.get_meta(EFFECT.SHIELD, 0.0) == shield
		and preserved and not fourth.has_meta(EFFECT.SUN_MARK) and mgr.current_sun - before == 275,
		"IZP-14: 脑液仅恢复主体 45%，非啃咬击杀保留印记，啃咬击杀额外产阳一次")

	STOCK.reset_stage()
	STOCK.belt.assign([POTION.CLOAK])
	var cloaked: bool = FIELD.cast(mgr, 0, balloon.position, false) and EFFECT.is_cloaked(balloon)
	var hidden_time: float = float(balloon.get_meta(EFFECT.CLOAK, 0.0))
	var target_blocked: bool = not ZombieExtendedTraits.can_projectile_hit_zombie(null, balloon)
	balloon.is_eating = true
	EFFECT.tick(balloon, 0.01)
	EFFECT.apply_to_zombie(lead, POTION.CLOAK)
	var chomper: Chomper = mgr.grid_manager.get_plant_at(4, 2) as Chomper
	lead.row = 4
	lead.position = chomper.position + Vector2(20.0, 0.0)
	chomper._attack_process(0.02)
	mgr.brains_eaten[0] = true
	var forbidden: bool = FIELD.find_targets(mgr, POTION.CLOAK, second.position, false).is_empty()
	r.call("_ok", cloaked and hidden_time == 1.75 and target_blocked and not EFFECT.is_cloaked(balloon)
		and chomper.is_chewing and not lead.is_active and forbidden, "IZP-15: 隐雾气球减半，拒绝射手弹道和锁死行，啃咬显形且大嘴花可吞")
	mgr.free()


static func _test_catalyst(r: Node) -> void:
	var mgr: IZombieGameManager = _enter(r)
	var zombie: ZombieBase = _spawn(mgr, "basic", 1, 720.0)
	STOCK.belt.assign([POTION.CATALYST])
	var cast: bool = FIELD.cast(mgr, 0, zombie.position, false)
	var boosted: bool = zombie.speed_factors.get_factor(EFFECT.CATALYST) == 1.3
	EFFECT.tick(zombie, 1.0)
	var drained: bool = is_equal_approx(zombie.current_health, zombie.zombie_data.max_health * 0.94)
	zombie.current_health = 5.0
	EFFECT.tick(zombie, 1.0)
	var floor_ok: bool = is_equal_approx(zombie.current_health, 1.0)
	var target: PlantBase = mgr.grid_manager.get_plant_at(0, 2) as PlantBase
	var hp: float = target.current_health
	zombie.position = mgr.grid_manager.grid_to_world(1, 2)
	zombie.take_damage(2.0)
	var blasts: bool = is_equal_approx(target.current_health, hp - 150.0) and not zombie.has_meta(EFFECT.CATALYST)
	r.call("_ok", cast and boosted and drained and floor_ok and blasts, "IZP-16: 催化液每秒扣 6% 生命且不自杀，实际死亡击中竖列")
	var second: ZombieBase = _spawn(mgr, "basic", 1, 720.0)
	EFFECT.apply_to_zombie(second, POTION.CATALYST)
	second.position = mgr.grid_manager.grid_to_world(1, 2)
	mgr._eat_brain(1, second)
	r.call("_ok", not second.has_meta(EFFECT.CATALYST) and is_equal_approx(target.current_health, hp - 300.0), "IZP-17: 吞脑也引爆催化液，同时移除引爆标记")
	mgr.free()


static func _enter(r: Node, stage: int = 1) -> IZombieGameManager:
	IZombieMode.enter(stage, 28621)
	var mgr: IZombieGameManager = BATTLE.instantiate() as IZombieGameManager
	r.get_tree().root.add_child(mgr)
	mgr.start_stage(stage, {"rows": [
		{"plants": [{"id": "wallnut", "col": 2}]},
		{"plants": [{"id": "wallnut", "col": 1}, {"id": "sunflower", "col": 2}]},
		{"plants": [{"id": "peashooter", "col": 1}, {"id": "sun_shroom", "col": 2}]},
		{"plants": [{"id": "magnet_shroom", "col": 2}]},
		{"plants": [{"id": "chomper", "col": 2}]},
	]})
	mgr.set_process(false)
	for plant: Node in mgr.grid_manager.get_all_plants():
		plant.set_process(false)
	return mgr


static func _spawn(mgr: IZombieGameManager, id: String, row: int, x: float) -> ZombieBase:
	mgr.current_sun = 999
	var world := Vector2(x, mgr.grid_manager.grid_to_world(row, 0).y)
	var zombie: ZombieBase = mgr.try_deploy_zombie(id, world).get("zombie") as ZombieBase
	zombie.set_process(false)
	return zombie


static func _press(root: Node, name: String) -> bool:
	var button: Button = root.find_child(name, true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true


static func _key(bar: IZombiePotionBar, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	bar._unhandled_input(event)


static func _click(bar: IZombiePotionBar, mgr: IZombieGameManager, point: Vector2, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = mgr.get_canvas_transform() * point
	event.button_index = button
	event.pressed = true
	bar._unhandled_input(event)
