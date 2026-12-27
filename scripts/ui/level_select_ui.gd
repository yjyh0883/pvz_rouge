extends Control
class_name LevelSelectUI



const CurrentNodeMarker: = preload("res://scripts/ui/current_node_marker.gd")
const MAP_FRAME_FULL_W: float = 1240.0
const MAP_FRAME_SPLIT_W: float = 844.0

var map_data: Array = []
var node_buttons: Dictionary = {}
var pinned_node: MapNode = null
var hovered_node: MapNode = null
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
@onready var run_dock: Panel = $MapFrame / RunDock
@onready var inspector_panel: MapNodeInspector = $InspectorPanel


func _ready() -> void :
	header_panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	map_frame.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Color(0.16, 0.12, 0.08, 0.94), Color(0.70, 0.50, 0.22, 0.96)))
	PauseMenu.apply_pvz_stone_button(back_button, Color(0.92, 1.0, 0.78), Color(1.0, 0.99, 0.76), true)
	PauseMenu.apply_pvz_stone_button(keybind_button, Color(0.92, 1.0, 0.78), Color(1.0, 0.99, 0.76), true)
	keybind_button.position = Vector2(1122, 18); keybind_button.size = Vector2(64, 40)
	keybind_button.text = "设置"; keybind_button.icon = null
	keybind_button.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	back_button.position = Vector2(1190, 18); back_button.size = Vector2(64, 40)
	back_button.text = "返回"
	back_button.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	title_label.add_theme_font_size_override("font_size", FontStyles.sz(22, 24, 26))
	FontStyles.apply_title(title_label)
	layer_label.offset_left = 540.0; layer_label.offset_right = 888.0
	layer_label.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 21))
	layer_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80))
	layer_label.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.95))
	layer_label.add_theme_constant_override("outline_size", 3)
	FontStyles.apply_title(layer_label)
	VisualAssets.add_hover_pop(back_button, 1.06)
	VisualAssets.add_hover_pop(keybind_button, 1.06)
	back_button.tooltip_text = ""
	keybind_button.tooltip_text = ""
	back_button.pressed.connect(_on_back_pressed)
	keybind_button.pressed.connect( func() -> void : MobileUiInspectHelper.open_map_settings(self))
	inspector_panel.launch_requested.connect(_launch_node)

	_event_overlay = MapEventOverlay.new()
	add_child(_event_overlay)
	_event_overlay.event_resolved.connect(_on_event_resolved)
	_post_battle = MapPostBattleController.new();add_child(_post_battle);_post_battle.setup(self)
	var has_unclosed_settlement: = not RunData.last_wave_settlement.is_empty() and not bool(RunData.last_wave_settlement.get("overlay_dismissed", false))
	Sfx.bgm("map", 0.65, has_unclosed_settlement and Sfx.is_jingle_playing())
	MapScrollHelper.setup(map_container, path_lines_layer, nodes_layer, _clear_pinned_node)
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
	pinned_node = null
	hovered_node = null
	_sync_inspector_layout()

	var act_cfg: = TowerActConfig.get_act(RunData.current_act)
	var act_col: Color = act_cfg["accent_color"] as Color
	var boss_disp: = BossRosterCatalog.resolve_boss_display(RunData.current_act, {}, RunMetaHelper.get_act_boss_id(RunData))
	var act_boss_name: = str(boss_disp.get("boss_name", act_cfg["boss_name"]))
	title_label.text = str(act_cfg["name"])
	title_label.add_theme_color_override("font_color", act_col.lightened(0.12))
	map_frame.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Color(0.16, 0.12, 0.08, 0.94), Color(0.70, 0.50, 0.22, 0.96)))

	MapChromeHelper.build_header_badges(header_panel, {
		"current_act": RunData.current_act, "current_layer": RunData.get_current_layer(), 
		"act_layers": map_data.size(), "cleared_acts": RunData.cleared_acts, 
		"global_floor": RunData.get_global_floor(), "total_floors": RunData.get_total_floors(), 
		"boss_name": act_boss_name, "brain_id": RunData.selected_brain_id, 
		"hero_id": RunData.selected_hero_id, "diff_name": DifficultyConfig.get_tier_name(RunData.difficulty_id), 
		"ascension": AscensionConfig.get_level(RunData), "run_seed": RunData.run_seed, 
		"brain_state": RunData.brain_state, "data_registry": DataRegistry, 
		"time_state": RunTimeService.get_state(RunData), 
		"player_level": RunData.player_level, "brain_cells": RunData.brain_cells, 
		"xp_needed": RunData.get_xp_for_next_level(), "pending_level_ups": RunData.pending_level_ups, 
	})
	MapChromeHelper.build_ending_seal_strip(map_frame)
	_refresh_run_dock()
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
	layer_label.text = "♥ %d/%d   车 %d/%d%s   💰 %dG" % [RunData.run_lives, max_hp, ok_m, max_m, carry_txt, RunData.gold]
	MapChromeHelper.build_level_exp_pill(header_panel, RunData.player_level, RunData.brain_cells, RunData.get_xp_for_next_level(), RunData.pending_level_ups)
	_refresh_run_dock()
	_refresh_map_and_inspector()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")


func _refresh_run_dock() -> void :
	MapRunDockHelper.build_dock(self, run_dock)


func _sync_inspector_layout() -> void :
	var show_insp: bool = (pinned_node != null)
	inspector_panel.visible = show_insp
	var fw: float = MAP_FRAME_SPLIT_W if show_insp else MAP_FRAME_FULL_W
	if not is_equal_approx(map_frame.size.x, fw):
		map_frame.size.x = fw
		map_container.size.x = fw - 16.0
		run_dock.size.x = fw - 16.0
		MapChromeHelper.build_ending_seal_strip(map_frame)


func _clear_pinned_node() -> void :
	if pinned_node == null:
		return
	pinned_node = null
	hovered_node = null
	_refresh_map_and_inspector()


func _get_inspected_node() -> MapNode: return hovered_node if hovered_node != null else pinned_node
func _refresh_map_and_inspector() -> void :
	_sync_inspector_layout()
	var target: = _get_inspected_node();_downstream_of_inspected = _collect_reachable(target);_render_map()
	if pinned_node != null and target != null:
		inspector_panel.inspect_node(target, target == RunData.get_current_map_node(), _reachable_from_current.has(target))
		if _cached_centers.has(pinned_node):
			var sc := MapScrollHelper.get_scroll(map_container)
			var nx: float = (_cached_centers[pinned_node] as Vector2).x
			if sc != null and (nx < sc.scroll_horizontal + 48.0 or nx > sc.scroll_horizontal + map_container.size.x - 48.0):
				MapScrollHelper.focus_on_x(map_container, nx)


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
		"filter_type": -1, 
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
	if pinned_node != null and target != null:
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
