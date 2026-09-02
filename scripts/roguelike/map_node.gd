extends Resource
class_name MapNode

## 肉鸽路线节点
## 定义路线图上的一个节点

enum NodeType { BATTLE, ELITE, SHOP, REST, BOSS, START }

var node_type: NodeType = NodeType.BATTLE
var node_id: String = ""
var node_name: String = ""
var description: String = ""
var is_visited: bool = false
var is_available: bool = false
var level_data: Dictionary = {}
var connected_nodes: Array = []    # 连接的下级节点
var position: Vector2 = Vector2.ZERO
var row: int = 0
var col: int = 0

# 节点奖励（商店显示商品，休息显示恢复量等）
var rewards: Array = []


func get_type_name() -> String:
	match node_type:
		NodeType.BATTLE:
			return "普通战斗"
		NodeType.ELITE:
			return "精英战斗"
		NodeType.SHOP:
			return "商店"
		NodeType.REST:
			return "休息"
		NodeType.BOSS:
			return "BOSS"
		NodeType.START:
			return "起点"
	return "未知"


func get_type_color() -> Color:
	match node_type:
		NodeType.BATTLE:
			return Color(0.3, 0.7, 0.3)
		NodeType.ELITE:
			return Color(0.9, 0.5, 0.1)
		NodeType.SHOP:
			return Color(0.9, 0.8, 0.1)
		NodeType.REST:
			return Color(0.3, 0.6, 0.9)
		NodeType.BOSS:
			return Color(0.8, 0.1, 0.1)
		NodeType.START:
			return Color(0.5, 0.5, 0.5)
	return Color.WHITE


static func generate_map(num_layers: int, difficulty: int) -> Array:
	"""生成路线图，返回二维数组 nodes[layer][position]"""
	var map: Array = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	# 第一层：起点
	var start_nodes: Array = []
	var start := MapNode.new()
	start.node_type = NodeType.START
	start.node_name = "开始"
	start.node_id = "start"
	start.row = 0
	start.col = 0
	start.is_available = true
	start.position = Vector2(0, 0)
	start_nodes.append(start)
	map.append(start_nodes)

	# 中间层
	for layer in range(1, num_layers):
		var nodes_in_layer: Array = []
		var num_nodes := rng.randi_range(2, 3)

		for i in range(num_nodes):
			var node := MapNode.new()
			node.row = i
			node.col = layer

			# 确定节点类型
			var roll := rng.randf()
			if roll < 0.5:
				node.node_type = NodeType.BATTLE
			elif roll < 0.7:
				node.node_type = NodeType.ELITE
			elif roll < 0.85:
				node.node_type = NodeType.SHOP
			else:
				node.node_type = NodeType.REST

			node.node_name = node.get_type_name()
			node.node_id = "node_%d_%d" % [layer, i]
			node.position = Vector2(layer * 150, i * 100 - (num_nodes - 1) * 50)
			nodes_in_layer.append(node)

		map.append(nodes_in_layer)

	# 最后一层：BOSS
	var boss_nodes: Array = []
	var boss := MapNode.new()
	boss.node_type = NodeType.BOSS
	boss.node_name = "BOSS"
	boss.node_id = "boss"
	boss.row = 0
	boss.col = num_layers
	boss.position = Vector2(num_layers * 150, 0)
	boss_nodes.append(boss)
	map.append(boss_nodes)

	# 连接各层节点
	for layer in range(map.size() - 1):
		for node in map[layer]:
			for next_node in map[layer + 1]:
				node.connected_nodes.append(next_node)

	return map