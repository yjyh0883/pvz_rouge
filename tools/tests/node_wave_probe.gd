extends Node

## 单关多小波探针：验证一个节点会按 sub_waves 连续投放多批，且只有最后一批清场才结算
## 用法：godot --headless --path . --fixed-fps 60 res://tools/tests/node_wave_probe.tscn
## 探针本体挂到 root 下，切场景不会跟着被释放；全程每 10 帧清一次场

const TICK := 10


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "WaveProbe"
	get_tree().root.add_child.call_deferred(probe)


class Probe extends Node:
	var gm: Node = null
	var expected := 1
	var entries_total := 0
	var frames := 0
	var elapsed := 0.0
	var feeds := 0
	var pass_count := 0
	var fail_count := 0

	func _ready() -> void:
		EventBus.wave_started.connect(func(_i: int) -> void: feeds += 1)
		RunData.start_brotato_run("gardener", "day_frontyard", "normal")
		var layers := RunData.ensure_map_initialized()
		var node: MapNode = null
		for layer in layers:
			for n in layer:
				var mn: MapNode = n
				if mn.is_combat_node() and mn.sub_waves >= 3 and mn.spawn_entries.size() >= 4:
					node = mn
					break
			if node != null:
				break
		if node == null:
			_check(false, "找到多小波战斗节点", "未找到")
			_finish()
			return
		RunData.select_pending_node(node)
		expected = node.sub_waves
		# 固定成小清单，避免随机节点把探针拖成几分钟长跑
		node.spawn_entries.clear()
		for _i in range(6):
			node.spawn_entries.append({"id": "basic", "golden": false})
		node.spawn_entries.append({"id": "flag", "golden": false, "wave_lead": true})
		entries_total = node.spawn_entries.size()
		print("节点: %s  sub_waves=%d  entries=%d" % [node.node_name, node.sub_waves, node.spawn_entries.size()])
		get_tree().change_scene_to_file.call_deferred("res://scenes/game.tscn")
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		gm = get_tree().current_scene
		if gm == null or not gm.has_method("_node_wave_count"):
			_check(false, "战斗场景加载", "current_scene 异常")
			_finish()
			return
		var director: NodeWaveDirector = gm.get("wave_director")
		_check(director != null, "编排器已挂载")
		if director == null:
			_finish()
			return
		print("批次切分: ", _summ(director.batches))
		_check(director.batches.size() == expected, "批次数=sub_waves(%d)" % expected, "实际 %d" % director.batches.size())
		var total := 0
		for b in director.batches:
			total += (b as Array).size()
		_check(total == entries_total, "切批不丢条目", "%d vs %d" % [total, entries_total])
		var hud: Node = gm.get("hud")
		_check(int(hud.get("total_waves_count")) == expected, "HUD 波数=sub_waves", str(hud.get("total_waves_count")))
		_check(feeds == 1, "开局只投放第 1 波", "feeds=%d" % feeds)
		get_tree().create_timer(0.05).timeout.connect(func() -> void: set_process(true))
		set_process(false)

	func _process(_d: float) -> void:
		if _scene_is_shop():
			_check(feeds == expected, "全程共投放 %d 波" % expected, "实际 %d" % feeds)
			_check(true, "最后一波清场后进入结算")
			_finish()
			return
		if gm == null or not is_instance_valid(gm):
			return
		frames += 1
		if frames % TICK != 0:
			return
		elapsed += float(TICK) / 60.0
		_kill_all()
		if elapsed > 150.0:
			var director: NodeWaveDirector = gm.get("wave_director")
			_check(false, "150 秒内完成全部小波", "elapsed=%.1f feeds=%d sub_index=%d" % [elapsed, feeds, director.sub_index if director else -1])
			_finish()

	func _kill_all() -> void:
		for child in gm.get_children():
			if child is ZombieBase and child.is_active:
				child.die()

	func _alive() -> int:
		var n := 0
		for child in gm.get_children():
			if child is ZombieBase and child.is_active:
				n += 1
		return n

	func _scene_is_shop() -> bool:
		var cs := get_tree().current_scene
		return cs != null and cs.scene_file_path.ends_with("shop_ui.tscn")

	func _summ(batches: Array) -> String:
		var parts: Array[String] = []
		for b in batches:
			parts.append(str((b as Array).size()))
		return "批量[" + ",".join(parts) + "]"

	func _check(ok: bool, name: String, detail: String = "") -> void:
		if ok:
			pass_count += 1
			print("  [PASS] ", name)
		else:
			fail_count += 1
			print("  [FAIL] ", name, ("  " + detail) if detail != "" else "")

	func _finish() -> void:
		print("多小波探针：通过 %d / 失败 %d" % [pass_count, fail_count])
		get_tree().quit(0 if fail_count == 0 else 1)