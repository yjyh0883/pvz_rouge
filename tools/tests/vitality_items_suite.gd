extends RefCounted
class_name VitalityItemsSuite

## 生命上限与恢复生命饰品（薄荷急救茶/蜂蜜罐/大门门闩/露水瓶/金脑护符/备用草皮）与满池重复兜底回归测试（VIT-1..VIT-5）

const EXPECTED_ITEMS: Dictionary = {
	"dave_mint_tea": {"price": 26, "rarity": "common"},
	"sunflower_honey_jar": {"price": 38, "rarity": "rare"},
	"iron_door_latch": {"price": 42, "rarity": "rare"},
	"wisdom_dew_flask": {"price": 58, "rarity": "epic"},
	"immortal_brain_charm": {"price": 78, "rarity": "legend"},
}


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _spawn_gm(r: Node) -> GameManager:
	var ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var gm: GameManager = ps.instantiate() as GameManager
	r.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	if gm.zombie_spawner != null:
		gm.zombie_spawner.wave_active = false
		gm.zombie_spawner.is_spawning = false
	return gm


static func _spawn_zombie(gm: Node, zid: String, row: int, x: float, is_boss: bool = false) -> ZombieBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.is_boss = is_boss
	zb.row = row
	zb.position = Vector2(x, GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
	zb.setup(zd)
	gm.add_child(zb)
	return zb


static func _cleanup_gm(r: Node, gm: Node) -> void:
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n--- [VitalityItems] 生命饰品/满血盈能/满池重复兜底回归 ---")
	await _test_vit1_resources_and_icons(r)
	await _test_vit2_acquire_and_full_hp_buff(r)
	await _test_vit3_breach_saves(r)
	await _test_vit4_buff_duration_and_non_stacking(r)
	await _test_vit5_repeatable_fallback_and_cap(r)


static func _test_vit1_resources_and_icons(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var ok_all: bool = true
	var detail: String = ""
	for iid: String in EXPECTED_ITEMS:
		var spec: Dictionary = EXPECTED_ITEMS[iid]
		var it: ItemData = dr.call("get_item", iid) as ItemData
		if it == null:
			ok_all = false; detail += iid + ":missing "; continue
		if it.price != int(spec["price"]) or it.rarity != str(spec["rarity"]):
			ok_all = false; detail += "%s:meta " % iid
		if not ResourceLoader.exists(it.icon_path):
			ok_all = false; detail += "%s:icon_path " % iid; continue
		var tex: Texture2D = VisualAssets.get_texture(it.icon_path)
		var img: Image = tex.get_image() if tex != null else null
		if img == null or img.get_width() != 128 or img.get_height() != 128 or img.get_pixel(0, 0).a > 0.1:
			ok_all = false; detail += "%s:icon_bad " % iid
	var sod: ItemData = dr.call("get_item", "filler_spare_sod") as ItemData
	var sod_ok: bool = sod != null and sod.description.contains("可重复获取")
	_ok(r, ok_all and sod_ok, "VIT-1: 5件新生命饰品资源/价格/稀有度/128x128透明图标与备用草皮文案正确", detail)
	await r.get_tree().process_frame


static func _test_vit2_acquire_and_full_hp_buff(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9401)
	var base_max: int = RunModifierHelper.get_max_lives(rd)

	# 薄荷急救茶：低血回复 2♥；营地休整 +1♥；满血触发满血盈能
	rd.set("run_lives", 2)
	rd.call("acquire_item", dr.call("get_item", "dave_mint_tea"))
	var tea_heal_ok: bool = int(rd.get("run_lives")) == 4 and VitalityItemEffects.get_full_hp_cd_remaining(rd) == 0
	var rest_ev: Dictionary = CampRestService.build_event(rd)
	var rest_heal_amt: int = int(((rest_ev.get("choices", []) as Array)[0] as Dictionary).get("amount", 0))
	var tea_rest_ok: bool = rest_heal_amt == BalanceCurveService.get_rest_heal(1, base_max, 0) + 1
	rd.call("acquire_item", dr.call("get_item", "dave_mint_tea"))
	var tea_buff_ok: bool = int(rd.get("run_lives")) == base_max and VitalityItemEffects.get_full_hp_cd_remaining(rd) == 3

	# 冷却倍率生效 (卡组/手套/怀表/集火)
	var cd_m_ok: bool = (
		is_equal_approx(VitalityItemEffects.get_cd_mult(rd), 0.95)
		and is_equal_approx(RunModifierHelper.get_card_cd_mult(rd), 0.95)
		and is_equal_approx(ToolUpgradeService.get_glove_cooldown(10.0, rd), 9.5)
		and is_equal_approx(ToolUpgradeService.get_chrono_cooldown(rd), 16.0 * 0.95)
		and is_equal_approx(BrainTraitService.get_focus_cd(rd), 12.0 * 0.95)
	)

	# 向日葵蜂蜜罐：+1 上限 +1 回复；每 2 场战斗回 1♥（满血触发满血盈能）
	rd.call("acquire_item", dr.call("get_item", "sunflower_honey_jar"))
	var honey_acq_ok: bool = RunModifierHelper.get_max_lives(rd) == base_max + 1 and int(rd.get("run_lives")) == base_max + 1
	rd.set("run_lives", base_max)
	VitalityItemEffects.on_battle_victory(rd, "A")
	var honey_w1_no: bool = int(rd.get("run_lives")) == base_max
	VitalityItemEffects.on_battle_victory(rd, "A")
	var honey_w2_ok: bool = int(rd.get("run_lives")) == base_max + 1

	# 铁艺大门门闩：+2 上限（不直接回血）+ 修 1 辆推车
	var d_rows: Array = rd.get("damaged_mower_rows") as Array
	d_rows.clear()
	d_rows.append(1)
	d_rows.append(3)
	var hp_pre_l: int = int(rd.get("run_lives"))
	var max_pre_l: int = RunModifierHelper.get_max_lives(rd)
	rd.call("acquire_item", dr.call("get_item", "iron_door_latch"))
	var latch_ok: bool = (
		RunModifierHelper.get_max_lives(rd) == max_pre_l + 2
		and int(rd.get("run_lives")) == hp_pre_l
		and d_rows.size() == 1
	)

	# 智慧树露水瓶：+1 上限 +3 回复，溢奶触发满血盈能；S 评价额外回 1♥
	rd.call("acquire_item", dr.call("get_item", "wisdom_dew_flask"))
	var dew_acq_ok: bool = (
		RunModifierHelper.get_max_lives(rd) == max_pre_l + 3
		and int(rd.get("run_lives")) == mini(max_pre_l + 3, hp_pre_l + 3)
	)
	rd.set("run_lives", max_pre_l + 1)
	VitalityItemEffects.on_battle_victory(rd, "S")
	var dew_s_ok: bool = int(rd.get("run_lives")) == max_pre_l + 2

	# 不朽金脑护符：+3 上限 + 回满 + 1 次复活
	rd.set("run_lives", 2)
	var max_pre_c: int = RunModifierHelper.get_max_lives(rd)
	rd.call("acquire_item", dr.call("get_item", "immortal_brain_charm"))
	var charm_ok: bool = (
		RunModifierHelper.get_max_lives(rd) == max_pre_c + 3
		and int(rd.get("run_lives")) == max_pre_c + 3
		and VitalityItemEffects.get_immortal_revive_charges(rd) == 1
	)

	_ok(r, tea_heal_ok and tea_rest_ok and tea_buff_ok and cd_m_ok and honey_acq_ok and honey_w1_no and honey_w2_ok and latch_ok and dew_acq_ok and dew_s_ok and charm_ok,
		"VIT-2: 5件新饰品拾取/休整/战斗回复与满血盈能冷却-5%全链路正确",
		"tea=%s/%s/%s cd=%s hon=%s/%s/%s lat=%s dew=%s/%s ch=%s" % [str(tea_heal_ok), str(tea_rest_ok), str(tea_buff_ok), str(cd_m_ok), str(honey_acq_ok), str(honey_w1_no), str(honey_w2_ok), str(latch_ok), str(dew_acq_ok), str(dew_s_ok), str(charm_ok)])
	rd.call("reset_run")
	await r.get_tree().process_frame


static func _test_vit3_breach_saves(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9402)
	var gm: GameManager = await _spawn_gm(r)

	# 1) 铁艺大门门闩：每幕免 1 次破门并清掉本路残怪，同幕第 2 次不免
	rd.call("acquire_item", dr.call("get_item", "iron_door_latch"))
	gm.lives = 3; rd.set("run_lives", 3)
	var z1: ZombieBase = _spawn_zombie(gm, "basic", 2, 35.0)
	var z1_lane: ZombieBase = _spawn_zombie(gm, "cone", 2, 500.0)
	var latch_saved1: bool = VitalityItemEffects.try_prevent_breach(gm, z1, rd)
	await r.get_tree().process_frame
	var lane_cleared: bool = (not is_instance_valid(z1) or not z1.is_active) and (not is_instance_valid(z1_lane) or not z1_lane.is_active)
	var z2: ZombieBase = _spawn_zombie(gm, "basic", 2, 35.0)
	var latch_blocked_same_act: bool = not VitalityItemEffects.try_prevent_breach(gm, z2, rd)
	# 切到下一幕应重置
	rd.set("current_act", 2)
	var latch_reset_act2: bool = VitalityItemEffects.try_prevent_breach(gm, z2, rd)

	# 2) 不朽金脑护符：致命破门（lives==1）复活至 2♥ 并击退全场僵尸，重复获得刷新复活次数
	rd.call("acquire_item", dr.call("get_item", "immortal_brain_charm"))
	gm.lives = 1; rd.set("run_lives", 1)
	var zb_breach: ZombieBase = _spawn_zombie(gm, "basic", 1, 35.0)
	var zb_other: ZombieBase = _spawn_zombie(gm, "basic", 3, 400.0)
	var rev_ok: bool = VitalityItemEffects.try_prevent_breach(gm, zb_breach, rd)
	var rev_state_ok: bool = (
		rev_ok and gm.lives == 2 and int(rd.get("run_lives")) == 2
		and VitalityItemEffects.get_immortal_revive_charges(rd) == 0
		and zb_other.position.x > 650.0 and zb_other.is_stunned
	)
	gm.lives = 1; rd.set("run_lives", 1)
	var no_second_rev: bool = not VitalityItemEffects.try_prevent_breach(gm, zb_other, rd)
	rd.call("acquire_item", dr.call("get_item", "immortal_brain_charm"))
	var refreshed_ok: bool = VitalityItemEffects.get_immortal_revive_charges(rd) == 1

	_ok(r, latch_saved1 and lane_cleared and latch_blocked_same_act and latch_reset_act2 and rev_state_ok and no_second_rev and refreshed_ok,
		"VIT-3: 大门门闩每幕免1次破门并清路、金脑护符致命复活至2♥击退全场且重复获取刷新次数",
		"l1=%s cl=%s blk=%s act2=%s rev=%s n2=%s ref=%s" % [str(latch_saved1), str(lane_cleared), str(latch_blocked_same_act), str(latch_reset_act2), str(rev_state_ok), str(no_second_rev), str(refreshed_ok)])
	await _cleanup_gm(r, gm)


static func _test_vit4_buff_duration_and_non_stacking(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9403)
	VitalityItemEffects.grant_full_hp_cd_buff(rd)
	VitalityItemEffects.grant_full_hp_cd_buff(rd) # 重复触发不叠加倍率、不超 3 场
	var rem0: int = VitalityItemEffects.get_full_hp_cd_remaining(rd)
	var m0: float = VitalityItemEffects.get_cd_mult(rd)
	VitalityItemEffects.on_battle_victory(rd, "A")
	var rem1: int = VitalityItemEffects.get_full_hp_cd_remaining(rd)
	VitalityItemEffects.grant_full_hp_cd_buff(rd) # 刷新回 3 场，倍率仍为 0.95
	var rem_ref: int = VitalityItemEffects.get_full_hp_cd_remaining(rd)
	var m_ref: float = VitalityItemEffects.get_cd_mult(rd)
	VitalityItemEffects.on_battle_victory(rd, "A")
	VitalityItemEffects.on_battle_victory(rd, "A")
	VitalityItemEffects.on_battle_victory(rd, "A")
	var rem_end: int = VitalityItemEffects.get_full_hp_cd_remaining(rd)
	var m_end: float = VitalityItemEffects.get_cd_mult(rd)

	_ok(r, rem0 == 3 and is_equal_approx(m0, 0.95) and rem1 == 2 and rem_ref == 3 and is_equal_approx(m_ref, 0.95) and rem_end == 0 and is_equal_approx(m_end, 1.0),
		"VIT-4: 满血盈能严格持续3场(刷新不叠加倍率)后恢复1.0",
		"r0=%d r1=%d rf=%d end=%d m=%.2f/%.2f/%.2f" % [rem0, rem1, rem_ref, rem_end, m0, m_ref, m_end])
	rd.call("reset_run")
	await r.get_tree().process_frame


static func _test_vit5_repeatable_fallback_and_cap(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9404)
	rd.set("card_slots", RunMetaHelper.get_card_slot_cap(rd))
	var owned: Array = rd.get("owned_items") as Array
	for iv: Variant in (dr.call("get_all_items") as Array):
		var it: ItemData = iv as ItemData
		if it == null: continue
		owned.append(it.item_id)
		owned.append(it.item_id)
	# 所有饰品拿满后：商店、精英掉宝、随机事件、盲盒均回退到 6 件可重复生命饰品
	var shop_offers: Array[Dictionary] = ShopService.roll_shop_offers(9, "day_frontyard", 6, 1.0, RandomNumberGenerator.new())
	var shop_ok: bool = false
	for o: Dictionary in shop_offers:
		if str(o.get("kind", "")) == "item" and VitalityItemEffects.is_repeatable_fallback_item(str(o.get("item_id", ""))):
			shop_ok = true
	var elite_items: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(rd, 2, RandomNumberGenerator.new())
	var elite_ok: bool = elite_items.size() == 2 and VitalityItemEffects.is_repeatable_fallback_item(str(elite_items[0]["item_id"]))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new(); rng.seed = 42
	var ev_txt: String = MapEventRewardHelper.grant_random_item(rd, rng)
	var ev_ok: bool = ev_txt.contains("获得战备饰品")
	var box_ok: bool = true
	for _i in range(10):
		var br: Dictionary = ShopPromoHelper.open_mystery_box(rd)
		if str(br.get("kind", "")) == "empty":
			box_ok = false
	# 生命上限硬顶 30♥
	for _k in range(25):
		VitalityItemEffects.apply_on_acquire(rd, "immortal_brain_charm")
	var cap_ok: bool = RunModifierHelper.get_max_lives(rd) == VitalityItemEffects.MAX_LIVES_HARD_CAP
	# MapRunInfoRenderer 合并同名计数 ×N
	var agg: Array[Dictionary] = MapRunInfoRenderer.collect_entries([], ["dave_mint_tea", "dave_mint_tea", "dave_mint_tea"])
	var badge_ok: bool = agg.size() == 1 and str(agg[0].get("badge", "")) == "×3"

	_ok(r, shop_ok and elite_ok and ev_ok and box_ok and cap_ok and badge_ok,
		"VIT-5: 满池后商店/精英/事件/盲盒解锁6件生命饰品无限重复，上限封顶30♥且背包合并×N",
		"shop=%s elite=%s ev=%s box=%s cap=%s(max=%d) bdg=%s" % [str(shop_ok), str(elite_ok), str(ev_ok), str(box_ok), str(cap_ok), RunModifierHelper.get_max_lives(rd), str(badge_ok)])
	rd.call("reset_run")
	await r.get_tree().process_frame
