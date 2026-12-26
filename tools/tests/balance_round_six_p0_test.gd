extends RefCounted
class_name BalanceRoundSixP0Test

## 第六轮平衡 P0（信息透明度与血甲预览口径）专项回归测试


static func _ok(r: Node, cond: bool, label: String, extra: String = "") -> void:
	r.call("_ok", cond, label, extra)


static func run(r: Node) -> void:
	print("\n---------- Z. 第六轮平衡 P0 专项回归 ----------")
	_test_real_zombie_hp_preview(r)
	_test_deck_advisor_carrier_and_item_warnings(r)
	await _test_map_horizon_preview(r)
	RunData.reset_run()
	await r.get_tree().process_frame


static func _test_real_zombie_hp_preview(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var m1 := MapGenerator.generate_run_map("day_frontyard", 66101, "normal", 1)
	var m2 := MapGenerator.generate_run_map("day_frontyard", 66101, "normal", 2)
	var m3 := MapGenerator.generate_run_map("day_frontyard", 66101, "normal", 3)
	var b12: MapNode = (m1[12] as Array)[0] as MapNode
	var b24: MapNode = (m2[12] as Array)[0] as MapNode
	var b36: MapNode = (m3[12] as Array)[0] as MapNode
	var f1: MapNode = (m1[1] as Array)[0] as MapNode
	var f1_mult: float = DeckAdvisor.estimate_zombie_hp_mult("basic", false, 1, f1, "normal")
	var ok_f1: bool = is_equal_approx(f1_mult, 1.0)
	var ok_boss: bool = true
	var dbg: Array[String] = []
	for pair in [[b12, 4000.0], [b24, 15000.0], [b36, 59000.0]]:
		var bn: MapNode = pair[0] as MapNode
		var bid: String = str(bn.wave_mod.get("boss_id", ""))
		var zd: ZombieData = dr.call("get_zombie", bid) as ZombieData
		if zd == null:
			ok_boss = false; continue
		var expected_m: float = EarlyBossCatalog.absolute_hp_mult(bid, bn.wave_mod, "normal")
		var got_m: float = DeckAdvisor.estimate_zombie_hp_mult(bid, true, bn.wave_num, bn, "normal")
		var txt: String = DeckAdvisor.format_zombie_hover_detail({"id": bid, "name": bid, "is_boss": true}, bn.wave_num, bn, "normal")
		var exp_hp: int = int(round(zd.max_health * expected_m))
		var match_ok: bool = absf(got_m - expected_m) <= maxf(0.01, expected_m * 0.01) and (("血:%d" % exp_hp) in txt)
		if not match_ok:
			ok_boss = false
		dbg.append("w%d=%s(%.2f vs %.2f)" % [bn.wave_num, str(match_ok), got_m, expected_m])
	_ok(r, ok_f1 and ok_boss, "R6-P0-1: DeckAdvisor 真实血甲估算与 ZombieSpawner/EarlyBossCatalog 误差 <1%", "f1=%.2f %s" % [f1_mult, " ".join(dbg)])


static func _test_deck_advisor_carrier_and_item_warnings(r: Node) -> void:
	var roof_n := MapNode.new()
	roof_n.node_type = MapNode.NodeType.BATTLE
	roof_n.terrain_preset = "roof"
	roof_n.zombie_preview = [{"id": "balloon", "name": "气球僵尸", "count": 2}]
	var w_miss: Dictionary = DeckAdvisor.analyze_node_warnings([{"plant_id": "peashooter", "star": 1}], roof_n, [])
	var miss_txt: String = " | ".join(w_miss.get("warnings", []) as Array)
	var roof_warn_ok: bool = "屋顶" in miss_txt and "气球" in miss_txt
	var w_apple: Dictionary = DeckAdvisor.analyze_node_warnings([{"plant_id": "peashooter", "star": 1}, {"plant_id": "flower_pot", "star": 1}], roof_n, ["newton_gravity_apple"])
	var apple_ok: bool = not bool(w_apple.get("has_warning", true))
	var pool_n := MapNode.new()
	pool_n.node_type = MapNode.NodeType.BATTLE
	pool_n.terrain_preset = "pool"
	var w_pool: Dictionary = DeckAdvisor.analyze_node_warnings([{"plant_id": "peashooter", "star": 1}], pool_n, [])
	var pool_ok: bool = "泳池" in (" | ".join(w_pool.get("warnings", []) as Array))
	_ok(r, roof_warn_ok and apple_ok and pool_ok, "R6-P0-2: DeckAdvisor 覆盖屋顶花盆/泳池睡莲缺失预警并识别引力苹果对空", "roof=%s apple=%s pool=%s" % [str(roof_warn_ok), str(apple_ok), str(pool_ok)])


static func _test_map_horizon_preview(r: Node) -> void:
	RunData.start_brain_run("ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 66103)
	RunData.ensure_map_initialized()
	var cur: MapNode = RunData.get_current_map_node()
	var n2 := MapNode.new()
	n2.node_type = MapNode.NodeType.BATTLE
	n2.terrain_preset = "roof"
	n2.time_of_day = "night"
	n2.env_hazard = {"id": "rain", "name": "暴雨"}
	n2.zombie_preview = [{"id": "catapult", "name": "投石车僵尸", "count": 1}]
	var h2: Dictionary = MapHorizonPreviewHelper.build_masked_horizon(n2, 2, RunData.deck, [])
	var h2_ok: bool = ("前瞻(+2步)" in str(h2["env_text"])) and ("屋顶" in str(h2["env_text"])) and ("暴雨" in str(h2["env_text"])) and ("投石" in str(h2["env_text"])) and ("花盆" in str(h2["tip_text"]))

	var ls := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	r.get_tree().root.add_child(ls)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var insp: MapNodeInspector = ls.inspector_panel
	var target_2: MapNode = null
	for n1v in cur.connected_nodes:
		var n1 := n1v as MapNode
		if n1 != null and not n1.connected_nodes.is_empty():
			target_2 = n1.connected_nodes[0] as MapNode
			break
	if target_2 != null:
		target_2.node_type = MapNode.NodeType.BATTLE
		target_2.terrain_preset = "roof"
		target_2.env_hazard = {"id": "rain", "name": "暴雨"}
		insp.inspect_node(target_2, false, ls._reachable_from_current.has(target_2))
	var steps_got: int = MapHorizonPreviewHelper.compute_steps_ahead(RunData.get_current_map_node(), target_2, 3) if target_2 != null else -1
	var masked_txt: String = insp._env_masked_lbl.text
	var contract_ok: bool = target_2 != null and (not insp.is_detail_unlocked()) and (not insp._env_flow.visible) and (not insp._zombie_grid.visible) and insp._launch_btn.disabled and ("前瞻(+2步)" in masked_txt) and ("屋顶" in masked_txt)
	ls.queue_free()
	await r.get_tree().process_frame
	_ok(r, h2_ok and contract_ok, "R6-P0-3: 前方2步前瞻保留迷雾锁定契约同时在 _env_masked_lbl 透出地形/天气/威胁预警", "h2=%s contract=%s steps=%d txt=%s" % [str(h2_ok), str(contract_ok), steps_got, masked_txt])
