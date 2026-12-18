extends RefCounted

## W4 本地日志回归。写入独立测试目录，恢复主线/旅行存档由总运行器负责。
static func run(r: Node) -> void:
	print("\n---------- U. 本地 JSONL 遥测 ----------")
	var rd: Node = r.get_node("/root/RunData")
	var old_dir: String = RunTelemetryService.directory
	var old_enabled: bool = RunTelemetryService.enabled
	var test_dir: String = "user://telemetry_test_%d" % Time.get_ticks_usec()
	RunTelemetryService.directory = test_dir
	RunTelemetryService.enabled = true
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 60424)
	var rng_before: Dictionary = (rd.get("rng_counters") as Dictionary).duplicate(true)
	var choices: Array[Dictionary] = [{"kind": "plant", "plant_id": "snow_pea", "price": 38, "icon": r}]
	RunTelemetryService.present(rd, "shop", choices)
	var state: Dictionary = rd.get("telemetry_state") as Dictionary
	var path: String = test_dir.path_join(str(state["run_id"]) + ".jsonl")
	rd.call("spend_gold", 38)
	RunTelemetryService.choose(rd, "shop", "pick", choices[0])
	RunTelemetryService.choose(rd, "shop", "pick", choices[0])
	RunTelemetryService.choose(rd, "shop", "leave")
	var chip: Dictionary = {"stat": "damage_pct", "val": 0.10, "title": "强力肥料"}
	rd.set("pending_level_ups", 1)
	RunTelemetryService.present(rd, "chip", [chip])
	LevelUpChipHelper.apply_picked_chip(rd, chip)
	var rows: Array[Dictionary] = _rows(path)
	r.call("_ok", rows.size() == 6, "遥测：逐行追加且同屏重复拿取去重")
	r.call("_ok", rows[0]["event"] == "run_start" and int(rows[0]["data"]["seed"]) == 60424, "遥测：首行含种子与大脑元信息")
	r.call("_ok", not rows[1]["data"]["options"][0].has("icon") and int(rows[2]["data"]["index"]) == 0, "遥测：候选只存值并关联展示编号")
	r.call("_ok", rows[2]["data"]["screen_id"] == rows[1]["seq"] and int(rows[2]["context"]["gold"]) == int(rd.get("gold")), "遥测：购买关联原屏并记录成交余额")
	r.call("_ok", rows[5]["data"]["channel"] == "chip" and int(rd.get("pending_level_ups")) == 0, "遥测：芯片应用入口记录拿取")
	r.call("_ok", rng_before == rd.get("rng_counters") and int(rd.get("run_seed")) == 60424, "遥测：不改变玩法随机序列")

	RunTelemetryService.present(rd, "shop", choices)
	var available_before: int = _rows(path).size()
	RunTelemetryService.mark_shop_available(rd)
	RunTelemetryService.mark_shop_available(rd)
	r.call("_ok", _rows(path).size() == available_before + 1 and _rows(path).back()["event"] == "shop_available", "遥测：商店可操作曝光单独记录且去重")
	BattleMetricsService.begin_battle(rd, null, {"id": "calm"}, 3)
	BattleMetricsService.tick(2.0)
	BattleMetricsService.finish_battle(false, 0, 0)
	var count_before: int = _rows(path).size()
	BattleMetricsService.finish_battle(false, 0, 0)
	r.call("_ok", _rows(path).size() == count_before, "遥测：重复战斗结算不重复写入")
	var last: Dictionary = _rows(path).back()
	r.call("_ok", last["event"] == "battle_end" and is_equal_approx(float(last["data"]["duration_game_sec"]), 2.0), "遥测：战斗摘要真实落盘")

	rd.call("ensure_map_initialized")
	r.call("_ok", RunSaveService.save_run(rd, "res://scenes/level_select.tscn"), "遥测：随主线存档保存")
	var saved_id: String = str((rd.get("telemetry_state") as Dictionary)["run_id"])
	RunTelemetryService.record(rd, "after_checkpoint")
	var seq_before: int = int(_rows(path).back()["seq"])
	rd.call("reset_run")
	RunSaveService.load_into_run_data(rd)
	r.call("_ok", str((rd.get("telemetry_state") as Dictionary)["run_id"]) == saved_id, "遥测：读档沿用同一日志文件")
	r.call("_ok", int(_rows(path).back()["seq"]) > seq_before, "遥测：旧检查点恢复后序号持续递增")
	rd.set("current_wave", 18)
	RunTelemetryService.finish(rd, false)
	var size_end: int = _rows(path).size()
	RunTelemetryService.finish(rd, false)
	RunTelemetryService.record(rd, "should_not_write")
	r.call("_ok", _rows(path).size() == size_end and int(_rows(path).back()["data"]["death_floor"]) == 18, "遥测：死前层数准确且结束幂等")

	rd.call("reset_run")
	RunTelemetryService.resume(rd, {})
	var legacy_id: String = str((rd.get("telemetry_state") as Dictionary)["run_id"])
	r.call("_ok", legacy_id != saved_id, "遥测：无遥测字段的旧档新建独立会话")
	rd.call("reset_run")
	RunTelemetryService.resume(rd, {"run_id": "../bad", "seq": 99})
	r.call("_ok", str((rd.get("telemetry_state") as Dictionary)["run_id"]) != "../bad", "遥测：拒绝存档路径穿越")
	TravelRunService.set_state(rd, {"active": true, "round": 4})
	RunTelemetryService.record(rd, "travel_test")
	var travel_id: String = str((rd.get("telemetry_state") as Dictionary)["run_id"])
	r.call("_ok", TravelSaveService.save_travel(rd), "遥测：旅行存档保存日志身份")
	rd.call("reset_run")
	var loaded: bool = TravelSaveService.load_into_run_data(rd)
	r.call("_ok", loaded and str((rd.get("telemetry_state") as Dictionary)["run_id"]) == travel_id, "遥测：旅行读档沿用会话")
	var travel_rows: Array[Dictionary] = _rows(test_dir.path_join(travel_id + ".jsonl"))
	r.call("_ok", travel_rows.back()["context"]["mode"] == "travel" and int(travel_rows.back()["context"]["travel_round"]) == 4, "遥测：主线与旅行统计隔离")
	var menu: Control = Control.new()
	RunTelemetryMenuHelper.add_log_button(menu)
	r.call("_ok", menu.has_node("OpenTelemetryButton"), "遥测：主菜单提供日志目录入口")
	menu.free()
	RunTelemetryService.enabled = false
	var disabled_size: int = _rows(path).size()
	RunTelemetryService.record(rd, "disabled")
	r.call("_ok", _rows(path).size() == disabled_size, "遥测：测试与抽样可关闭日志")
	RunTelemetryService.directory = old_dir
	RunTelemetryService.enabled = old_enabled
	rd.call("reset_run")
	BattleMetricsService.reset_run_history()
	for entry: String in DirAccess.get_files_at(test_dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_dir.path_join(entry)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_dir))


static func _rows(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return out
	while not file.eof_reached():
		var line: String = file.get_line()
		if line.is_empty():
			continue
		var row: Variant = JSON.parse_string(line)
		if row is Dictionary:
			out.append(row)
	return out
