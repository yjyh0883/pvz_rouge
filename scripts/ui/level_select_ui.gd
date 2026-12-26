extends Control
class_name LevelSelectUI



const CurrentNodeMarker: = preload("res://scripts/ui/current_node_marker.gd")

var map_data: Array = []
var node_buttons: Dictionary = {}
var pinned_node: MapNode = null
var hovered_node: MapNode = null
var filter_node_type: int = -1
var _reachable_from_current: Dictionary = {}
var _downstream_of_inspected: Dictionary = {}
var _cached_centers: Dictionary = {}
var _event_overlay: MapEventOverlay = null
var _seed_chooser: SeedChooserOverlay = null
var _post_battle: MapPostBattleController = null
var _auto_scroll_pending: bool = true

@onready var header_panel: Panel = $HeaderPanel
@onready var title_label: Label = $HeaderPanel / TitleLabel
@onready var layer_label: Label = $HeaderPanel / LayerLabel
@onready var back_button: Button = $BackButton
@onready var keybind_button: Button = $KeybindButton
@onready var map_frame: Panel = $MapFrame
@onready var map_container: Control = $MapFrame / MapContainer
@onready var path_lines_layer: Control = $MapFrame / MapContainer / PathLinesLayer
@onready var nodes_layer: Control = $MapFrame / MapContainer / NodesLayer
@onready var legend_bar: HBoxContainer = $MapFrame / LegendBar
@onready var inspector_panel: MapNodeInspector = $InspectorPanel


func _ready() -> void :
	header_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.94), Color(0.46, 0.34, 0.18, 0.8)))
	map_frame.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.06, 0.9), Color(0.46, 0.34, 0.18, 0.8)))
	PauseMenu.apply_pvz_stone_button(back_button, Color(0.88, 1.0, 0.72), Color(1.0, 0.99, 0.74), true)
	PauseMenu.apply_pvz_stone_button(keybind_button, Color(0.88, 1.0, 0.72), Color(1.0, 0.99, 0.74), true)
	keybind_button.position = Vector2(1134, 19);keybind_button.size = Vector2(58, 38)
	keybind_button.text = "设置";keybind_button.icon = null
	keybind_button.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	back_button.position = Vector2(1196, 19);back_button.size = Vector2(58, 38)
	back_button.text = "返回"
	back_button.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	if PlatformProfile.is_mobile():
		title_label.add_theme_font_size_override("font_size", FontStyles.sz(22, 24, 26))
		layer_label.add_theme_font_size_override("font_size", FontStyles.sz(13, 16, 17))
	VisualAssets.add_hover_pop(back_button, 1.06)
	VisualAssets.add_hover_pop(keybind_button, 1.06)
	back_button.tooltip_text = "保存进度并返回主菜单"
	keybind_button.tooltip_text = "打开快捷键设置"
	back_button.pressed.connect(_on_back_pressed)
	keybind_button.pressed.connect( func() -> void : MobileUiInspectHelper.open_map_settings(self))
	inspector_panel.launch_requested.connect(_launch_node)

	_event_overlay = MapEventOverlay.new()
	add_child(_event_overlay)
	_event_overlay.event_resolved.connect(_on_event_resolved)
	_post_battle = MapPostBattleController.new();add_child(_post_battle);_post_battle.setup(self)
	var has_unclosed_settlement: = not RunData.last_wave_settlement.is_empty() and not bool(RunData.last_wave_settlement.get("overlay_dismissed", false))
	Sfx.bgm("map", 0.65, has_unclosed_settlement and Sfx.is_jingle_playing())
	MapScrollHelper.setup(map_container, path_lines_layer, nodes_layer)
	_reload_map_and_ui()
	var curse_banner: = BossCurseService.get_last_boss_curse_banner(RunData)
	if not curse_banner.is_empty():
		var curse: = DataRegistry.get_item(str(curse_banner.get("curse_id", "")))
		FeedbackFX.spawn_buff_banner(self, "Boss 临终诅咒", curse.item_name if curse != null else "本幕僵尸生命 +10%", Color("bc80e8"), VisualAssets.get_texture(curse.icon_path) if curse != null else null)
		BossCurseService.clear_last_boss_curse_banner(RunData)
	MobileViewportHelper.attach_centered_layout(self)


func _reload_map_and_ui() -> void :
	_auto_scroll_pending = true
	map_data = RunData.ensure_map_initialized()
	var current_node: = RunData.get_current_map_node()
	var first_avail: MapNode = null
	for layer in range(map_data.size()):
		for node in map_data[layer]:
			var n: MapNode = node
			n.is_available = (current_node != null and (n in current_node.connected_nodes) and not n.is_visited)
			if n.is_available and first_avail == null:
				first_avail = n

	_reachable_from_current = _collect_reachable(current_node)
	pinned_node = first_avail if first_avail != null else current_node
	hovered_node = null

	var act_cfg: = TowerActConfig.get_act(RunData.current_act)
	var act_col: Color = act_cfg["accent_color"] as Color
	var boss_disp: = BossRosterCatalog.resolve_boss_display(RunData.current_act, {}, RunMetaHelper.get_act_boss_id(RunData))
	var act_boss_name: = str(boss_disp.get("boss_name", act_cfg["boss_name"]))
	title_label.text = str(act_cfg["name"])
	title_label.add_theme_color_override("font_color", act_col)
	map_frame.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.06, 0.9), act_col.darkened(0.32)))

	MapChromeHelper.build_header_badges(header_panel, {
		"current_act": RunData.current_act, "current_layer": RunData.get_current_layer(), 
		"act_layers": map_data.size(), "cleared_acts": RunData.cleared_acts, 
		"global_floor": RunData.get_global_floor(), "total_floors": RunData.get_total_floors(), 
		"boss_name": act_boss_name, "brain_id": RunData.selected_brain_id, 
		"hero_id": RunData.selected_hero_id, "diff_name": DifficultyConfig.get_tier_name(RunData.difficulty_id), 
		"ascension": AscensionConfig.get_level(RunData), "run_seed": RunData.run_seed, 
		"brain_state": RunData.brain_state, "data_registry": DataRegistry, 
		"time_state": RunTimeService.get_state(RunData), 
	})
	MapChromeHelper.build_ending_seal_strip(map_frame)
	_build_legend_bar()
	_refresh_status_and_save()
	var mg_ban: = MinigameCatalog.consume_result_banner(RunData)
	if not mg_ban.is_empty():
		var mg_col: = Color(0.55, 1.0, 0.56) if bool(mg_ban.get("won", false)) else Color(0.95, 0.8, 0.45)
		FeedbackFX.spawn_buff_banner(self, str(mg_ban.get("title", "小游戏")), str(mg_ban.get("detail", "")), mg_col, VisualAssets.get_texture("res://assets/ui/icon_gift.png"))
	var u_slips: = UnlockService.consume_pending_slips()
	if not u_slips.is_empty(): UnlockSlipHelper.show_custom_slips(self, u_slips)
	if _post_battle: _post_battle.check_and_open()


func _refresh_status_and_save() -> void :
	var carry_txt: = " ☀+%d" % RunData.carryover_sun if RunData.carryover_sun > 0 else ""
	var max_hp: = RunModifierHelper.get_max_lives(RunData)
	var max_m: = maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(RunData).size())
	var ok_m: = maxi(0, max_m - RunData.damaged_mower_rows.size())
	layer_label.text = "♥%d/%d  车%d/%d%s  槽%d/%d  %dG  Lv.%d" % [RunData.run_lives, max_hp, ok_m, max_m, carry_txt, RunData.card_slots, RunMetaHelper.get_card_slot_cap(RunData), RunData.gold, RunData.player_level]
	_refresh_map_and_inspector()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")


func _build_legend_bar() -> void :
	MapChromeHelper.build_filter_capsule(legend_bar, map_data, _reachable_from_current, filter_node_type, _on_pick_filter)


func _on_pick_filter(t_val: int) -> void :
	Sfx.play("ui_click", 0.04)
	filter_node_type = -1 if (t_val != -1 and filter_node_type == t_val) else t_val
	_build_legend_bar()
	_render_map()


func _get_inspected_node() -> MapNode: return hovered_node if hovered_node != null else pinned_node
func _refresh_map_and_inspector() -> void :
	var target: = _get_inspected_node();_downstream_of_inspected = _collect_reachable(target);_render_map()
	if target != null: inspector_panel.inspect_node(target, target == RunData.get_current_map_node(), _reachable_from_current.has(target))


func _collect_reachable(root_node: MapNode) -> Dictionary:
	var seen: Dictionary = {}
	if root_node == null: return seen
	var queue: Array[MapNode] = [root_node]
	while not queue.is_empty():
		var cur: MapNode = queue.pop_front()
		if seen.has(cur): continue
		seen[cur] = true
		for nxt in cur.connected_nodes:
			if nxt is MapNode and not seen.has(nxt): queue.append(nxt)
	return seen


func _make_render_ctx() -> Dictionary:
	var act_col: Color = TowerActConfig.get_act(RunData.current_act).get("accent_color", Color(0.55, 0.72, 0.38)) as Color
	return {
		"current_node": RunData.get_current_map_node(), 
		"inspected_node": _get_inspected_node(), 
		"hovered_node": hovered_node, 
		"reachable": _reachable_from_current, 
		"downstream": _downstream_of_inspected, 
		"path_history": RunData.path_history, 
		"filter_type": filter_node_type, 
		"act_tint": act_col, 
	}


func _render_map() -> void :
	for c in nodes_layer.get_children():
		nodes_layer.remove_child(c);c.queue_free()
	node_buttons.clear()
	if map_data.is_empty():
		return
	var view_sz: = Vector2(map_container.size.x if map_container.size.x > 0 else 828.0, map_container.size.y if map_container.size.y > 0 else 568.0)
	var canvas_sz: = MapPathRenderer.compute_canvas_size(map_data, view_sz)
	MapScrollHelper.resize_canvas(map_container, canvas_sz)
	_cached_centers = MapPathRenderer.compute_node_centers(map_data, canvas_sz)
	var ctx: = _make_render_ctx()
	var current_node: MapNode = ctx["current_node"] as MapNode
	MapPathRenderer.render_paths(path_lines_layer, map_data, _cached_centers, ctx)
	for layer in range(map_data.size()):
		for node in map_data[layer]:
			var n: MapNode = node
			var center: Vector2 = _cached_centers[n]
			if n == current_node:
				CurrentNodeMarker.add_to(nodes_layer, center, MapPathRenderer.get_node_size(n))
			var btn: = MapPathRenderer.build_node_card(n, center, ctx)
			btn.pressed.connect(_on_node_clicked.bind(n))
			btn.mouse_entered.connect(_on_node_hover_changed.bind(n, true))
			btn.mouse_exited.connect(_on_node_hover_changed.bind(n, false))
			nodes_layer.add_child(btn)
			node_buttons[n] = btn
	if _auto_scroll_pending and current_node != null and _cached_centers.has(current_node):
		_auto_scroll_pending = false
		MapScrollHelper.focus_on_x(map_container, (_cached_centers[current_node] as Vector2).x)


func _get_node_icon(node: MapNode) -> Texture2D:
	return MapPathRenderer.get_node_icon(node, true)


func _on_node_hover_changed(node: MapNode, entering: bool) -> void :
	hovered_node = node if entering else null
	var target: = _get_inspected_node()
	_downstream_of_inspected = _collect_reachable(target)
	var ctx: = _make_render_ctx()
	if not _cached_centers.is_empty():
		MapPathRenderer.render_paths(path_lines_layer, map_data, _cached_centers, ctx)
	MapPathRenderer.apply_hover_dimming(node_buttons, ctx)
	if target != null:
		inspector_panel.inspect_node(target, target == RunData.get_current_map_node(), _reachable_from_current.has(target))


func _on_node_clicked(node: MapNode) -> void :
	if node.is_available and pinned_node == node:
		_launch_node(node);return
	var cur: = RunData.get_current_map_node()
	if node.is_available or node.is_visited or node == cur:
		pinned_node = node
	_refresh_map_and_inspector()


func _launch_node(node: MapNode) -> void :
	if node == null or not node.is_available: return
	Sfx.play("ui_click", 0.04);RunData.select_pending_node(node)
	match node.node_type:
		MapNode.NodeType.BOSS:
			BossNoteOverlay.open_for_boss(self, node, func() -> void : _open_battle_chooser(node))
		MapNode.NodeType.BATTLE, MapNode.NodeType.ELITE:
			_open_battle_chooser(node)
		MapNode.NodeType.SHOP:
			RunData.complete_pending_node();RunData.last_wave_settlement = {}
			RunData.shop_discount_mult = 1.0;RunData.shop_offer_count = 5;RunData.free_rerolls = maxi(1, RunData.free_rerolls) if AscensionConfig.has_free_shop_reroll(RunData) else 0;RunData.shop_heal_used = false
			get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
		MapNode.NodeType.EVENT:
			RunMetaHelper.mark_event_seen(RunData, node.event_id)
			_event_overlay.open_event(MapEventService.get_event_for_run(node.event_id, RunData))
		MapNode.NodeType.TREASURE: _event_overlay.open_event(MapEventService.get_treasure_event(RunData))
		MapNode.NodeType.REST: _event_overlay.open_event(MapEventService.get_rest_event(RunData))


func _open_battle_chooser(node: MapNode) -> void :
	if _seed_chooser != null and is_instance_valid(_seed_chooser): return
	_seed_chooser = SeedChooserOverlay.open_for_node(self, RunTimeEncounter.at_arrival(RunData, node), func(lo: Array[String]) -> void :
		RunData.set_battle_loadout(lo);get_tree().change_scene_to_file("res://scenes/game.tscn")
	)


func _on_event_resolved() -> void : RunData.complete_pending_node();_reload_map_and_ui()
func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED: SaveLifecycleHelper.on_app_background(get_tree(), "map")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not MobileViewportHelper.close_top_overlay_in(self): _on_back_pressed()
func _on_back_pressed() -> void :
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn");get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
