extends Node

## 地图/商店界面渲染截图（人工核对高亮与卡槽观感）
## 需要真实渲染上下文（非 --headless）：窗口移到屏幕外，截完自动退出
## 用法：godot --path . --position 4000,-4000 --resolution 1280x720 res://tools/tests/map_shot.tscn

const MAP_PATH := "res://scenes/level_select.tscn"
const SHOP_PATH := "res://scenes/ui/shop_ui.tscn"
const ADVANCE_STEPS := 3


func _ready() -> void:
	var probe := Probe.new()
	probe.name = "ShotProbe"
	get_tree().root.add_child.call_deferred(probe)


class Probe extends Node:
	var step := 0
	var frames := 0

	func _ready() -> void:
		DisplayServer.window_set_position(Vector2i(4000, -4000))
		DisplayServer.window_set_size(Vector2i(1280, 720))
		RunData.start_brotato_run("gardener", "day_frontyard", "normal")
		RunData.add_plant_card("imitater", 2, false)
		var layers := RunData.ensure_map_initialized()
		# 模拟已走 3 层：让已走路线与当前节点同时出现，验证对比度
		for _i in range(ADVANCE_STEPS):
			var cur: MapNode = RunData.get_current_map_node()
			if cur == null or cur.connected_nodes.is_empty():
				break
			var nxt: MapNode = cur.connected_nodes[0]
			RunData.select_pending_node(nxt)
			RunData.complete_pending_node()
		print("模拟层数=", RunData.get_current_layer(), " 路径长度=", RunData.path_history.size(), " 总层=", layers.size())
		get_tree().change_scene_to_file(MAP_PATH)

	func _process(_d: float) -> void:
		frames += 1
		if step == 0 and frames == 45:
			_save("user://shot_map.png")
			step = 1
			frames = 0
			get_tree().change_scene_to_file(SHOP_PATH)
		elif step == 1 and frames == 45:
			_save("user://shot_shop.png")
			step = 2
			get_tree().quit(0)

	func _save(path: String) -> void:
		var img := get_viewport().get_texture().get_image()
		var err := img.save_png(path)
		print("截图 ", ProjectSettings.globalize_path(path), " err=", err)