extends Node

## 波次流程端到端验证（无头，不弹窗）
## 用真实的 scenes/game.tscn 跑第 1 波：测量首只僵尸出场时间、全程清场后是否推进到商店
## 用法：godot --headless --path . --fixed-fps 60 res://tools/tests/wave_flow_harness.tscn
##
## 注意：GameManager 清场后会 change_scene，当前场景节点会被释放，
## 所以观测逻辑放在常驻 root 子节点里，不能写在场景根脚本上。

const MAX_FRAMES := 60 * 60


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "WaveFlowProbe"
	get_tree().root.add_child.call_deferred(probe)
	probe.start.call_deferred()


class Probe extends Node:
	var frames := 0
	var first_spawn_sec := -1.0
	var cleared_sec := -1.0
	var spawned := 0
	var killed := 0
	var leaked := 0
	var kills_enabled := false
	var finished := false

	func start() -> void:
		EventBus.zombie_spawned.connect(_on_spawned)
		EventBus.zombie_died.connect(func(_z: Node) -> void: killed += 1)
		EventBus.zombie_reached_house.connect(func(_z: Node) -> void: leaked += 1)
		EventBus.all_zombies_defeated.connect(_on_cleared)

		RunData.start_brotato_run("gardener", "day_frontyard")
		RunData.current_wave = 1
		RunData.next_wave_mod = {}

		print("[H] 切换到 game.tscn，主题=", RunData.selected_theme_id, " 波次=", RunData.current_wave)
		get_tree().change_scene_to_file("res://scenes/game.tscn")

	func _secs() -> float:
		return float(frames) / 60.0

	func _on_spawned(_z: Node) -> void:
		spawned += 1
		if first_spawn_sec < 0.0:
			first_spawn_sec = _secs()
			print("[H] 首只僵尸出场 @ %.2f 秒（spawned=%d）" % [first_spawn_sec, spawned])
			await get_tree().create_timer(2.0).timeout
			if is_inside_tree():
				kills_enabled = true

	func _on_cleared() -> void:
		if cleared_sec > 0.0:
			return
		cleared_sec = _secs()
		print("[H] all_zombies_defeated @ %.2f 秒（spawned=%d killed=%d leaked=%d）" % [cleared_sec, spawned, killed, leaked])

	func _process(_delta: float) -> void:
		frames += 1
		if kills_enabled and get_tree().current_scene != null:
			for node in get_tree().get_nodes_in_group("zombies"):
				if node is ZombieBase and (node as ZombieBase).is_active:
					(node as ZombieBase).take_damage(99999.0)

		if cleared_sec > 0.0 and not finished and _secs() > cleared_sec + 2.0:
			_finish()
			return
		if frames > MAX_FRAMES:
			_finish()

	func _finish() -> void:
		if finished:
			return
		finished = true
		print("")
		print("========== 结果 ==========")
		var ok := true
		if first_spawn_sec < 0.0:
			print("FAIL：首只僵尸始终未出场")
			ok = false
		elif first_spawn_sec < 6.0:
			print("FAIL：首只僵尸 @ %.2f 秒，准备时间不足 6 秒" % first_spawn_sec)
			ok = false
		else:
			print("PASS：首只僵尸 @ %.2f 秒（有布阵时间）" % first_spawn_sec)

		if cleared_sec < 0.0:
			print("FAIL：清场后未触发波次结束，关卡会卡死")
			ok = false
		else:
			print("PASS：清场触发波次结束 @ %.2f 秒" % cleared_sec)

		var cur := get_tree().current_scene
		var advanced := cur != null and cur.scene_file_path.contains("shop_ui")
		print("PASS：已推进到波间商店" if advanced else "FAIL：未推进到商店，当前场景=%s" % (cur.scene_file_path if cur else "null"))
		print("==========================")
		get_tree().quit(0 if ok and advanced else 1)
