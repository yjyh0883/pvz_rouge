extends Control
class_name RewardSelectUI

## 奖励选择界面
## 关卡完成后显示奖励选项

var rewards: Array = []
var reward_buttons: Array = []
var reward_system: RewardSystem

@onready var title_label: Label = $TitleLabel
@onready var rewards_container: VBoxContainer = $RewardsContainer
@onready var continue_button: Button = $ContinueButton


func _ready() -> void:
	reward_system = RewardSystem.new()
	_generate_rewards()
	_render_rewards()
	continue_button.pressed.connect(_on_continue_pressed)
	continue_button.disabled = true


func _generate_rewards() -> void:
	"""生成奖励选项"""
	var node_type := MapNode.NodeType.BATTLE
	if RunData.visited_nodes.size() > 0:
		var last_node: MapNode = RunData.visited_nodes[-1]
		node_type = last_node.node_type
	rewards = reward_system.generate_rewards(node_type, 3)


func _render_rewards() -> void:
	"""渲染奖励选项"""
	for child in rewards_container.get_children():
		child.queue_free()
	reward_buttons.clear()

	for reward in rewards:
		var btn := Button.new()
		btn.text = "%s\n%s" % [reward["name"], reward["description"]]
		btn.custom_minimum_size = Vector2(600, 80)
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(_on_reward_selected.bind(reward))
		rewards_container.add_child(btn)
		reward_buttons.append(btn)


func _on_reward_selected(reward: Dictionary) -> void:
	"""选择奖励"""
	reward_system.apply_reward(reward)
	# 禁用所有按钮
	for btn in reward_buttons:
		btn.disabled = true
	continue_button.disabled = false
	title_label.text = "已选择: %s" % reward["name"]


func _on_continue_pressed() -> void:
	"""继续到下一关"""
	queue_free()
	# 尝试进入下一关，如果没有则回到路线选择
	var game_scene: PackedScene = load("res://scenes/game.tscn")
	if game_scene:
		get_tree().change_scene_to_file("res://scenes/game.tscn")