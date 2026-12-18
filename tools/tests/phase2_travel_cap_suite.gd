extends RefCounted
class_name Phase2TravelCapSuite

## Phase 2 Batch C 独立回归套件：旅行无尽 18 轮纯数值封顶、Boss 独立补偿拆解、摘要展示与契约战斗时钟


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func run(r: Node) -> void:
	print("\n---------- W. Phase 2 Batch C 旅行无尽 18 轮封顶 ----------")
	var old_tel: bool = RunTelemetryService.enabled
	RunTelemetryService.enabled = false
	_test_profile_caps(r)
	await _test_director_and_spawner(r)
	_test_iron_will_battle_clock(r)
	_test_travel_save_roundtrip(r)
	RunTelemetryService.enabled = old_tel
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame


static func _test_profile_caps(r: Node) -> void:
	var p1 := TravelDifficultyService.get_round_profile(1, "normal")
	var p6 := TravelDifficultyService.get_round_profile(6, "normal")
	var p18 := TravelDifficultyService.get_round_profile(18, "normal")
	var p19 := TravelDifficultyService.get_round_profile(19, "normal")
	var p24 := TravelDifficultyService.get_round_profile(24, "normal")
	var p36 := TravelDifficultyService.get_round_profile(36, "normal")
	var p100 := TravelDifficultyService.get_round_profile(100, "normal")
	var snap_ok := is_equal_approx(float(p1["base_hp_mult"]), 6.80) and is_equal_approx(float(p6["base_hp_mult"]), 9.30) and is_equal_approx(float(p18["base_hp_mult"]), 17.46)
	snap_ok = snap_ok and not bool(p18["capped"]) and bool(p19["capped"])
	for px in [p19, p24, p36, p100]:
		var d := px as Dictionary
		snap_ok = snap_ok and is_equal_approx(float(d["base_hp_mult"]), 17.46)
		snap_ok = snap_ok and is_equal_approx(float(d["boss_hp_mult"]), 19.0)
	snap_ok = snap_ok and is_equal_approx(float(p100["normal_comp"]), 2.2) and is_equal_approx(float(p100["boss_body_comp"]), 1.4)
	snap_ok = snap_ok and is_equal_approx(float(p100["hp_mult"]), 17.46 * 2.2) and is_equal_approx(float(p100["boss_base_hp_mult"]), 17.46 * 1.4)

	var n18 := TravelDifficultyService.get_round_profile(18, "nightmare")
	var n100 := TravelDifficultyService.get_round_profile(100, "nightmare")
	var c100 := TravelDifficultyService.get_round_profile(100, "normal", ["elite_doctrine"])
	var nm_ok := float(n18["budget_comp"]) > 1.0 and is_equal_approx(float(n18["normal_comp"]), float(n18["budget_comp"])) and not bool(n18["capped"])
	nm_ok = nm_ok and is_equal_approx(float(n100["base_hp_mult"]), 17.46 * 1.42) and is_equal_approx(float(n100["normal_comp"]), 2.2) and is_equal_approx(float(n100["boss_body_comp"]), 1.4)
	nm_ok = nm_ok and is_equal_approx(float(c100["contract_hp_mult"]), 1.45) and is_equal_approx(float(c100["hp_mult"]), 17.46 * 2.2 * 1.45) and is_equal_approx(float(c100["boss_base_hp_mult"]), 17.46 * 1.4 * 1.45)
	_ok(r, snap_ok and nm_ok, "Batch C1: R1-18 曲线保持、R19+ 基础/Boss独立倍率与普补2.2/首领补1.4封顶准确")

	var m18 := TravelDifficultyService.resolve_comp_mults(18, 1.5, 1.8)
	var m19 := TravelDifficultyService.resolve_comp_mults(19, 1.5, 1.8)
	var m100 := TravelDifficultyService.resolve_comp_mults(100, 5.2, 2.5)
	var merge_ok := is_equal_approx(float(m18["normal"]), 2.7) and is_equal_approx(float(m18["boss_body"]), 2.7)
	merge_ok = merge_ok and is_equal_approx(float(m19["normal"]), 1.8) and is_equal_approx(float(m19["boss_body"]), 1.4)
	merge_ok = merge_ok and is_equal_approx(float(m100["normal"]), 2.2) and is_equal_approx(float(m100["boss_body"]), 1.4)
	_ok(r, merge_ok, "Batch C1: R19+ resolve_comp_mults 合并为 max 并分别封顶 2.2 / 1.4")


static func _test_director_and_spawner(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 93001)
	var st := {"active": true, "round": 18, "scene_id": "sun_frontyard"}
	var dir_ok := true
	for r_num: int in [18, 24, 36, 100]:
		st["round"] = r_num
		TravelRunService.set_state(rd, st)
		var nd := TravelRoundDirector.build_round_node(rd, dr)
		if r_num >= 19:
			if float(nd.wave_mod.get("travel_normal_comp", 9.0)) > 2.2001 or float(nd.wave_mod.get("travel_boss_body_comp", 9.0)) > 1.4001:
				dir_ok = false
			if not ("R18封顶" in nd.wave_summary):
				dir_ok = false
		if r_num == 36:
			if nd.node_type != MapNode.NodeType.BOSS or not ("首领补" in nd.wave_summary) or not ("独立" in nd.wave_summary):
				dir_ok = false
	_ok(r, dir_ok, "Batch C1/C3: TravelRoundDirector 封顶合成与拆分摘要渲染准确")

	st["round"] = 100
	TravelRunService.set_state(rd, st)
	var nd100 := TravelRoundDirector.build_round_node(rd, dr)
	var th := dr.call("get_theme", "day_frontyard") as ThemeData
	var host := Node2D.new()
	r.add_child(host)
	var sp := ZombieSpawner.new()
	host.add_child(sp)
	sp.start_node_wave(121, th, nd100.wave_mod, [{"id": "basic", "golden": false}], 0.0, 1.25, 1)
	sp.is_spawning = false; sp.wave_active = false; sp.spawn_queue.clear()
	sp._spawn_from_entry({"id": "basic", "golden": false, "boss": false})
	sp._spawn_from_entry({"id": "bucket", "golden": true, "boss": true})
	var norm_z: ZombieBase = null
	var boss_z: ZombieBase = null
	for ch in host.get_children():
		if ch is ZombieBase:
			var zb := ch as ZombieBase
			if zb.is_boss:
				boss_z = zb
			else:
				norm_z = zb
	var exp_norm := float(nd100.wave_mod["travel_hp_mult"]) * 1.25
	var exp_boss := float(nd100.wave_mod["travel_boss_base_hp_mult"]) * float(nd100.wave_mod["travel_boss_hp_mult"])
	var sp_ok := norm_z != null and boss_z != null and is_equal_approx(norm_z.custom_hp_mult, exp_norm) and is_equal_approx(boss_z.custom_hp_mult, exp_boss)

	var legacy_wm := {"id": "boss", "travel_mode": true, "travel_hp_mult": 25.0, "travel_boss_hp_mult": 19.0}
	sp.start_node_wave(121, th, legacy_wm, [{"id": "bucket", "golden": true, "boss": true}], 0.0, 1.25, 1)
	sp.is_spawning = false; sp.wave_active = false; sp.spawn_queue.clear()
	sp._spawn_from_entry({"id": "bucket", "golden": true, "boss": true})
	var leg_boss: ZombieBase = null
	for ch in host.get_children():
		if ch is ZombieBase and ch != norm_z and ch != boss_z:
			leg_boss = ch as ZombieBase
	sp_ok = sp_ok and leg_boss != null and is_equal_approx(leg_boss.custom_hp_mult, 25.0 * 19.0)
	_ok(r, sp_ok, "Batch C1: ZombieSpawner 旅行首领隔离普通 2.2x 补偿且兼容旧字段回退")
	host.queue_free()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func _test_iron_will_battle_clock(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 93002)
	RunModifierHelper.set_mod(rd, "travel_contracts", ["iron_will"])
	var dummy := Node.new()
	BattleClock.reset()
	TravelEnemyContracts.on_armor_broken(dummy)
	var t0 := is_equal_approx(TravelEnemyContracts.modify_damage_mult(dummy), 0.60)
	BattleClock.advance_ms(2499)
	var t1 := is_equal_approx(TravelEnemyContracts.modify_damage_mult(dummy), 0.60)
	BattleClock.advance_ms(1)
	var t2 := is_equal_approx(TravelEnemyContracts.modify_damage_mult(dummy), 1.0)
	dummy.free()
	_ok(r, t0 and t1 and t2, "Batch C3: iron_will 减伤改用 BattleClock 2500ms 判定无漂移")


static func _test_travel_save_roundtrip(r: Node) -> void:
	var save_path := ProjectSettings.globalize_path(TravelSaveService.SAVE_FILE)
	var had_backup := FileAccess.file_exists(TravelSaveService.SAVE_FILE)
	var backup_bytes := FileAccess.get_file_as_bytes(TravelSaveService.SAVE_FILE) if had_backup else PackedByteArray()
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 93003)
	TravelRunService.set_state(rd, {"active": true, "round": 24, "scene_id": "frost_tundra", "max_cleared_round": 23})
	RunModifierHelper.set_mod(rd, "travel_contracts", ["elite_doctrine", "iron_will"])
	var saved := TravelSaveService.save_travel(rd)
	var sum := TravelSaveService.get_saved_summary()
	rd.call("reset_run")
	var loaded := TravelSaveService.load_into_run_data(rd)
	var st_out := TravelRunService.get_state(rd)
	var contracts_out := TravelEnemyContracts.get_active(rd)
	var ok := saved and loaded and int(sum.get("round", 0)) == 24 and int(st_out.get("round", 0)) == 24 and ("elite_doctrine" in contracts_out) and ("iron_will" in contracts_out)
	if had_backup:
		var bf := FileAccess.open(save_path, FileAccess.WRITE)
		if bf != null:
			bf.store_buffer(backup_bytes)
			bf.close()
	else:
		TravelSaveService.clear_save()
	_ok(r, ok, "Batch C4: 旅行存档 R24 与契约往返保持兼容 (version=1)")
