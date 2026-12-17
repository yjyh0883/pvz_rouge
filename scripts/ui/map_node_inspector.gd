extends Panel
class_name MapNodeInspector

## 精简版节点概述面板（展示核心环境要点、大致僵尸类型与动态对策校验，不展示冗长详情）

signal launch_requested(node: MapNode)

var _inspected_node: MapNode = null
var _ui_built: bool = false
var _detail_unlocked: bool = false

var _type_pill: Panel
var _type_label: Label
var _state_label: Label
var _title_label: Label
var _env_text: Label
var _wave_summary_label: Label
var _zombie_grid: GridContainer
var _non_combat_desc: Label
var _rew_box: Panel
var _reward_label: Label
var _tip_label: Label
var _launch_btn: Button


func _ready() -> void:
	_ensure_ui()


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.95), Color(0.72, 0.52, 0.22, 1.0)))

	_type_pill = Panel.new()
	_type_pill.position = Vector2(14, 12); _type_pill.size = Vector2(88, 28)
	_type_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_type_pill)

	_type_label = _make_lbl("普通战", 14, Color(1.0, 0.98, 0.90), HORIZONTAL_ALIGNMENT_CENTER)
	_type_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_type_pill.add_child(_type_label)

	_state_label = _make_lbl("", 13, Color(1.0, 0.88, 0.35), HORIZONTAL_ALIGNMENT_RIGHT)
	_state_label.position = Vector2(110, 14); _state_label.size = Vector2(266, 24)
	add_child(_state_label)

	_title_label = _make_lbl("请选择地图节点", 21, Color(1.0, 0.92, 0.40), HORIZONTAL_ALIGNMENT_LEFT, true)
	_title_label.position = Vector2(14, 42); _title_label.size = Vector2(362, 32)
	_title_label.add_theme_constant_override("outline_size", 3)
	add_child(_title_label)

	var env_box := _make_inset_box(Vector2(12, 80), Vector2(366, 92), "环境概述")
	_env_text = _make_lbl("", 13, Color(0.92, 0.95, 0.86), HORIZONTAL_ALIGNMENT_LEFT, true)
	_env_text.position = Vector2(10, 26); _env_text.size = Vector2(346, 62)
	env_box.add_child(_env_text)

	var wave_box := _make_inset_box(Vector2(12, 180), Vector2(366, 232), "大致出没僵尸类型")
	_wave_summary_label = _make_lbl("", 13, Color(1.0, 0.84, 0.45), HORIZONTAL_ALIGNMENT_LEFT, true)
	_wave_summary_label.position = Vector2(10, 26); _wave_summary_label.size = Vector2(346, 28)
	wave_box.add_child(_wave_summary_label)

	_zombie_grid = GridContainer.new()
	_zombie_grid.columns = 2
	_zombie_grid.position = Vector2(10, 58); _zombie_grid.size = Vector2(346, 166)
	_zombie_grid.add_theme_constant_override("h_separation", 8)
	_zombie_grid.add_theme_constant_override("v_separation", 6)
	wave_box.add_child(_zombie_grid)

	_non_combat_desc = _make_lbl("", 14, Color(0.88, 0.95, 0.92), HORIZONTAL_ALIGNMENT_LEFT, true)
	_non_combat_desc.position = Vector2(10, 62); _non_combat_desc.size = Vector2(346, 146)
	wave_box.add_child(_non_combat_desc)

	_rew_box = _make_inset_box(Vector2(12, 420), Vector2(366, 132), "关键收益与对策提醒")
	_reward_label = _make_lbl("", 12, Color(1.0, 0.90, 0.46), HORIZONTAL_ALIGNMENT_LEFT, true)
	_reward_label.position = Vector2(10, 26); _reward_label.size = Vector2(346, 42)
	_rew_box.add_child(_reward_label)

	_tip_label = _make_lbl("", 12, Color(0.68, 0.96, 0.72), HORIZONTAL_ALIGNMENT_LEFT, true)
	_tip_label.position = Vector2(10, 72); _tip_label.size = Vector2(346, 54)
	_rew_box.add_child(_tip_label)

	_launch_btn = Button.new()
	_launch_btn.position = Vector2(16, 562); _launch_btn.size = Vector2(358, 44)
	_launch_btn.text = "出发！进入该节点"
	_launch_btn.add_theme_font_size_override("font_size", 18)
	VisualAssets.apply_cta_button_style(_launch_btn)
	VisualAssets.add_hover_pop(_launch_btn, 1.03)
	_launch_btn.pressed.connect(func() -> void:
		if _inspected_node != null and _inspected_node.is_available:
			launch_requested.emit(_inspected_node)
	)
	add_child(_launch_btn)


func is_detail_unlocked() -> bool:
	return _detail_unlocked


func inspect_node(node: MapNode, is_current: bool, is_reachable: bool) -> void:
	_ensure_ui()
	_inspected_node = node
	if node == null:
		_detail_unlocked = false
		_title_label.text = "请选择前方节点"
		_launch_btn.disabled = true
		return

	var can_view := is_current or node.is_visited or node.is_available
	_detail_unlocked = can_view

	var col := node.get_type_color()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col.darkened(0.22); sb.border_color = col.lightened(0.45)
	sb.set_border_width_all(2); sb.set_corner_radius_all(6)
	_type_pill.add_theme_stylebox_override("panel", sb)
	_type_label.text = node.get_type_name()

	if is_current:
		_state_label.text = "当前位置"
		_state_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.50))
	elif node.is_available:
		_state_label.text = "★ 可前往"
		_state_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	elif node.is_visited:
		_state_label.text = "✓ 已通过"
		_state_label.add_theme_color_override("font_color", Color(0.68, 0.90, 0.70))
	elif is_reachable:
		_state_label.text = "情报未解锁"
		_state_label.add_theme_color_override("font_color", Color(0.56, 0.86, 0.96))
	else:
		_state_label.text = "已偏离分支"
		_state_label.add_theme_color_override("font_color", Color(0.72, 0.65, 0.58))

	for c in _zombie_grid.get_children():
		c.queue_free()

	if not can_view:
		_render_masked_info(node, is_reachable)
		return

	_title_label.text = node.node_name
	if node.is_combat_node():
		var hz_name := str(node.env_hazard.get("name", "晴朗草坪"))
		_env_text.text = "%s · %s · %s\n要点：%s" % [node.get_time_label(), node.get_terrain_label(), hz_name, node.get_brief_env_key()]
		_wave_summary_label.text = node.wave_summary
		_zombie_grid.visible = true; _non_combat_desc.visible = false
		_render_zombie_roster(node.zombie_preview)
	else:
		_env_text.text = "%s安全区（无僵尸入侵）\n要点：整备卡组、恢复防线或触发事件。" % node.get_type_name()
		_wave_summary_label.text = node.wave_summary
		_zombie_grid.visible = false; _non_combat_desc.visible = true
		_non_combat_desc.text = node.reward_preview

	_reward_label.text = node.reward_preview if node.reward_preview != "" else "完成节点后继续前进。"
	var adv := DeckAdvisor.analyze_node_warnings(RunData.deck, node)
	var has_warn := bool(adv.get("has_warning", false))
	if has_warn and (adv.get("warnings", []) as Array).size() > 0:
		_tip_label.text = str((adv["warnings"] as Array)[0])
	elif str(node.wave_mod.get("elite_tip", "")) != "":
		_tip_label.text = str(node.wave_mod["elite_tip"])
	else:
		_tip_label.text = str(adv.get("summary", node.tactical_tip))
	_tip_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.24) if has_warn else Color(0.58, 0.98, 0.66))
	_rew_box.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(
		Color(0.22, 0.14, 0.05, 0.92) if has_warn else Color(0.10, 0.08, 0.05, 0.86),
		Color(0.95, 0.68, 0.18, 0.95) if has_warn else Color(0.42, 0.30, 0.15, 0.90)
	))

	_launch_btn.disabled = not node.is_available
	_launch_btn.text = ("出发！进入【%s】" % node.get_type_name()) if node.is_available else ("当前已在此处" if is_current else "已通过")


func _render_masked_info(node: MapNode, is_reachable: bool) -> void:
	var t_name := node.get_type_name()
	var is_boss_preview := is_reachable and node.node_type == MapNode.NodeType.BOSS
	var b_info := BossRosterCatalog.resolve_boss_display(node.act_index, node.wave_mod) if is_boss_preview else {}
	var b_name := str(b_info.get("boss_name", "阶段首领"))
	_title_label.text = ("前方【首领】%s" % b_name) if is_boss_preview else (("前方【%s】" if is_reachable else "已偏离【%s】") % t_name)
	_env_text.text = ("本幕首领已公示：%s\n抵达前置节点后解锁护卫与天气详情。" % b_name) if is_boss_preview else ("情报未解锁\n仅可查看下一步直接相连节点的详细情报。" if is_reachable else "已偏离该路线分支\n无法前往或侦察该节点情报。")
	_wave_summary_label.text = ("👑 公示首领：%s" % b_name) if is_boss_preview else ("抵达前置节点后解锁详情" if is_reachable else "该路线分支已关闭")
	_zombie_grid.visible = false
	_non_combat_desc.visible = true
	_non_combat_desc.text = ("本幕首领：%s\n%s" % [b_name, str(b_info.get("boss_tip", _generic_type_summary(node)))]) if is_boss_preview else _generic_type_summary(node)
	_reward_label.text = "前置节点通过后揭晓完整收益。" if is_reachable else "不可前往该分支。"
	_tip_label.text = ("战术预警：%s" % str(b_info.get("boss_tip", "提前筹备对应防线与爆发。"))) if is_boss_preview else ("提示：推进至前置节点即可侦察环境、天气与出没僵尸。" if is_reachable else "请从当前金色虚线连接的可选节点中规划前进路线。")
	_tip_label.add_theme_color_override("font_color", Color(0.76, 0.88, 0.92) if is_reachable else Color(0.72, 0.68, 0.62))
	_rew_box.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.10, 0.08, 0.05, 0.86), Color(0.42, 0.30, 0.15, 0.90)))
	_launch_btn.disabled = true
	_launch_btn.text = "需先经过前置节点" if is_reachable else "不可前往（已偏离）"


static func _generic_type_summary(node: MapNode) -> String:
	match node.node_type:
		MapNode.NodeType.BATTLE: return "常规僵尸遭遇战：具体昼夜、地形、天气与出没僵尸待接近后探明。"
		MapNode.NodeType.ELITE: return "高危精英防线：强力精英与厚重防线压境，具体威胁待接近后探明。"
		MapNode.NodeType.BOSS: return "阶段首领决战：击败后可获取传奇圣物并开启下一幕。"
		MapNode.NodeType.EVENT: return "未知奇遇事件：可能获得金币、饰品或强化，具体内容待触发后揭晓。"
		MapNode.NodeType.SHOP: return "黑市补给站：可采购植物卡、饰品并修补小推车。"
		MapNode.NodeType.TREASURE: return "秘藏宝箱：可直接开启免费战利品三选一。"
		MapNode.NodeType.REST: return "花园休整营：可选择回复生命/修车、获取脑细胞或升阶植物。"
		_: return "未知节点类型。"


func _render_zombie_roster(roster: Array) -> void:
	for i in range(mini(roster.size(), 6)):
		var z: Dictionary = roster[i]
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(168, 44)
		chip.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(
			Color(0.24, 0.10, 0.10, 0.92) if bool(z.get("is_boss", false)) else Color(0.11, 0.14, 0.12, 0.92),
			Color(0.95, 0.35, 0.32, 0.9) if bool(z.get("is_boss", false)) else Color(0.38, 0.52, 0.38, 0.75)
		))
		var icon := TextureRect.new()
		icon.position = Vector2(4, 3); icon.size = Vector2(36, 36); icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = VisualAssets.get_zombie_portrait(str(z["id"]))
		icon.modulate = ZombieTraits.get_base_tint(str(z["id"]), false, false)
		chip.add_child(icon)

		var lbl := _make_lbl(str(z["name"]), 12, Color(0.98, 0.94, 0.86))
		lbl.position = Vector2(42, 4); lbl.size = Vector2(122, 18); chip.add_child(lbl)
		var tag := _make_lbl(str(z.get("trait_tag", "常规")), 11, Color(1.0, 0.72, 0.42))
		tag.position = Vector2(42, 22); tag.size = Vector2(122, 18); chip.add_child(tag)
		_zombie_grid.add_child(chip)


func _make_inset_box(pos: Vector2, sz: Vector2, heading: String) -> Panel:
	var box := Panel.new()
	box.position = pos; box.size = sz; box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.10, 0.08, 0.05, 0.86), Color(0.42, 0.30, 0.15, 0.90)))
	var h := _make_lbl(heading, 12, Color(0.96, 0.82, 0.42))
	h.position = Vector2(10, 3); h.size = Vector2(sz.x - 20, 20)
	box.add_child(h); add_child(box)
	return box


func _make_lbl(txt: String, font_sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt; l.horizontal_alignment = align; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_sz); l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
