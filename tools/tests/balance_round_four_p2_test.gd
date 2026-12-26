extends RefCounted
class_name BalanceRoundFourP2Test

## 第四轮平衡 P2（节奏与体验优化）专项回归测试


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


static func run(r: Node) -> void:
	print("\n---------- Y. 第四轮平衡 P2 专项回归 ----------")
	await _test_boss_early_call_and_intermission(r)
	_test_late_act3_wave_compression(r)
	await _test_cob_cannon_auto_aim(r)
	await _test_shop_layered_desc_and_synergy_preview(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_boss_early_call_and_intermission(r: Node) -> void:
	var wd := NodeWaveDirector.new()
	var sp := ZombieSpawner.new()
	r.add_child(wd); r.add_child(sp)
	wd._gm = null
	wd._theme = DataRegistry.get_theme("day_frontyard")
	wd._wave_mod = {"id": "boss", "boss_entry_sec": 40.0}
	wd.batches = [[{"id": "basic"}], [{"id": "basic", "boss": true}]]
	wd.total_waves = 2
	wd.sub_index = 1
	wd._pending = true
	wd._timer = 20.0
	wd._boss_elapsed = 8.0

	var ws_lock: Dictionary = wd.get_wait_state(sp)
	var skip_locked: bool = wd.skip_wait(sp)
	var meter := PvzWaveMeter.new()
	r.add_child(meter)
	meter.bind_spawner(sp, wd)
	meter._sync_skip_button()
	var btn_lock_ok: bool = meter._skip_wait_btn.visible and meter._skip_wait_btn.disabled and ("首领将至" in meter._skip_wait_btn.text)

	wd._boss_elapsed = 16.0
	var ws_call: Dictionary = wd.get_wait_state(sp)
	meter._sync_skip_button()
	var btn_call_ok: bool = meter._skip_wait_btn.visible and (not meter._skip_wait_btn.disabled) and ("迎战首领" in meter._skip_wait_btn.text)
	var skip_unlocked: bool = wd.skip_wait(sp)

	var const_ok: bool = is_equal_approx(NodeWaveDirector.INTERMISSION, 1.1) and is_equal_approx(NodeWaveDirector.INTERMISSION_FINAL, 2.0)
	sp.is_spawning = false; sp.spawn_queue.clear()
	meter.queue_free(); wd.queue_free(); sp.queue_free()
	await r.get_tree().process_frame
	_ok(r, const_ok and str(ws_lock["kind"]) == "boss_lock" and not skip_locked and btn_lock_ok and str(ws_call["kind"]) == "boss_call" and btn_call_ok and skip_unlocked,
		"R4-P2-1: 波间休整1.1s/2.0s，首领前15s锁定不可提前呼出，15s后解锁迎战首领并正确同步按钮态",
		"const=%s lock=%s/%s/%s call=%s/%s/%s" % [str(const_ok), str(ws_lock["kind"]), str(skip_locked), str(btn_lock_ok), str(ws_call["kind"]), str(btn_call_ok), str(skip_unlocked)])


static func _test_late_act3_wave_compression(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var th := dr.call("get_theme", "day_frontyard") as ThemeData
	var rng := RunRngService.derive_rng(64202, "r4_p2_wave", 33)
	var n_first := MapNode.new(); n_first.node_type = MapNode.NodeType.BATTLE; n_first.col = 1
	MapEncounterBuilder.populate_node_blueprint(n_first, th, rng, "normal", 3)
	var n_late := MapNode.new(); n_late.node_type = MapNode.NodeType.BATTLE; n_late.col = 9
	MapEncounterBuilder.populate_node_blueprint(n_late, th, rng, "normal", 3)
	var n_elite := MapNode.new(); n_elite.node_type = MapNode.NodeType.ELITE; n_elite.col = 9
	MapEncounterBuilder.populate_node_blueprint(n_elite, th, rng, "normal", 3)
	var p33 := BalanceCurveService.adjust_late_normal_pacing(33, true, 7, 2800, true)
	var ok_w: bool = n_first.sub_waves == 7 and n_late.sub_waves == 6 and n_elite.sub_waves == 8 and int(p33["sub_waves"]) == 6 and int(p33["budget"]) == 2400
	_ok(r, ok_w,
		"R4-P2-2: 第三幕首层保持7波、末段F32-F35普通战压至6波并按6/7缩放预算、精英保持8波",
		"f25=%d f33=%d el=%d p33=%s" % [n_first.sub_waves, n_late.sub_waves, n_elite.sub_waves, str(p33)])


static func _test_cob_cannon_auto_aim(r: Node) -> void:
	RunData.start_brain_run("ocd", ["cob_cannon"], "day_frontyard", "normal", 64203)
	var host := Node2D.new()
	r.get_tree().root.add_child(host)
	var cob := (load("res://scenes/plants/cob_cannon.tscn") as PackedScene).instantiate() as CobCannon
	cob.position = Vector2(320, 360)
	cob.setup(DataRegistry.get_plant("cob_cannon"), 1, 0, 0)
	cob.set_process(false)
	host.add_child(cob)
	var default_off: bool = not cob.auto_aim
	cob.toggle_auto_aim()
	var toggle_on: bool = cob.auto_aim

	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var z_far := z_ps.instantiate() as ZombieBase
	z_far.row = 2; z_far.position = Vector2(1050, 360); z_far.custom_speed_mult = 0.0
	z_far.setup(DataRegistry.get_zombie("basic")); z_far.set_process(false); host.add_child(z_far)
	ZombieSpatialCache.invalidate()
	var res_single: Dictionary = CobAutoAimHelper.find_best_target(r.get_tree(), 155.0)
	var skip_single: bool = not bool(res_single["found"])

	var z_b := z_ps.instantiate() as ZombieBase
	z_b.row = 2; z_b.position = Vector2(880, 360); z_b.custom_speed_mult = 0.0
	z_b.setup(DataRegistry.get_zombie("basic")); z_b.set_process(false); host.add_child(z_b)
	var z_c := z_ps.instantiate() as ZombieBase
	z_c.row = 2; z_c.position = Vector2(920, 360); z_c.custom_speed_mult = 0.0
	z_c.setup(DataRegistry.get_zombie("basic")); z_c.set_process(false); host.add_child(z_c)
	ZombieSpatialCache.invalidate()
	var res_cluster: Dictionary = CobAutoAimHelper.find_best_target(r.get_tree(), 155.0)
	cob._auto_scan_cd = 0.0
	cob._attack_process(0.05)
	var fired_ok: bool = bool(res_cluster["found"]) and cob.cannon_state == CobCannon.CannonState.SHOOTING

	host.queue_free()
	ZombieSpatialCache.invalidate()
	await r.get_tree().process_frame
	_ok(r, default_off and toggle_on and skip_single and fired_ok,
		"R4-P2-3: 玉米加农炮默认手动、可切换自动索敌、单只远端普僵不开炮、怪群自动锁定开炮",
		"off=%s on=%s skip1=%s fire=%s(score=%.1f)" % [str(default_off), str(toggle_on), str(skip_single), str(fired_ok), float(res_cluster.get("score", 0.0))])


static func _test_shop_layered_desc_and_synergy_preview(r: Node) -> void:
	RunData.start_brain_run("ocd", ["sunflower"], "day_frontyard", "normal", 64204)
	var it_prism: ItemData = DataRegistry.get_item("sun_prism")
	var it_emp: ItemData = DataRegistry.get_item("emp_armor_core")
	var it_heavy: ItemData = DataRegistry.get_item("heavy_pea")
	var l_emp := ShopOfferPreviewHelper.format_layered_item_desc(it_emp)
	var l_heavy := ShopOfferPreviewHelper.format_layered_item_desc(it_heavy)
	var layer_ok: bool = str(l_emp["unique_tag"]) == "唯一机制" and str(l_emp["tradeoff"]).begins_with("代价:") and str(l_heavy["unique_tag"]) == "可叠2件"

	var prism_offer := {"kind": "item", "item_id": "sun_prism", "rarity": it_prism.rarity, "name": it_prism.item_name, "price": 50, "icon_path": it_prism.icon_path}
	var prev := ShopOfferPreviewHelper.compute_offer_synergy_preview(prism_offer, RunData)
	var syn_ok: bool = ("产阳(2)" in (prev["activated"] as Array)) and float((prev["net_deltas"] as Dictionary).get("sun_efficiency", 0.0)) > 0.0

	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	r.get_tree().root.add_child(shop)
	await r.get_tree().process_frame
	var det := ShopDetailAlmanacHelper.build_offer_detail_overlay(shop, prism_offer)
	var has_box: bool = det != null and det.find_child("ItemPreviewBox", true, false) != null
	det.queue_free()
	shop.queue_free()
	await r.get_tree().process_frame
	_ok(r, layer_ok and syn_ok and has_box,
		"R4-P2-4: 饰品分层说明(唯一/可叠/代价)、商店羁绊净收益预览(产阳2)及详情预览盒正常渲染",
		"layer=%s(emp=%s,trade=%s,heavy=%s) syn=%s(%s) box=%s" % [str(layer_ok), str(l_emp["unique_tag"]), str(l_emp["tradeoff"]), str(l_heavy["unique_tag"]), str(syn_ok), str(prev["activated"]), str(has_box)])
