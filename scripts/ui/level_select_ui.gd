extends Control
class_name LevelSelectUI

## 路线选择界面
## 显示肉鸽地图，让玩家选择下一个节点

var map_data: Array = []          # 二维数组: MapNode 列表
var current_layer: int = 0
var available_nodes: Array = []   # 当前可选的节点
var node_buttons: Dictionary = {} # MapNode -> Button

@onready var map_container: Control = $MapContainer
@onready var layer_label: Label = $LayerLabel
@onready var info_panel: Panel = $InfoPanel


func _ready() -> void:
	_generate_map()
	_render_map()


func _generate_map() -> void:
	"""生成路线图"""
	var num_layers := 5 + RunData.difficulty_level
	map_data = MapNode.generate_map(num_layers, RunData.difficulty_level)
	# 标记起点为已访问
	map_data[0][0].is_visited = true
	# 标记第二层节点为可用
	_show_available_nodes(1)


func _render_map() -> void:
	"""渲染路线图"""
	# 清除已有节点
	for child in map_container.get_children():
		child.queue_free()
	node_buttons.clear()

	var button_scene: PackedScene = load("res://scenes/ui/map_node_button.tscn")
	if button_scene == null:
		# 创建简单的按钮节点
		_create_simple_map_buttons()
		return

	for layer in range(map_data.size()):
		for node in map_data[layer]:
			var btn := button_scene.instantiate() as Button
			btn.position = node.position + Vector2(200, 350)
			btn.text = node.node_name
			btn.modulate = node.get_type_color()
			btn.disabled = not node.is_available
			btn.pressed.connect(_on_node_selected.bind(node))
			map_container.add_child(btn)
			node_buttons[node] = btn


func _create_simple_map_buttons() -> void:
	"""创建简单的地图按钮（不依赖外部场景）"""
	for layer in range(map_data.size()):
		for node in map_data[layer]:
			var btn := Button.new()
			btn.position = node.position + Vector2(200, 350)
			btn.text = node.node_name
			btn.custom_minimum_size = Vector2(120, 50)
			btn.add_theme_color_override("font_color", Color.WHITE)
			var style := StyleBoxFlat.new()
			style.bg_color = node.get_type_color()
			btn.add_theme_stylebox_override("normal", style)
			btn.disabled = not node.is_available
			btn.pressed.connect(_on_node_selected.bind(node))
			map_container.add_child(btn)
			node_buttons[node] = btn


func _show_available_nodes(layer: int) -> void:
	"""标记指定层节点为可用"""
	if layer >= map_data.size():
		return
	for node in map_data[layer]:
		node.is_available = true
		if node_buttons.has(node):
			node_buttons[node].disabled = false


func _on_node_selected(node: MapNode) -> void:
	"""节点被选择"""
	RunData.current_node_index += 1
	node.is_visited = true
	RunData.visited_nodes.append(node)

	EventBus.node_selected.emit(node.get_type_name(), node.level_data)

	# 根据节点类型进入不同场景
	match node.node_type:
		MapNode.NodeType.START, MapNode.NodeType.BATTLE, MapNode.NodeType.ELITE, MapNode.NodeType.BOSS:
			_start_battle(node)
		MapNode.NodeType.SHOP:
			_enter_shop(node)
		MapNode.NodeType.REST:
			_enter_rest(node)


func _start_battle(node: MapNode) -> void:
	"""进入战斗"""
	RunData.set_difficulty(RunData.difficulty_level + 1)
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _enter_shop(node: MapNode) -> void:
	"""进入商店"""
	# 切换到商店场景
	pass


func _enter_rest(node: MapNode) -> void:
	"""进入休息点"""
	pass


func _on_node_hovered(node: MapNode) -> void:
	"""鼠标悬停显示节点信息"""
	info_panel.visible = true
	# 更新信息面板内容