extends Control
class_name LevelSelectUI

const CurrentNodeMarker: GDScript = preload("res://scripts/ui/current_node_marker.gd")
const MAP_FRAME_FULL_W: float = 1240.0
const MAP_FRAME_SPLIT_W: float = 844.0
const DESKTOP_DBLCLICK_MS: int = 350

var map_data: Array = []
var node_buttons: Dictionary = {}
var pinned_node: MapNode = null
var preview_node: MapNode = null
var hovered_node: MapNode = null
var active_filter_type: int = -1
var _reachable_from_current: Dictionary = {}
var _downstream_of_inspected: Dictionary = {}
var _scout_prefix: Dictionary = {}
var _corridor_nodes: Dictionary = {}
var _use_scout_corridor: bool = false
var _cached_centers: Dictionary = {}
var _built_canvas_size: Vector2 = Vector2.ZERO
var _built_mobile_flag: bool = false
var _last_click_node: MapNode = null
var _last_click_ms: int = 0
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


func _ready() -> void:
	header_panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	map_frame.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Color(0.16, 0.12, 0.08, 0.94), Color(0.70, 0.50, 0.22, 0.96)))
	PauseMenu.apply_pvz_stone_button(back_button, Color(0.92, 1.0, 0.78), Color(1.0, 0.99, 0.76), true)
	PauseMenu.apply_pvz_stone_button(keybind_button, Color(0.92, 1.0, 0.78), Color(1.0, 0.99, 0.76), true)
	keybind_button.text = "设置"; keybind_button.icon = null; back_button.text = "返回"
	keybind_button.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	back_button.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	title_label.add_theme_font_size_override("font_size", FontStyles.sz(22, 24, 26))
	FontStyles.apply_title(title_label); FontStyles.apply_title(layer_label)
	layer_label.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 21))
	layer_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80))
	layer_label.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.95))
	layer_label.add_theme_constant_override("outline_size", 3)
	if not PlatformProfile.is_touch_ui():
		VisualAssets.add_hover_pop(back_button, 1.06); VisualAssets.add_hover_pop(keybind_button, 1.06)
	back_button.tooltip_text = ""; keybind_button.tooltip_text = ""
	back_button.pressed.connect(_on_back_pressed)
	keybind_button.pressed.connect(func() -> void: MobileUiInspectHelper.open_map_settings(self))
	inspector_panel.launch_requested.connect(_launch_node)
	inspector_panel.close_requested.connect(_on_inspector_close_requested)
	inspector_panel.return_to_pinned_requested.connect(_clear_preview_node)
	_event_overlay = MapEventOverlay.new(); add_child(_event_overlay); _event_overlay.event_resolved.connect(_on_event_resolved)
	_post_battle = MapPostBattleController.new(); add_child(_post_battle); _post_battle.setup(self)
	var has_unclosed: bool = not RunData.last_wave_settlement.is_empty() and not bool(RunData.last_wave_settlement.get("overlay_dismissed", false))
	Sfx.bgm("map", 0.65, has_unclosed and Sfx.is_jingle_playing())
	MapScrollHelper.setup(map_container, path_lines_layer, nodes_layer, _on_map_blank_tapped, _on_map_scrolled)
	MapNavOverlayHelper.ensure_overlay(self, _jump_to_current, _jump_to_boss, _on_filter_selected)
	add_to_group("mvh_font_refresh")
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized): vp.size_changed.connect(_on_viewport_resized)
	_reload_map_and_ui()
	var curse_banner: Dictionary = BossCurseService.get_last_boss_curse_banner(RunData)
	if not curse_banner.is_empty():
		var curse: ItemData = DataRegistry.get_item(str(curse_banner.get("curse_id", "")))
		FeedbackFX.spawn_buff_banner(self, "Boss 临终诅咒", curse.item_name if curse != null else "本幕僵尸生命 +10%", Color("bc80e8"), VisualAssets.get_texture(curse.icon_path) if curse != null else null)
		BossCurseService.clear_last_boss_curse_banner(RunData)


func on_display_adapt_changed() -> void: _on_viewport_resized()
func _on_map_scrolled() -> void: MapNavOverlayHelper.sync_overlay(self)
func _on_viewport_resized() -> void:
	if not is_inside_tree(): return
	MapLayoutAndChromeHelper.apply_stage_layout(self, pinned_node != null or preview_node != null)
	_refresh_map_visuals()


func _reload_map_and_ui() -> void:
	_auto_scroll_pending = true; map_data = RunData.ensure_map_initialized()
	var current_node: MapNode = RunData.get_current_map_node()
	for layer: int in range(map_data.size()):
		for node_v in (map_data[layer] as Array):
			var n: MapNode = node_v as MapNode
			n.is_available = (current_node != null and (n in current_node.connected_nodes) and not n.is_visited)
	_reachable_from_current = MapRouteGraphHelper.collect_reachable(current_node)
	pinned_node = null; preview_node = null; hovered_node = null; active_filter_type = -1; _last_click_node = null
	MapLayoutAndChromeHelper.close_header_popover(self); MapNavOverlayHelper.close_filter_popover(self)
	_sync_inspector_layout()
	var act_cfg: Dictionary = TowerActConfig.get_act(RunData.current_act)
	var boss_disp: Dictionary = BossRosterCatalog.resolve_boss_display(RunData.current_act, {}, RunMetaHelper.get_act_boss_id(RunData))
	title_label.text = str(act_cfg["name"])
	title_label.add_theme_color_override("font_color", (act_cfg["accent_color"] as Color).lightened(0.12))
	map_frame.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Color(0.16, 0.12, 0.08, 0.94), Color(0.70, 0.50, 0.22, 0.96)))
	MapChromeHelper.build_header_badges(header_panel, MapInteractionHelper.build_header_opts(self, act_cfg, boss_disp))
	MapLayoutAndChromeHelper.apply_stage_layout(self, false)
	_refresh_status_and_save(true)
	var mg_ban: Dictionary = MinigameCatalog.consume_result_banner(RunData)
	if not mg_ban.is_empty():
		var mg_col: Color = Color(0.55, 1.0, 0.56) if bool(mg_ban.get("won", false)) else Color(0.95, 0.8, 0.45)
		FeedbackFX.spawn_buff_banner(self, str(mg_ban.get("title", "小游戏")), str(mg_ban.get("detail", "")), mg_col, VisualAssets.get_texture("res://assets/ui/icon_gift.png"))
	var u_slips: Array = UnlockService.consume_pending_slips()
	if not u_slips.is_empty(): UnlockSlipHelper.show_custom_slips(self, u_slips)
	if _post_battle: _post_battle.check_and_open()


func _refresh_status_and_save(rebuild_map: bool = false) -> void:
	var carry_txt: String = " ☀+%d" % RunData.carryover_sun if RunData.carryover_sun > 0 else ""
	var max_m: int = maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(RunData).size())
	var ok_m: int = maxi(0, max_m - RunData.damaged_mower_rows.size())
	layer_label.text = "♥ %d/%d   车 %d/%d%s   💰 %dG" % [RunData.run_lives, RunModifierHelper.get_max_lives(RunData), ok_m, max_m, carry_txt, RunData.gold]
	MapChromeHelper.build_level_exp_pill(header_panel, RunData.player_level, RunData.brain_cells, RunData.get_xp_for_next_level(), RunData.pending_level_ups)
	MapLayoutAndChromeHelper.apply_stage_layout(self, pinned_node != null or preview_node != null)
	_refresh_run_dock()
	if rebuild_map or node_buttons.is_empty(): _render_map()
	_refresh_map_and_inspector(false)
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")


func _refresh_run_dock() -> void: MapRunDockHelper.build_dock(self, run_dock)
func _get_inspected_node() -> MapNode: return preview_node if preview_node != null else (hovered_node if hovered_node != null else pinned_node)
func _get_node_icon(node: MapNode) -> Texture2D: return MapPathRenderer.get_node_icon(node, true)
func _on_inspector_close_requested() -> void: _clear_pinned_node()
func _on_event_resolved() -> void: RunData.complete_pending_node(); _reload_map_and_ui()
func _on_back_pressed() -> void: RunSaveService.save_run(RunData, "res://scenes/level_select.tscn"); get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _sync_inspector_layout() -> void:
	var show_insp: bool = (pinned_node != null or preview_node != null)
	var was_visible: bool = inspector_panel.visible
	inspector_panel.visible = show_insp
	var metrics: Dictionary = MapLayoutAndChromeHelper.apply_stage_layout(self, show_insp)
	if show_insp and not was_visible: MapLayoutAndChromeHelper.animate_inspector_open(inspector_panel, float(metrics["insp_x"]))


func _on_map_blank_tapped() -> void:
	if MapLayoutAndChromeHelper.close_header_popover(self): return
	if MapNavOverlayHelper.close_filter_popover(self): return
	if preview_node != null: _clear_preview_node()
	else: _clear_pinned_node()


func _clear_preview_node() -> void:
	if preview_node == null: return
	preview_node = null; _refresh_map_and_inspector(false)


func _clear_pinned_node() -> void:
	if pinned_node == null and preview_node == null: return
	pinned_node = null; preview_node = null; hovered_node = null; _last_click_node = null
	_refresh_map_and_inspector(false)


func _on_filter_selected(ftype: int) -> void:
	MapLayoutAndChromeHelper.close_header_popover(self); active_filter_type = ftype; _refresh_map_visuals()


func _jump_to_current() -> void:
	var cur: MapNode = RunData.get_current_map_node()
	if cur != null and _cached_centers.has(cur): MapScrollHelper.focus_on_x(map_container, (_cached_centers[cur] as Vector2).x, true, 0.28)


func _jump_to_boss() -> void:
	var boss: MapNode = MapNavOverlayHelper.find_boss_node(map_data)
	if boss != null and _cached_centers.has(boss): MapScrollHelper.focus_on_x(map_container, (_cached_centers[boss] as Vector2).x, true, 0.72)


func _apply_highlight_state() -> void:
	var st: Dictionary = MapInteractionHelper.compute_highlight_state(self)
	_scout_prefix = st["prefix"] as Dictionary; _downstream_of_inspected = st["downstream"] as Dictionary
	_corridor_nodes = st["corridor"] as Dictionary; _use_scout_corridor = bool(st["use_scout"])


func _render_map() -> void:
	for c: Node in nodes_layer.get_children():
		nodes_layer.remove_child(c); c.queue_free()
	node_buttons.clear()
	if map_data.is_empty(): return
	MapScrollHelper.sync_scroll_mode(map_container)
	var view_sz: Vector2 = Vector2(map_container.size.x if map_container.size.x > 0.0 else 828.0, map_container.size.y if map_container.size.y > 0.0 else 568.0)
	var canvas_sz: Vector2 = MapPathRenderer.compute_canvas_size(map_data, view_sz)
	MapScrollHelper.resize_canvas(map_container, canvas_sz)
	_cached_centers = MapPathRenderer.compute_node_centers(map_data, canvas_sz)
	_built_canvas_size = canvas_sz; _built_mobile_flag = PlatformProfile.is_mobile()
	_apply_highlight_state()
	var ctx: Dictionary = MapInteractionHelper.make_render_ctx(self)
	var current_node: MapNode = ctx["current_node"] as MapNode
	MapPathRenderer.render_paths(path_lines_layer, map_data, _cached_centers, ctx)
	for layer: int in range(map_data.size()):
		for node_v in (map_data[layer] as Array):
			var n: MapNode = node_v as MapNode
			var center: Vector2 = _cached_centers[n]
			if n == current_node: CurrentNodeMarker.add_to(nodes_layer, center, MapPathRenderer.get_node_size(n))
			var btn: Button = MapPathRenderer.build_node_card(n, center, ctx)
			btn.pressed.connect(_on_node_clicked.bind(n))
			btn.mouse_entered.connect(_on_node_hover_changed.bind(n, true))
			btn.mouse_exited.connect(_on_node_hover_changed.bind(n, false))
			nodes_layer.add_child(btn); node_buttons[n] = btn
	if _auto_scroll_pending and current_node != null and _cached_centers.has(current_node):
		_auto_scroll_pending = false
		MapScrollHelper.focus_on_x(map_container, (_cached_centers[current_node] as Vector2).x, false, 0.28)
	MapNavOverlayHelper.sync_overlay(self)


func _refresh_map_visuals() -> void:
	if map_data.is_empty(): return
	if node_buttons.is_empty() or _built_mobile_flag != PlatformProfile.is_mobile(): _render_map(); return
	var view_sz: Vector2 = Vector2(map_container.size.x if map_container.size.x > 0.0 else 828.0, map_container.size.y if map_container.size.y > 0.0 else 568.0)
	var canvas_sz: Vector2 = MapPathRenderer.compute_canvas_size(map_data, view_sz)
	if not canvas_sz.is_equal_approx(_built_canvas_size):
		MapScrollHelper.resize_canvas(map_container, canvas_sz)
		_cached_centers = MapPathRenderer.compute_node_centers(map_data, canvas_sz); _built_canvas_size = canvas_sz
		MapNodeVisualHelper.reposition_nodes(nodes_layer, node_buttons, _cached_centers, RunData.get_current_map_node(), CurrentNodeMarker)
	_apply_highlight_state()
	var ctx: Dictionary = MapInteractionHelper.make_render_ctx(self)
	MapPathRenderer.render_paths(path_lines_layer, map_data, _cached_centers, ctx)
	MapPathRenderer.apply_hover_dimming(node_buttons, ctx)
	MapNavOverlayHelper.sync_overlay(self)


func _refresh_map_and_inspector(ensure_visible: bool = false) -> void:
	_sync_inspector_layout(); _refresh_map_visuals()
	var cur: MapNode = RunData.get_current_map_node(); var target: MapNode = _get_inspected_node()
	if (pinned_node != null or preview_node != null) and target != null:
		var is_reach: bool = _reachable_from_current.has(target)
		inspector_panel.inspect_node(target, target == cur, is_reach, MapInteractionHelper.build_inspect_opts(self, target, cur, is_reach))
		if ensure_visible and _cached_centers.has(target):
			MapScrollHelper.ensure_x_visible(map_container, (_cached_centers[target] as Vector2).x, true)


func _on_node_hover_changed(node: MapNode, entering: bool) -> void:
	if PlatformProfile.is_touch_ui(): return
	hovered_node = node if entering else null; _refresh_map_visuals()
	var target: MapNode = _get_inspected_node()
	if (pinned_node != null or preview_node != null) and target != null:
		var cur: MapNode = RunData.get_current_map_node()
		inspector_panel.inspect_node(target, target == cur, _reachable_from_current.has(target), MapInteractionHelper.build_inspect_opts(self, target, cur, _reachable_from_current.has(target)))


func _on_node_clicked(node: MapNode) -> void:
	if node == null: return
	MapLayoutAndChromeHelper.close_header_popover(self); MapNavOverlayHelper.close_filter_popover(self)
	var btn: Control = node_buttons.get(node, null) as Control; var cur: MapNode = RunData.get_current_map_node()
	if node.is_available:
		var now_ms: int = Time.get_ticks_msec()
		if not PlatformProfile.is_touch_ui() and preview_node == null and pinned_node == node and _last_click_node == node and (now_ms - _last_click_ms) <= DESKTOP_DBLCLICK_MS:
			_last_click_node = null; _launch_node(node); return
		_last_click_node = node; _last_click_ms = now_ms; preview_node = null; pinned_node = node
		Sfx.play("ui_click", 0.04); MapNodeVisualHelper.play_tap_bounce(btn, false)
	elif node.is_visited or node == cur:
		_last_click_node = null; preview_node = null; pinned_node = node
		Sfx.play("ui_click", 0.04); MapNodeVisualHelper.play_tap_bounce(btn, false)
	else:
		_last_click_node = null; preview_node = node
		Sfx.play("ui_click", 0.04); MapNodeVisualHelper.play_tap_bounce(btn, true)
	_refresh_map_and_inspector(true)


func _launch_node(node: MapNode) -> void:
	if node == null or not node.is_available: return
	Sfx.play("ui_click", 0.04); RunData.select_pending_node(node)
	match node.node_type:
		MapNode.NodeType.BOSS: BossNoteOverlay.open_for_boss(self, node, func() -> void: _open_battle_chooser(node))
		MapNode.NodeType.BATTLE, MapNode.NodeType.ELITE: _open_battle_chooser(node)
		MapNode.NodeType.SHOP:
			RunData.complete_pending_node(); RunData.last_wave_settlement = {}
			RunData.shop_discount_mult = 1.0; RunData.shop_offer_count = 5
			RunData.free_rerolls = maxi(1, RunData.free_rerolls) if AscensionConfig.has_free_shop_reroll(RunData) else 0
			RunData.shop_heal_used = false; get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
		MapNode.NodeType.EVENT: RunMetaHelper.mark_event_seen(RunData, node.event_id); _event_overlay.open_event(MapEventService.get_event_for_run(node.event_id, RunData))
		MapNode.NodeType.TREASURE: _event_overlay.open_event(MapEventService.get_treasure_event(RunData))
		MapNode.NodeType.REST: CampRestOverlay.open(self, RunData, _on_event_resolved, false)


func _open_battle_chooser(node: MapNode) -> void:
	if _seed_chooser != null and is_instance_valid(_seed_chooser): return
	_seed_chooser = SeedChooserOverlay.open_for_node(self, RunTimeEncounter.at_arrival(RunData, node), func(lo: Array[String]) -> void:
		RunData.set_battle_loadout(lo); get_tree().change_scene_to_file("res://scenes/game.tscn")
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED: SaveLifecycleHelper.on_app_background(get_tree(), "map")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST: MapInteractionHelper.handle_back_request(self)
