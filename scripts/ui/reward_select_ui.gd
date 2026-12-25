extends Control
class_name RewardSelectUI




const CARD_SIZE: = Vector2(268, 400)

var rewards: Array = []
var reward_buttons: Array = []
var reward_system: RewardSystem
var selected_index: int = -1

@onready var header_panel: Panel = $HeaderPanel
@onready var title_label: Label = $HeaderPanel / TitleLabel
@onready var subtitle_label: Label = $HeaderPanel / SubtitleLabel
@onready var rewards_container: HBoxContainer = $RewardsContainer
@onready var continue_button: Button = $ContinueButton


func _ready() -> void :
	header_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.22, 0.14, 0.06, 0.9), Color(0.75, 0.56, 0.22, 1.0)))
	VisualAssets.apply_cta_button_style(continue_button)
	title_label.add_theme_font_size_override("font_size", FontStyles.sz(26, 28, 34)); subtitle_label.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 22)); continue_button.add_theme_font_size_override("font_size", FontStyles.sz(18, 20, 24))
	VisualAssets.add_hover_pop(continue_button, 1.05)

	reward_system = RewardSystem.new()
	add_child(reward_system)
	_generate_rewards()
	_render_rewards()
	continue_button.pressed.connect(_on_continue_pressed)
	continue_button.disabled = true
	MobileViewportHelper.attach_centered_layout(self)


func _generate_rewards() -> void :
	"生成奖励选项"
	var node_type: = MapNode.NodeType.BATTLE
	if RunData.visited_nodes.size() > 0:
		var last_node: MapNode = RunData.visited_nodes[-1]
		node_type = last_node.node_type

	match node_type:
		MapNode.NodeType.SHOP:
			title_label.text = "神秘商店"
			subtitle_label.text = "选择 1 项补给"
		MapNode.NodeType.REST:
			title_label.text = "休整营地"
			subtitle_label.text = "选择 1 项休整"
		MapNode.NodeType.BOSS:
			title_label.text = "传奇圣物"
			subtitle_label.text = "选择 1 件永久强化"
		MapNode.NodeType.ELITE:
			title_label.text = "精英凯旋"
			subtitle_label.text = "选择 1 项强化"
		_:
			title_label.text = "战斗胜利"
			subtitle_label.text = "选择 1 项强化"

	rewards = reward_system.generate_rewards(node_type, 3)


func _render_rewards() -> void :
	"渲染三选一图鉴卡片"
	for child in rewards_container.get_children():
		child.queue_free()
	reward_buttons.clear()

	for i in range(rewards.size()):
		var card: = _build_reward_card(rewards[i], i)
		rewards_container.add_child(card)
		reward_buttons.append(card)


func _build_reward_card(reward: Dictionary, idx: int) -> Button:
	var btn: = Button.new()
	btn.custom_minimum_size = CARD_SIZE
	btn.size = CARD_SIZE
	btn.flat = true
	var empty_sb: = StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, empty_sb)


	var win_bg: = ColorRect.new()
	win_bg.position = Vector2(48, 16)
	win_bg.size = Vector2(168, 124)
	win_bg.color = Color(0.32, 0.58, 0.24, 1.0)
	win_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(win_bg)

	var icon: = TextureRect.new()
	icon.position = Vector2(72, 24)
	icon.size = Vector2(120, 108)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = _get_reward_icon(reward)
	btn.add_child(icon)


	var frame: = TextureRect.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = VisualAssets.get_texture("res://assets/ui/reward_card_frame.png")
	btn.add_child(frame)


	var rarity_info: = _get_rarity_info(reward)
	var badge: = Panel.new()
	badge.position = Vector2(74, 145)
	badge.size = Vector2(120, 24)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_sb: = StyleBoxFlat.new()
	badge_sb.bg_color = rarity_info["color"]
	badge_sb.border_color = Color(1, 0.95, 0.8, 0.9)
	badge_sb.set_border_width_all(1)
	badge_sb.set_corner_radius_all(6)
	badge.add_theme_stylebox_override("panel", badge_sb)
	btn.add_child(badge)

	var rarity_lbl: = Label.new()
	rarity_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	rarity_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rarity_lbl.text = rarity_info["text"]
	rarity_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rarity_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rarity_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 15, 18))
	badge.add_child(rarity_lbl)


	var title_lbl: = Label.new()
	title_lbl.position = Vector2(18, 184)
	title_lbl.size = Vector2(232, 56)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.text = _format_reward_title(reward)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.clip_text = true
	title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 24))
	title_lbl.add_theme_color_override("font_color", FontStyles.INK_PARCHMENT_PRIMARY)
	title_lbl.add_theme_constant_override("outline_size", 0)
	title_lbl.add_theme_constant_override("shadow_offset_x", 0)
	title_lbl.add_theme_constant_override("shadow_offset_y", 0)
	btn.add_child(title_lbl)

	var divider: = ColorRect.new()
	divider.position = Vector2(46, 244)
	divider.size = Vector2(172, 2)
	divider.color = Color(0.55, 0.38, 0.2, 0.45)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(divider)


	var desc_lbl: = Label.new()
	desc_lbl.position = Vector2(24, 254)
	desc_lbl.size = Vector2(216, 118)
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.text = str(reward.get("description", ""))
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", FontStyles.sz(16, 18))
	desc_lbl.add_theme_color_override("font_color", FontStyles.INK_PARCHMENT_PRIMARY)
	desc_lbl.add_theme_constant_override("outline_size", 0)
	desc_lbl.add_theme_constant_override("shadow_offset_x", 0)
	desc_lbl.add_theme_constant_override("shadow_offset_y", 0)
	FontStyles.reading_scroll(btn, desc_lbl, Vector2(24, 254), Vector2(220, 118))


	var sel_border: = Panel.new()
	sel_border.name = "SelectedBorder"
	sel_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	sel_border.visible = false
	sel_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sel_sb: = StyleBoxFlat.new()
	sel_sb.bg_color = Color(1.0, 0.92, 0.3, 0.1)
	sel_sb.border_color = Color(1.0, 0.88, 0.15, 1.0)
	sel_sb.set_border_width_all(4)
	sel_sb.set_corner_radius_all(12)
	sel_border.add_theme_stylebox_override("panel", sel_sb)
	btn.add_child(sel_border)

	VisualAssets.add_hover_pop(btn, 1.04)
	btn.pressed.connect(_on_reward_selected.bind(reward, idx))
	return btn


func _format_reward_title(reward: Dictionary) -> String:
	var data: Variant = reward.get("data", null)
	if data is UpgradeData:
		var up: = data as UpgradeData
		var pd: PlantData = DataRegistry.get_plant(up.target_plant)
		if pd != null:
			var prefix: = "【永久】" if up.is_permanent else ""
			var parts: PackedStringArray = up.upgrade_name.split(" - ")
			var suffix: = parts[1] if parts.size() > 1 else up.upgrade_name
			return "%s%s\n%s" % [prefix, pd.plant_name, suffix]
	return str(reward.get("name", "神秘奖励"))


func _get_reward_icon(reward: Dictionary) -> Texture2D:
	var data: Variant = reward.get("data", null)
	if data is UpgradeData:
		return VisualAssets.get_plant_portrait((data as UpgradeData).target_plant)
	match str(reward.get("type", "")):
		"sun_bonus":
			return VisualAssets.get_texture("res://assets/effects/sun/frame_00.png")
		"heal":
			return VisualAssets.get_plant_portrait("sunflower")
		"item":
			return VisualAssets.get_texture("res://assets/ui/icon_gift.png")
	return VisualAssets.get_texture("res://assets/ui/icon_upgrade.png")


func _get_rarity_info(reward: Dictionary) -> Dictionary:
	var r: = "common"
	var data: Variant = reward.get("data", null)
	if data is UpgradeData:
		r = (data as UpgradeData).rarity
	elif str(reward.get("type", "")) == "item":
		r = "rare"

	match r:
		"epic":
			return {"text": "史诗", "color": Color(0.58, 0.22, 0.72, 0.95)}
		"rare":
			return {"text": "稀有强化", "color": Color(0.18, 0.45, 0.78, 0.95)}
		_:
			return {"text": "普通强化", "color": Color(0.22, 0.56, 0.25, 0.95)}


func _on_reward_selected(reward: Dictionary, idx: int) -> void :
	"选择奖励"
	if reward.get("type", "") == "upgrade" and not reward.has("data"):
		var up: = UpgradeData.new()
		up.target_plant = RunData.unlocked_plants[0] if RunData.unlocked_plants.size() > 0 else "peashooter"
		up.stat = "attack_damage"
		up.value = 0.1
		reward["data"] = up

	reward_system.apply_reward(reward)
	RunData.complete_pending_node()
	selected_index = idx
	for i in range(reward_buttons.size()):
		var btn: Button = reward_buttons[i]
		btn.disabled = true
		var sb: = btn.get_node_or_null("SelectedBorder")
		if sb:
			sb.visible = (i == idx)
		btn.modulate = Color.WHITE if i == idx else Color(0.62, 0.62, 0.62, 0.85)
	continue_button.disabled = false
	title_label.text = "已选择 %s" % _format_reward_title(reward).replace("\n", " ")


func _on_continue_pressed() -> void :
	"BOSS 战通关进入胜利结算，其余节点返回肉鸽路线图"
	if RunData.is_boss_completed():
		RunData.last_run_victory = true
		get_tree().change_scene_to_file("res://scenes/ui/game_over.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/level_select.tscn")
