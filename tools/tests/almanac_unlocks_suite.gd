extends RefCounted
class_name AlmanacUnlocksSuite

## 图鉴与条件解锁系统专项回归测试（严格隔离保存状态，零污染真实存档）


static func run(r: Node) -> void:
	print("\n--- [AlmanacUnlocks] 图鉴与零数值肝度解锁系统 ---")
	var snap := UnlockService.snapshot_state()
	UnlockService.test_isolate_disk = true
	UnlockService.restore_state({
		"bypass": false,
		"backfilled": true,
		"unlocked": {"plant": {}, "item": {}, "relic": {}},
		"discovered": {"plant": {}, "item": {}, "relic": {}},
		"picks": {"plant": {}, "item": {}, "relic": {}},
		"zombie_kills": {},
		"stats": {},
		"unique_stats": {},
	}, false)

	var dr := r.get_node("/root/DataRegistry")
	var all_pids: Array = dr.call("get_all_plant_ids")
	var all_items: Array = dr.call("get_all_items")

	# 1. 验证规则与图标全部有效存在（无死链 / 无重复）
	var bad_rules := 0
	var seen_keys: Dictionary = {}
	for rule in UnlockCatalog.get_all_rules():
		var k := "%s:%s" % [str(rule["kind"]), str(rule["id"])]
		if seen_keys.has(k): bad_rules += 1
		seen_keys[k] = true
		var icon_p := str(rule.get("icon", ""))
		if icon_p == "" or not ResourceLoader.exists(icon_p): bad_rules += 1
		if str(rule["kind"]) == "plant" and dr.call("get_plant", str(rule["id"])) == null: bad_rules += 1
		if str(rule["kind"]) == "item" and dr.call("get_item", str(rule["id"])) == null: bad_rules += 1
		if str(rule["kind"]) == "relic" and TowerActConfig.get_boss_relic(str(rule["id"])).is_empty(): bad_rules += 1
	_ok(r, bad_rules == 0 and UnlockCatalog.RULES.size() == 25,
		"UnlockCatalog 25 条规则 ID/资源/图标全部有效无重复", "bad=%d n=%d" % [bad_rules, UnlockCatalog.RULES.size()])

	# 2. 验证默认解锁比例（27/35 植物、35/47 饰品、12/17 圣物）及防软锁核心植物
	var unl_p := 0; var unl_i := 0; var unl_r := 0
	for pid in all_pids:
		if UnlockService.is_plant_unlocked(str(pid)): unl_p += 1
	for it in all_items:
		if it is ItemData and UnlockService.is_item_unlocked((it as ItemData).item_id): unl_i += 1
	for rv in TowerActConfig.BOSS_RELICS:
		if UnlockService.is_relic_unlocked(str((rv as Dictionary)["id"])): unl_r += 1
	var core_ok := UnlockService.is_plant_unlocked("peashooter") and UnlockService.is_plant_unlocked("sunflower") \
		and UnlockService.is_plant_unlocked("snow_pea") and UnlockService.is_plant_unlocked("blover") \
		and UnlockService.is_plant_unlocked("magnet_shroom") and UnlockService.is_plant_unlocked("cherry_bomb")
	var locked_ok := (not UnlockService.is_plant_unlocked("winter_melon")) and (not UnlockService.is_item_unlocked("lucky_dice")) \
		and (not UnlockService.is_relic_unlocked("relic_burn_bridges"))
	var locked_p := 0; var locked_i := 0; var locked_r := 0
	for rule in UnlockCatalog.RULES:
		var rk := str(rule["kind"])
		if rk == "plant": locked_p += 1
		elif rk == "item": locked_i += 1
		elif rk == "relic": locked_r += 1
	_ok(r, unl_p == all_pids.size() - locked_p and unl_i == all_items.size() - locked_i and unl_r == TowerActConfig.BOSS_RELICS.size() - locked_r and core_ok and locked_ok,
		"初始解锁数量准确 (%d/%d植物, %d/%d饰品, %d/%d圣物) 且核心对策卡未锁定" % [unl_p, all_pids.size(), unl_i, all_items.size(), unl_r, TowerActConfig.BOSS_RELICS.size()],
		"p=%d i=%d r=%d core=%s lock=%s" % [unl_p, unl_i, unl_r, core_ok, locked_ok])

	# 3. 池子门禁过滤验证（开局补给台/商店/Boss 圣物池）
	var starter_pool := StarterShopService.get_sorted_pool_ids("all", dr)
	var gate_starter_ok := (not ("melon_pult" in starter_pool)) and (not ("winter_melon" in starter_pool)) and ("peashooter" in starter_pool)
	var shop_items_ok := true
	for _i in range(8):
		for o in ShopService.roll_shop_offers(10, "day_frontyard", 5, 1.0):
			if str(o.get("kind", "")) == "item" and not UnlockService.is_item_unlocked(str(o.get("item_id", ""))): shop_items_ok = false
			if str(o.get("kind", "")) == "plant" and not UnlockService.is_plant_unlocked(str(o.get("plant_id", ""))): shop_items_ok = false
	var relic_pool := BossRelicChoiceService.roll(TowerActConfig.BOSS_RELICS, [], 3, RandomNumberGenerator.new(), null)
	var gate_relic_ok := relic_pool.size() == 3
	for rel in relic_pool:
		if not UnlockService.is_relic_unlocked(str(rel["id"])): gate_relic_ok = false
	_ok(r, gate_starter_ok and shop_items_ok and gate_relic_ok,
		"开局补给台/波间商店/Boss 圣物池严格排除未解锁项且不崩溃",
		"st=%s sh=%s rl=%s" % [gate_starter_ok, shop_items_ok, gate_relic_ok])

	# 4. 前置依赖与条件解锁 + 纸条队列验证
	UnlockService.set_stat_max("act2_ice_clear", 1, false)
	var pre_blocked := UnlockService.evaluate_unlocks(false)
	var wm_still_locked := not UnlockService.is_plant_unlocked("winter_melon")
	UnlockService.set_stat_max("max_act_cleared", 1, false)
	UnlockService.add_stat("total_shop_rerolls", 12, false)
	var slips := UnlockService.evaluate_and_queue(false)
	var wm_now_unlocked := UnlockService.is_plant_unlocked("melon_pult") and UnlockService.is_plant_unlocked("winter_melon") and UnlockService.is_item_unlocked("lucky_dice")
	var queued := UnlockService.consume_pending_slips()
	_ok(r, wm_still_locked and pre_blocked.is_empty() and wm_now_unlocked and slips.size() >= 3 and queued.size() == slips.size(),
		"冰瓜遵循西瓜前置依赖，达标后正确解锁并入队纸条通知",
		"blk=%s unl=%s slips=%d" % [wm_still_locked, wm_now_unlocked, slips.size()])

	# 5. 三态收录与统计验证
	UnlockService.mark_discovered("item", "lucky_dice", true, false)
	var st_ok := UnlockService.get_entry_state("item", "lucky_dice") == "discovered" \
		and UnlockService.get_pick_count("item", "lucky_dice") == 1 \
		and UnlockService.get_entry_state("plant", "melon_pult") == "unlocked" \
		and UnlockService.get_entry_state("plant", "starfruit") == "locked"
	_ok(r, st_ok, "图鉴三态 (locked / unlocked / discovered) 与拾取计数准确")

	# 6. 5 标签页统一图鉴弹窗与纸条弹窗挂载/释放验证
	var p_ov := PlantAlmanacOverlay.new(); r.add_child(p_ov)
	var i_ov := ItemAlmanacOverlay.open(r, 60)
	var r_ov := RelicAlmanacOverlay.open(r, 60)
	var z_ov := ZombieAlmanacOverlay.open(r, 60)
	var w_ov := WeatherAlmanacOverlay.open(r, 60)
	var slip_ov := UnlockSlipHelper.show_custom_slips(r, slips.slice(0, 1))
	await r.get_tree().process_frame
	var ui_ok: bool = p_ov != null and i_ov != null and r_ov != null and z_ov != null and w_ov != null \
		and slip_ov != null and i_ov.get_filtered_ids().size() == all_items.size() + TowerActConfig.BOSS_RELICS.size() \
		and r_ov.call("get_filtered_ids").size() == TowerActConfig.BOSS_RELICS.size()
	for ov in [p_ov, i_ov, r_ov, z_ov, w_ov, slip_ov]:
		if ov != null and is_instance_valid(ov): ov.queue_free()
	await r.get_tree().process_frame
	_ok(r, ui_ok, "五套统一图鉴浮层与解锁纸条弹窗均可正常渲染并释放")

	UnlockService.test_isolate_disk = false
	UnlockService.restore_state(snap, false)


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
