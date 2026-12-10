extends Node

## 波次结束判定复现（无头）
## 验证两种清场方式是否都能触发 all_zombies_defeated：
##   A. 全部被击杀（对照，应通过）
##   B. 最后一只走进屋子（漏怪，用户实际遇到的情况）
## 用法：godot --headless --path . res://tools/tests/wave_clear_repro.tscn

var cleared := 0
var died := 0
var leaked := 0
var spawned := 0
var failures: Array[String] = []


func _ready() -> void:
	EventBus.all_zombies_defeated.connect(func() -> void: cleared += 1)
	EventBus.zombie_died.connect(func(_z: Node) -> void: died += 1)
	EventBus.zombie_reached_house.connect(func(_z: Node) -> void: leaked += 1)
	EventBus.zombie_spawned.connect(func(_z: Node) -> void: spawned += 1)
	await get_tree().process_frame
	await _run_all()
	_report()
	get_tree().quit(0 if failures.is_empty() else 1)


func _reset_counts() -> void:
	cleared = 0
	died = 0
	leaked = 0
	spawned = 0


func _run_all() -> void:
	await _case_a_all_killed()
	await _case_b_last_one_leaks()


## 造一个只有 GridManager + ZombieSpawner 的最小场景，并吐出一整波
func _make_arena() -> Dictionary:
	var root := Node2D.new()
	root.name = "Arena"
	var grid := GridManager.new()
	grid.name = "GridManager"
	root.add_child(grid)
	var spawner := ZombieSpawner.new()
	spawner.name = "ZombieSpawner"
	root.add_child(spawner)
	add_child(root)
	await get_tree().process_frame
	return {"root": root, "spawner": spawner}


func _wait_queue_drained(spawner: ZombieSpawner) -> void:
	var guard := 0
	while spawner.is_spawning and guard < 3000:
		await get_tree().process_frame
		guard += 1


func _collect_zombies(root: Node) -> Array[ZombieBase]:
	var list: Array[ZombieBase] = []
	for child in root.get_children():
		if child is ZombieBase and (child as ZombieBase).is_active:
			list.append(child as ZombieBase)
	return list


func _case_a_all_killed() -> void:
	_reset_counts()
	var arena := await _make_arena()
	var spawner: ZombieSpawner = arena["spawner"]
	var root: Node = arena["root"]

	spawner.start_brotato_wave(1, DataRegistry.get_theme("day_frontyard"), {})
	await _wait_queue_drained(spawner)
	await get_tree().process_frame

	var zombies := _collect_zombies(root)
	print("[A] 第 1 波生成 %d 只僵尸，spawned=%d" % [zombies.size(), spawned])
	for z in zombies:
		z.take_damage(99999.0)
	for _i in 60:
		await get_tree().process_frame

	print("[A] 全部击杀 -> died=%d leaked=%d cleared=%d" % [died, leaked, cleared])
	if zombies.is_empty() or cleared != 1:
		failures.append("A 全部击杀未触发波次结束（cleared=%d）" % cleared)

	root.queue_free()
	await get_tree().process_frame


func _case_b_last_one_leaks() -> void:
	_reset_counts()
	var arena := await _make_arena()
	var spawner: ZombieSpawner = arena["spawner"]
	var root: Node = arena["root"]

	spawner.start_brotato_wave(1, DataRegistry.get_theme("day_frontyard"), {})
	await _wait_queue_drained(spawner)
	await get_tree().process_frame

	var zombies := _collect_zombies(root)
	print("[B] 第 1 波生成 %d 只僵尸" % zombies.size())
	if zombies.size() < 2:
		failures.append("B 用例僵尸不足（%d 只），无法区分击杀与漏怪" % zombies.size())
		root.queue_free()
		return

	# 除最后一只外全部击杀
	for i in range(zombies.size() - 1):
		zombies[i].take_damage(99999.0)
	for _i in 30:
		await get_tree().process_frame

	# 让最后一只走进屋子
	var last := zombies[zombies.size() - 1]
	last.position.x = 41.0
	for _i in 60:
		await get_tree().process_frame

	print("[B] 击杀+漏怪 -> died=%d leaked=%d cleared=%d" % [died, leaked, cleared])
	if leaked != 1:
		failures.append("B 漏怪事件未触发（leaked=%d）" % leaked)
	if cleared != 1:
		failures.append("B 最后一只漏怪后未触发波次结束（cleared=%d）—— 关卡会卡在波次内" % cleared)

	root.queue_free()
	await get_tree().process_frame


func _report() -> void:
	print("")
	print("========== 结果 ==========")
	if failures.is_empty():
		print("PASS：两种清场方式都能结束波次")
	else:
		for f in failures:
			print("FAIL：" + f)
	print("==========================")
