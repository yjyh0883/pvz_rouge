extends Panel
class_name MapNodeInspector



signal launch_requested(node: MapNode)

var _inspected_node: MapNode = null
var _ui_built: bool = false
var _detail_unlocked: bool = false

var _type_pill: Panel; var _intel_btn: Button
var _type_label: Label
var _state_label: Label
var _title_label: Label
var _arrival_label: Label
var _env_flow: HFlowContainer
var _env_masked_lbl: Label
var _section2_hdr: Label
var _threat_lbl: Label
var _threat_fill: ColorRect
var _zombie_scroll: ScrollContainer
var _zombie_grid: GridContainer
var _non_combat_desc: Label
var _reward_flow: HFlowContainer
var _tip_strip: Panel
var _tip_label: Label
var _launch_btn: Button


func _ready() -> void :
	_ensure_ui()


func _ensure_ui() -> void :
	if _ui_built:
		return
	_ui_built = true
	add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())

	_type_pill = Panel.new(); _type_pill.position = Vector2(14, 12); _type_pill.size = Vector2(96, 28); _type_pill.visible = false
	_type_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_type_pill)
	_type_label = _make_lbl("普通战", 14, Color(1.0, 0.98, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	_type_label.set_anchors_preset(Control.PRESET_FULL_RECT); _type_pill.add_child(_type_label)

	_state_label = _make_lbl("", 14, Color(1.0, 0.90, 0.38), HORIZONTAL_ALIGNMENT_RIGHT)
	_state_label.position = Vector2(118, 13); _state_label.size = Vector2(252, 26); add_child(_state_label)

	_title_label = _make_lbl("请选择地图节点", 21, Color(1.0, 0.93, 0.44), HORIZONTAL_ALIGNMENT_LEFT, true)
	_title_label.position = Vector2(14, 42); _title_label.size = Vector2(356, 30)
	FontStyles.apply_title(_title_label)
	_title_label.add_theme_constant_override("outline_size", 3); add_child(_title_label)

	_arrival_label = _make_lbl("", 14, Color(0.98, 0.88, 0.46), HORIZONTAL_ALIGNMENT_LEFT, false)
	_arrival_label.name = "ArrivalForecastLabel"
	_arrival_label.position = Vector2(14, 72); _arrival_label.size = Vector2(356, 20)
	_arrival_label.mouse_filter = Control.MOUSE_FILTER_PASS; add_child(_arrival_label)

	_env_flow = HFlowContainer.new(); _env_flow.position = Vector2(14, 96); _env_flow.size = Vector2(356, 44)
	_env_flow.add_theme_constant_override("h_separation", 6); _env_flow.add_theme_constant_override("v_separation", 6)
	add_child(_env_flow)

	_env_masked_lbl = _make_lbl("", 14, Color(0.88, 0.92, 0.96), HORIZONTAL_ALIGNMENT_LEFT, true)
	_env_masked_lbl.position = Vector2(14, 96); _env_masked_lbl.size = Vector2(356, 44); _env_masked_lbl.visible = false
	add_child(_env_masked_lbl)

	_add_divider(142.0)

	_section2_hdr = _make_lbl("出没僵尸", 14, Color(1.0, 0.88, 0.46))
	_section2_hdr.position = Vector2(14, 148); _section2_hdr.size = Vector2(132, 24); add_child(_section2_hdr)

	_threat_lbl = _make_lbl("", 13, Color(1.0, 0.82, 0.34), HORIZONTAL_ALIGNMENT_RIGHT)
	_threat_lbl.position = Vector2(144, 148); _threat_lbl.size = Vector2(126, 24); add_child(_threat_lbl)

	var t_bg: = ColorRect.new(); t_bg.position = Vector2(276, 156); t_bg.size = Vector2(94, 8)
	t_bg.color = Color(0.14, 0.09, 0.05, 0.92); t_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(t_bg)
	_threat_fill = ColorRect.new(); _threat_fill.position = Vector2.ZERO; _threat_fill.size = Vector2(46, 8)
	_threat_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; t_bg.add_child(_threat_fill)

	_zombie_scroll = ScrollContainer.new(); _zombie_scroll.position = Vector2(14, 176); _zombie_scroll.size = Vector2(356, 168); _zombie_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; add_child(_zombie_scroll); TouchScrollGestureController.attach(_zombie_scroll)
	_zombie_grid = GridContainer.new(); _zombie_grid.columns = 3; _zombie_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _zombie_grid.add_theme_constant_override("h_separation", 8); _zombie_grid.add_theme_constant_override("v_separation", 6); _zombie_scroll.add_child(_zombie_grid)
	_intel_btn = BattleZombieIntelRenderer.ensure_intel_button(self, _open_zombie_intel)
	_intel_btn.position = Vector2(14, 350); _intel_btn.size = Vector2(356, 40)

	_non_combat_desc = _make_lbl("", 15, Color(0.95, 0.94, 0.88), HORIZONTAL_ALIGNMENT_LEFT, true)
	_non_combat_desc.position = Vector2(14, 182); _non_combat_desc.size = Vector2(356, 206); add_child(_non_combat_desc)

	_add_divider(400.0)

	var rew_hdr: = _make_lbl("战利品", 14, Color(1.0, 0.88, 0.46)); rew_hdr.visible = false
	rew_hdr.position = Vector2(14, 406); rew_hdr.size = Vector2(160, 24); add_child(rew_hdr)

	_reward_flow = HFlowContainer.new(); _reward_flow.position = Vector2(14, 434); _reward_flow.size = Vector2(356, 66); _reward_flow.visible = false
	_reward_flow.add_theme_constant_override("h_separation", 6); _reward_flow.add_theme_constant_override("v_separation", 6)
	add_child(_reward_flow)

	_add_divider(504.0)

	_tip_strip = Panel.new(); _tip_strip.position = Vector2(14, 512); _tip_strip.size = Vector2(356, 40)
	_tip_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_tip_strip)
	_tip_label = _make_lbl("", 14, Color(0.76, 0.98, 0.78), HORIZONTAL_ALIGNMENT_LEFT, false)
	_tip_label.position = Vector2(10, 2); _tip_label.size = Vector2(336, 36)
	_tip_label.clip_text = true; _tip_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tip_strip.add_child(_tip_label)

	_launch_btn = Button.new(); _launch_btn.position = Vector2(14, 560); _launch_btn.size = Vector2(356, 52)
	_launch_btn.text = "进入节点"; _launch_btn.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 24))
	VisualAssets.apply_cta_button_style(_launch_btn); VisualAssets.add_hover_pop(_launch_btn, 1.03)
	_launch_btn.pressed.connect( func() -> void :
		if _inspected_node != null and _inspected_node.is_available: launch_requested.emit(_inspected_node)
	)
	add_child(_launch_btn)
	if PlatformProfile.is_mobile():
		MapInspectorChipsHelper.apply_mobile_layout(self, rew_hdr, t_bg)


func is_detail_unlocked() -> bool:
	return _detail_unlocked


func inspect_node(node: MapNode, is_current: bool, is_reachable: bool) -> void :
	_ensure_ui()
	_inspected_node = node
	if node == null:
		_detail_unlocked = false;_title_label.text = "请选择前方节点";_launch_btn.disabled = true;BattleZombieIntelRenderer.sync_intel_button(_intel_btn, null, false)
		UiLockIconHelper.set_node_lock_icon(self, false, Vector2(348, 16), 18.0)
		UiLockIconHelper.clear_button_lock_icon(_launch_btn);return

	var can_view: = is_current or node.is_visited or node.is_available
	_detail_unlocked = can_view
	var col: = node.get_type_color()
	var sb: = StyleBoxFlat.new();sb.bg_color = col.darkened(0.22);sb.border_color = col.lightened(0.42)
	sb.set_border_width_all(2);sb.set_corner_radius_all(6);_type_pill.add_theme_stylebox_override("panel", sb)
	_type_label.text = node.get_type_name()

	if is_current:
		_state_label.text = "当前位置";_state_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.5))
		UiLockIconHelper.set_node_lock_icon(self, false, Vector2(348, 16), 18.0)
	elif node.is_available:
		_state_label.text = "可前往";_state_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
		UiLockIconHelper.set_node_lock_icon(self, false, Vector2(348, 16), 18.0)
	elif node.is_visited:
		_state_label.text = "已通过";_state_label.add_theme_color_override("font_color", Color(0.68, 0.9, 0.7))
		UiLockIconHelper.set_node_lock_icon(self, false, Vector2(348, 16), 18.0)
	elif is_reachable:
		_state_label.text = ""
		UiLockIconHelper.set_node_lock_icon(self, true, Vector2(348, 16), 18.0)
	else:
		_state_label.text = "已偏离";_state_label.add_theme_color_override("font_color", Color(0.72, 0.65, 0.58))
		UiLockIconHelper.set_node_lock_icon(self, false, Vector2(348, 16), 18.0)

	for c in _zombie_grid.get_children():
		_zombie_grid.remove_child(c);c.queue_free()
	if not can_view:
		_render_masked_info(node, is_reachable);return

	_title_label.text = node.node_name.replace(" · 遭遇战", "")
	_update_arrival_forecast(node, is_current, is_reachable)
	_env_flow.visible = true;_env_masked_lbl.visible = false
	MapInspectorChipsHelper.populate_env_chips(_env_flow, node, _open_weather_intel)
	MapInspectorChipsHelper.update_threat_bar(_threat_fill, _threat_lbl, node, false)
	MapInspectorChipsHelper.populate_reward_chips(_reward_flow, node, false, is_reachable)

	if node.is_combat_node():
		_section2_hdr.text = ("出没僵尸 (%d种)" % node.zombie_preview.size()) if not node.zombie_preview.is_empty() else "出没僵尸"
		_render_zombie_roster(node.zombie_preview)
		_zombie_scroll.visible = not node.zombie_preview.is_empty()
		_zombie_grid.visible = not node.zombie_preview.is_empty()
		_non_combat_desc.visible = false
		BattleZombieIntelRenderer.sync_intel_button(_intel_btn, node, true)
	else:
		_section2_hdr.text = "区域概况"
		_zombie_scroll.visible = false; _zombie_grid.visible = false; _non_combat_desc.visible = true; BattleZombieIntelRenderer.sync_intel_button(_intel_btn, null, false)
		_non_combat_desc.text = "%s\n\n%s" % [node.wave_summary, MapEncounterTextHelper.resolve_preview(node, RunData)]

	var adv: = DeckAdvisor.analyze_node_warnings(RunData.deck, node, RunData.owned_items)
	var has_warn: = bool(adv.get("has_warning", false))
	if WaterMapIntelHelper.get_node_alert(node) != "": _tip_label.text = WaterMapIntelHelper.get_node_alert(node)
	elif has_warn and (adv.get("warnings", []) as Array).size() > 0:
		_tip_label.text = "⚠ " + str((adv["warnings"] as Array)[0])
	elif str(node.wave_mod.get("elite_tip", "")) != "":
		_tip_label.text = str(node.wave_mod["elite_tip"])
	else:
		_tip_label.text = ""
	_tip_label.tooltip_text = ""
	_tip_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28) if has_warn else Color(0.62, 0.96, 0.68))
	_tip_strip.add_theme_stylebox_override("panel", MapInspectorChipsHelper._chip_style(
		Color(0.24, 0.15, 0.05, 0.78) if has_warn else Color(0.1, 0.16, 0.1, 0.68), 
		Color(0.95, 0.68, 0.18, 0.65) if has_warn else Color(0.36, 0.64, 0.38, 0.45), 6
	))
	_tip_strip.visible = (_tip_label.text != ""); _launch_btn.disabled = not node.is_available; UiLockIconHelper.clear_button_lock_icon(_launch_btn); _launch_btn.tooltip_text = ""
	_launch_btn.text = ("进入%s" % node.get_type_name()) if node.is_available else ("当前位置" if is_current else "已通过")
	ChallengePactUiHelper.sync_inspector_button(self, node, _launch_btn)
	MapInspectorChipsHelper.sync_mobile_reading_scrolls(self)


func _render_masked_info(node: MapNode, is_reachable: bool) -> void :
	var t_name: = node.get_type_name()
	var is_boss_preview: = is_reachable and node.node_type == MapNode.NodeType.BOSS
	var b_info: = BossRosterCatalog.resolve_boss_display(node.act_index, node.wave_mod) if is_boss_preview else {}
	var b_name: = str(b_info.get("boss_name", "阶段首领"))
	_title_label.text = ("前方【首领】%s" % b_name) if is_boss_preview else (("前方【%s】" if is_reachable else "已偏离【%s】") % t_name)
	_update_arrival_forecast(node, false, is_reachable)
	_env_flow.visible = false;_env_masked_lbl.visible = true
	var horizon := {"env_text": "", "tip_text": ""}
	if is_reachable and not is_boss_preview:
		var steps_ahead: int = MapHorizonPreviewHelper.compute_steps_ahead(RunData.get_current_map_node(), node, 3)
		horizon = MapHorizonPreviewHelper.build_masked_horizon(node, steps_ahead, RunData.deck, RunData.owned_items)
	_env_masked_lbl.text = ("首领：%s" % b_name) if is_boss_preview else (str(horizon.get("env_text", "")) if is_reachable else "分支已偏离")
	_section2_hdr.text = "待侦察"
	MapInspectorChipsHelper.update_threat_bar(_threat_fill, _threat_lbl, node, true)
	MapInspectorChipsHelper.populate_reward_chips(_reward_flow, node, true, is_reachable)
	_zombie_scroll.visible = false;_zombie_grid.visible = false;_non_combat_desc.visible = true;BattleZombieIntelRenderer.sync_intel_button(_intel_btn, null, false)
	_non_combat_desc.text = ("%s\n%s" % [b_name, str(b_info.get("boss_tip", _generic_type_summary(node)))]) if is_boss_preview else _generic_type_summary(node)
	_tip_label.text = str(b_info.get("boss_tip", "提前筹备防线")) if is_boss_preview else str(horizon.get("tip_text", ""))
	if is_reachable and node.terrain_preset in ["flooded_yard", "roof_waterpark", "frozen_lake"]: _tip_label.text = WaterMapIntelHelper.get_node_alert(node)
	_tip_strip.visible = (_tip_label.text != "")
	_tip_label.add_theme_color_override("font_color", Color(0.76, 0.88, 0.92) if is_reachable else Color(0.72, 0.68, 0.62))
	_tip_strip.add_theme_stylebox_override("panel", MapInspectorChipsHelper._chip_style(Color(0.11, 0.09, 0.06, 0.65), Color(0.42, 0.3, 0.16, 0.4), 6))
	_launch_btn.disabled = true
	if is_reachable:
		UiLockIconHelper.apply_button_lock_icon(_launch_btn, 22, "需先经过前置节点")
	else:
		UiLockIconHelper.clear_button_lock_icon(_launch_btn)
		_launch_btn.tooltip_text = ""
		_launch_btn.text = "不可前往"
	ChallengePactUiHelper.sync_inspector_button(self, null, _launch_btn)
	MapInspectorChipsHelper.sync_mobile_reading_scrolls(self)


static func _generic_type_summary(node: MapNode) -> String:
	if node.is_early_boss(): return node.reward_preview
	if node.is_hard_battle(): return "困难战斗 · 高危敌军编队"
	match node.node_type:
		MapNode.NodeType.BATTLE: return "常规遭遇战"
		MapNode.NodeType.ELITE: return "精英防线"
		MapNode.NodeType.BOSS: return "阶段首领 · 掉传奇圣物"
		MapNode.NodeType.EVENT: return "奇遇事件"
		MapNode.NodeType.SHOP: return "补给商店"
		MapNode.NodeType.TREASURE: return "秘藏宝箱"
		MapNode.NodeType.REST: return "休整营地"
		_: return "未知节点"


func _update_arrival_forecast(node: MapNode, is_current: bool, is_reachable: bool) -> void :
	if _arrival_label == null:
		return
	var fc: Dictionary = RunTimeService.estimate_arrival_hour(RunData, node)
	var arr_h: int = int(fc.get("total_hours", RunTimeService.START_HOUR))
	var tod: String = str(fc.get("time_of_day", "day"))
	var tod_lbl: String = RunTimeService.get_time_label(tod)
	var cost_h: int = int(fc.get("cost_hours", 0))
	var delta_h: int = int(fc.get("delta_hours", 0))
	var hhmm: = "%02d:00" % posmod(arr_h, RunTimeService.DAY_HOURS)
	var col: = Color(1.0, 0.88, 0.56) if tod == "dawn" else (Color(0.68, 0.78, 1.0) if tod == "night" else (Color(1.0, 0.68, 0.44) if tod == "dusk" else Color(0.95, 0.86, 0.42)))
	_arrival_label.add_theme_color_override("font_color", col)
	if is_current or not is_reachable or node.is_visited:
		_arrival_label.text = ""
		_arrival_label.tooltip_text = ""
	elif node.is_available:
		var dur: = "+1~6h" if node.node_type == MapNode.NodeType.REST else ("+%dh" % cost_h)
		var cur_tod := RunTimeService.resolve_time_of_day(int(RunTimeService.get_state(RunData).get("total_hours", RunTimeService.START_HOUR)))
		_arrival_label.text = ("战后 %s" % dur) if (delta_h == 0 and tod == cur_tod) else ("抵达 %s %s %s" % [hhmm, tod_lbl, dur])
		_arrival_label.tooltip_text = ""
	else:
		_arrival_label.text = "预计 %s %s +%dh" % [hhmm, tod_lbl, delta_h]
		_arrival_label.tooltip_text = ""


func _open_zombie_intel(initial_zid: String = "") -> void :
	if _inspected_node != null and _inspected_node.is_combat_node(): BattleZombieIntelOverlay.open(get_parent() if get_parent() != null else self, _inspected_node, initial_zid)
func _open_weather_intel() -> void :
	if _inspected_node != null and _inspected_node.is_combat_node(): MapWeatherIntelHelper.open_weather_detail(get_parent() if get_parent() != null else self, _inspected_node)


func _render_zombie_roster(roster: Array) -> void :
	_ensure_ui();MapInspectorChipsHelper.populate_zombie_grid(_zombie_grid, roster, _inspected_node, _open_zombie_intel)


func _add_divider(y: float) -> void :
	var line: = ColorRect.new();line.name = "InspectorDivider%d" % int(y);line.position = Vector2(14, y);line.size = Vector2(356, 1)
	line.color = Color(0.56, 0.42, 0.22, 0.45);line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)


func _make_lbl(txt: String, font_sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l: = Label.new();l.text = txt;l.horizontal_alignment = align;l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if PlatformProfile.is_mobile():
		font_sz = FontStyles.sz(font_sz, 23 if font_sz >= 20 else 18, 25 if font_sz >= 20 else 20)
		var bf := FontStyles.get_body_font()
		if bf != null: l.add_theme_font_override("font", bf)
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.035, 0.02, 0.92))
		l.add_theme_constant_override("outline_size", 2)
	l.add_theme_font_size_override("font_size", font_sz);l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
