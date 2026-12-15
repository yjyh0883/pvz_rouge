extends Node

## 模仿者目标解析探针（无头）
## 用法：godot --headless --path . res://tools/tests/imitater_probe.tscn

func _ready() -> void:
	await get_tree().process_frame
	print("=== 用例 1：模仿者在中段 ===")
	var deck: Array = [
		{"plant_id": "peashooter", "star": 1, "exp": 0, "mimic_id": ""},
		{"plant_id": "sunflower", "star": 1, "exp": 0, "mimic_id": ""},
		{"plant_id": "imitater", "star": 1, "exp": 0, "mimic_id": ""},
		{"plant_id": "wallnut", "star": 1, "exp": 0, "mimic_id": ""},
	]
	print("初始目标: ", PlantGrowthService.get_imitater_target_id(deck, 2))
	for i in range(4):
		var nxt := PlantGrowthService.cycle_imitater_target(deck, 2)
		print("第 %d 次换目标 -> %s（当前解析=%s）" % [i + 1, nxt, PlantGrowthService.get_imitater_target_id(deck, 2)])
	var eff := PlantGrowthService.resolve_slot_effective(deck, 2)
	print("生效卡: ", eff.get("plant_id", "?"), " 阶=", eff.get("star", 0))

	print("")
	print("=== 用例 2：模仿者在首格 ===")
	var deck2: Array = [
		{"plant_id": "imitater", "star": 1, "exp": 0, "mimic_id": ""},
		{"plant_id": "peashooter", "star": 1, "exp": 0, "mimic_id": ""},
		{"plant_id": "cherry_bomb", "star": 1, "exp": 0, "mimic_id": ""},
	]
	print("初始目标: ", PlantGrowthService.get_imitater_target_id(deck2, 0))
	for i in range(3):
		var n2 := PlantGrowthService.cycle_imitater_target(deck2, 0)
		print("第 %d 次换目标 -> %s（当前解析=%s）" % [i + 1, n2, PlantGrowthService.get_imitater_target_id(deck2, 0)])

	print("")
	print("=== 用例 3：模仿者目标被移除后是否回落 ===")
	var deck3: Array = [
		{"plant_id": "peashooter", "star": 1, "exp": 0, "mimic_id": ""},
		{"plant_id": "imitater", "star": 1, "exp": 0, "mimic_id": ""},
		{"plant_id": "wallnut", "star": 1, "exp": 0, "mimic_id": ""},
	]
	PlantGrowthService.cycle_imitater_target(deck3, 1)
	print("换目标后: ", PlantGrowthService.get_imitater_target_id(deck3, 1))
	deck3.remove_at(2)
	PlantGrowthService.sanitize_imitater_targets(deck3)
	print("移除目标后: ", PlantGrowthService.get_imitater_target_id(deck3, 1))

	get_tree().quit(0)