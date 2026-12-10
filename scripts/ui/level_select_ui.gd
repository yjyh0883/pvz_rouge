extends Control
class_name LevelSelectUI

## 路线选择界面
## 读取 RunData 持久化路线图，推进层数并绘制路径连线

const NODE_CARD_SIZE := Vector2(108, 116)

var map_data: Array = []          # 二维数组: MapNode 列表
var node_buttons: Dictionary = {} # MapNode -> Button

@onready var header_panel: Panel = $HeaderPanel
@onready var layer_label: Label = $HeaderPanel/LayerLabel
@onready var back_button: Button = $BackButton
@onready var map_container: Control = $MapContainer
@onready var path_lines_layer: Control = $MapContainer/PathLinesLayer
@onready var nodes_layer: Control = $MapContainer/NodesLayer
@onready var info_panel: Panel = $InfoPanel
@onready var info_label: Label = $InfoPanel/InfoLabel


func _ready() -> void:
	header_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.18, 0.12, 0.06, 0.90), Color(0.65, 0.45, 0.18, 1.0)))
	info_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.12, 0.08, 0.92), Color(0.55, 0.40, 0.18, 1.0)))
	VisualAssets.apply_stone_button_style(back_button)
	VisualAssets.add_hover_pop(back_button, 1.06)
	back_button.pressed.connect(_on_back_pressed)

	_load_and_refresh_map()
	_render_map()


func _load_and_refresh_map() -> void:
	map_data = RunData.ensure_map_initialized()
	var current_node := RunData.get_current_map_node()
	for layer in range(map_data.size()):
		for node in map_data[layer]:
			node.is_available = (
				current_node != null
				and node in current_node.connected_nodes
				and not node.is_visited
			)
	var max_layer := maxi(1, map_data.size() - 1)
	layer_label.text = "进度: 第 %d / %d 层 · 已解锁 %d 种植物" % [
		RunData.get_current_layer(), max_layer, RunData.unlocked_plants.size()
	]


func _is_traversed_edge(a: MapNode, b: MapNode) -> bool:
	for i in range(RunData.path_history.size() - 1):
		if RunData.path_history[i] == a and RunData.path_history[i + 1] == b:
			return true
	return false


func _render_map() -> void:
	"""渲染路线图与节点卡片"""
	for child in path_lines_layer.get_children():
		child.queue_free()
	for child in nodes_layer.get_children():
		child.queue_free()
	node_buttons.clear()
	if map_data.is_empty():
		return

	var total_layers := map_data.size()
	var container_w := map_container.size.x if map_container.size.x > 0 else 1200.0
	var container_h := map_container.size.y if map_container.size.y > 0 else 480.0
	var margin_x := 84.0
	var usable_w := container_w - margin_x * 2.0
	var step_x: float = usable_w / float(maxi(1, total_layers - 1))

	var node_centers: Dictionary = {}
	for layer in range(total_layers):
		var layer_nodes: Array = map_data[layer]
		var count := layer_nodes.size()
		var spacing_y: float = min(142.0, (container_h - 40.0) / float(maxi(1, count)))
		for i in range(count):
			var node: MapNode = layer_nodes[i]
			var cx: float = margin_x + float(layer) * step_x
			var cy: float = container_h * 0.5 + (float(i) - float(count - 1) * 0.5) * spacing_y
			node_centers[node] = Vector2(cx, cy)

	var current_node := RunData.get_current_map_node()
	for layer in range(total_layers - 1):
		for node in map_data[layer]:
			var start_pt: Vector2 = node_centers[node]
			for next_node in node.connected_nodes:
				if not node_centers.has(next_node):
					continue
				var line := Line2D.new()
				line.add_point(start_pt)
				line.add_point(node_centers[next_node])
				if _is_traversed_edge(node, next_node):
					line.default_color = Color(0.35, 0.96, 0.42, 0.95)
					line.width = 4.5
				elif node == current_node and next_node.is_available:
					line.default_color = Color(1.0, 0.88, 0.25, 0.95)
					line.width = 4.0
				else:
					line.default_color = Color(0.85, 0.78, 0.62, 0.26)
					line.width = 2.2
				path_lines_layer.add_child(line)

	for layer in range(total_layers):
		for node in map_data[layer]:
			var btn := _create_node_card(node, node_centers[node], node == current_node)
			nodes_layer.add_child(btn)
			node_buttons[node] = btn


func _create_node_card(node: MapNode, center: Vector2, is_current: bool) -> Button:
	var btn := Button.new()
	btn.size = NODE_CARD_SIZE
	btn.custom_minimum_size = NODE_CARD_SIZE
	btn.position = center - NODE_CARD_SIZE * 0.5
	btn.disabled = not node.is_available
	btn.flat = true
	var empty_sb := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, empty_sb)

	var frame := TextureRect.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.texture = VisualAssets.get_texture(
		"res://assets/ui/map_node_frame_hover.png" if (node.is_available or is_current) else "res://assets/ui/map_node_frame.png"
	)
	btn.add_child(frame)

	var icon := TextureRect.new()
	icon.position = Vector2(22, 12)
	icon.size = Vector2(64, 62)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _get_node_icon(node.node_type)
	btn.add_child(icon)

	var badge := Panel.new()
	badge.position = Vector2(8, 82)
	badge.size = Vector2(92, 26)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = node.get_type_color().darkened(0.25)
	badge_sb.border_color = Color(0.4, 1.0, 0.45, 0.95) if is_current else Color(0.95, 0.9, 0.72, 0.85)
	badge_sb.set_border_width_all(2 if is_current else 1)
	badge_sb.set_corner_radius_all(6)
	badge.add_theme_stylebox_override("panel", badge_sb)
	btn.add_child(badge)

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = node.node_name
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.9))
	badge.add_child(lbl)

	if is_current:
		var cur_lbl := Label.new()
		cur_lbl.position = Vector2(54, 4)
		cur_lbl.size = Vector2(50, 22)
		cur_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cur_lbl.text = "当前"
		cur_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cur_lbl.add_theme_font_size_override("font_size", 13)
		cur_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.45))
		btn.add_child(cur_lbl)
	elif node.is_visited:
		var done_lbl := Label.new()
		done_lbl.position = Vector2(72, 4)
		done_lbl.size = Vector2(30, 24)
		done_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		done_lbl.text = "✓"
		done_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done_lbl.add_theme_font_size_override("font_size", 18)
		done_lbl.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
		btn.add_child(done_lbl)
		btn.modulate = Color(0.84, 0.92, 0.84, 0.92)
	elif node.is_available:
		btn.pivot_offset = NODE_CARD_SIZE * 0.5
		var tw := btn.create_tween().set_loops()
		tw.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.75).set_trans(Tween.TRANS_SINE)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.75).set_trans(Tween.TRANS_SINE)
	else:
		btn.modulate = Color(0.62, 0.62, 0.66, 0.86)

	btn.pressed.connect(_on_node_selected.bind(node))
	btn.mouse_entered.connect(_on_node_hovered.bind(node, frame, is_current, true))
	btn.mouse_exited.connect(_on_node_hovered.bind(node, frame, is_current, false))
	return btn


func _get_node_icon(node_type: int) -> Texture2D:
	match node_type:
		MapNode.NodeType.START:
			return VisualAssets.get_texture("res://assets/effects/sun/frame_00.png")
		MapNode.NodeType.BATTLE:
			return VisualAssets.get_texture("res://assets/zombies/basic/walk/frame_00.png")
		MapNode.NodeType.ELITE:
			return VisualAssets.get_texture("res://assets/zombies/cone/walk/frame_00.png")
		MapNode.NodeType.SHOP:
			return VisualAssets.get_texture("res://assets/ui/icon_shop.png")
		MapNode.NodeType.REST:
			return VisualAssets.get_texture("res://assets/ui/icon_gift.png")
		MapNode.NodeType.BOSS:
			return VisualAssets.get_texture("res://assets/ui/icon_trophy.png")
	return VisualAssets.get_texture("res://assets/effects/sun/frame_00.png")


func _on_node_selected(node: MapNode) -> void:
	"""节点被选择"""
	RunData.select_pending_node(node)
	match node.node_type:
		MapNode.NodeType.START, MapNode.NodeType.BATTLE, MapNode.NodeType.ELITE, MapNode.NodeType.BOSS:
			get_tree().change_scene_to_file("res://scenes/game.tscn")
		MapNode.NodeType.SHOP, MapNode.NodeType.REST:
			get_tree().change_scene_to_file("res://scenes/ui/reward_select.tscn")


func _on_node_hovered(node: MapNode, frame: TextureRect, is_current: bool, entering: bool) -> void:
	info_panel.visible = true
	if entering:
		frame.texture = VisualAssets.get_texture("res://assets/ui/map_node_frame_hover.png")
		info_label.text = _get_node_description(node, is_current)
	else:
		frame.texture = VisualAssets.get_texture(
			"res://assets/ui/map_node_frame_hover.png" if (node.is_available or is_current) else "res://assets/ui/map_node_frame.png"
		)
		info_label.text = "悬停节点查看详情，点击高亮发光的路线节点出发冒险！"


func _get_node_description(node: MapNode, is_current: bool) -> String:
	var status := "【当前位置】" if is_current else ("【可前往】" if node.is_available else ("【已通过】" if node.is_visited else "【待解锁】"))
	match node.node_type:
		MapNode.NodeType.START:
			return "%s 起点营地：整理好你的向日葵与豌豆射手，向僵尸发起反击！" % status
		MapNode.NodeType.BATTLE:
			return "%s 普通战斗：抵御僵尸波次进攻，胜利后可三选一强化植物。" % status
		MapNode.NodeType.ELITE:
			return "%s 精英战斗：高强度僵尸来袭，有更高概率掉落稀有强化！" % status
		MapNode.NodeType.SHOP:
			return "%s 戴夫商店：挑选强力道具、阳光补给或战场支援物资。" % status
		MapNode.NodeType.REST:
			return "%s 花园休整：免费恢复状态、储备阳光或获得临时攻防强化。" % status
		MapNode.NodeType.BOSS:
			return "%s BOSS 决战：迎战终极尸潮，胜利后获得【永久】史诗强化并通关！" % status
	return "%s %s" % [status, node.node_name]


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
