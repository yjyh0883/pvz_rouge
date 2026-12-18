extends Control
class_name LevelSelectUI

## 《杀戮尖塔》式分支与汇合路线选择界面（含图例点击高亮筛选、跨关生命与余阳指示）

const CurrentNodeMarker := preload("res://scripts/ui/current_node_marker.gd")

var map_data: Array = []
var node_buttons: Dictionary = {}
var pinned_node: MapNode = null
var hovered_node: MapNode = null
var filter_node_type: int = -1
var _reachable_from_current: Dictionary = {}
var _downstream_of_inspected: Dictionary = {}
var _event_overlay: MapEventOverlay = null
var _seed_chooser: SeedChooserOverlay = null

@onready var header_panel: Panel = $HeaderPanel
@onready var title_label: Label = $HeaderPanel/TitleLabel
@onready var layer_label: Label = $HeaderPanel/LayerLabel
@onready var back_button: Button = $BackButton
@onready var keybind_button: Button = $KeybindButton
@onready var map_frame: Panel = $MapFrame
@onready var map_container: Control = $MapFrame/MapContainer
@onready var path_lines_layer: Control = $MapFrame/MapContainer/PathLinesLayer
@onready var nodes_layer: Control = $MapFrame/MapContainer/NodesLayer
@onready var legend_bar: HBoxContainer = $MapFrame/LegendBar
@onready var inspector_panel: MapNodeInspector = $InspectorPanel
var _spire_bar: Panel = null; var _brain_bar: Panel = null; var _post_battle: MapPostBattleController = null


func _ready() -> void:
	header_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.18, 0.12, 0.06, 0.92), Color(0.70, 0.50, 0.20, 1.0)))
	map_frame.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.13, 0.10, 0.06, 0.88), Color(0.56, 0.40, 0.18, 1.0)))
	VisualAssets.apply_stone_button_style(back_button)
	VisualAssets.apply_stone_button_style(keybind_button)
	VisualAssets.add_hover_pop(back_button, 1.05)
	VisualAssets.add_hover_pop(keybind_button, 1.05)
	back_button.pressed.connect(_on_back_pressed)
	keybind_button.pressed.connect(func() -> void: add_child(KeybindSettingsOverlay.new()))
	inspector_panel.launch_requested.connect(_launch_node)

	_event_overlay = MapEventOverlay.new()
	add_child(_event_overlay)
	_event_overlay.event_resolved.connect(_on_event_resolved)
	_post_battle = MapPostBattleController.new(); add_child(_post_battle); _post_battle.setup(self)
	Sfx.bgm("map"); _reload_map_and_ui()


func _reload_map_and_ui() -> void:
	map_data = RunData.ensure_map_initialized()
	var current_node := RunData.get_current_map_node()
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

	var act_cfg := TowerActConfig.get_act(RunData.current_act)
	var act_col: Color = act_cfg["accent_color"] as Color
	var boss_disp := BossRosterCatalog.resolve_boss_display(RunData.current_act, {}, RunMetaHelper.get_act_boss_id(RunData))
	var act_boss_name := str(boss_disp.get("boss_name", act_cfg["boss_name"]))
	title_label.text = str(act_cfg["name"])
	title_label.add_theme_color_override("font_color", act_col)
	map_frame.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.13, 0.10, 0.06, 0.88), act_col.darkened(0.18)))
	if _spire_bar and is_instance_valid(_spire_bar): _spire_bar.queue_free()
	if _brain_bar and is_instance_valid(_brain_bar): _brain_bar.queue_free()
	map_container.offset_top = 88.0
	_spire_bar = TowerProgressBar.build_spire_progress(map_frame, {"compact": true, "position": Vector2(10, 8), "size": Vector2(816, 38), "current_act": RunData.current_act, "current_layer": RunData.get_current_layer(), "cleared_acts": RunData.cleared_acts, "global_floor": RunData.get_global_floor(), "total_floors": RunData.get_total_floors(), "act_boss_name": act_boss_name})
	_brain_bar = MapBrainBanner.build_brain_banner(map_frame, {"position": Vector2(10, 50), "size": Vector2(816, 34), "brain_id": RunData.selected_brain_id, "hero_id": RunData.selected_hero_id, "brain_state": RunData.brain_state, "run_seed": RunData.run_seed, "boss_name": act_boss_name, "data_registry": DataRegistry})
	_build_legend_bar()
	_refresh_status_and_save()
	UnlockSlipHelper.try_announce_act_boss(self, RunData)
	if _post_battle: _post_battle.check_and_open()


func _refresh_status_and_save() -> void:
	var h_name := BrainTraitCatalog.resolve_display_name(RunData.selected_brain_id, RunData.selected_hero_id, DataRegistry)
	var d_name := DifficultyConfig.get_tier_name(RunData.difficulty_id)
	var carry_txt := " · 余阳+%d" % RunData.carryover_sun if RunData.carryover_sun > 0 else ""
	var max_hp := RunModifierHelper.get_max_lives(RunData)
	var max_m := maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(RunData).size())
	var ok_m := maxi(0, max_m - RunData.damaged_mower_rows.size())
	var asc := AscensionConfig.get_level(RunData)
	var m_id := RunMetaHelper.get_mode_id(RunData)
	var m_tag := ("·每日" if m_id == "daily" else ("·挑战" if m_id == "challenge" else "")) + (("·A%d" % asc) if asc > 0 else "")
	layer_label.text = "【%s·%s%s】· ♥%d/%d · 车%d/%d%s · 卡槽%d/%d · 💰%dG · 脑Lv.%d" % [h_name, d_name, m_tag, RunData.run_lives, max_hp, ok_m, max_m, carry_txt, RunData.card_slots, RunMetaHelper.get_card_slot_cap(RunData), RunData.gold, RunData.player_level]
	_refresh_map_and_inspector()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")


func _build_legend_bar() -> void:
	for c in legend_bar.get_children():
		c.queue_free()
	var items := [
		[-1, "全部路线", Color(0.86, 0.80, 0.56)], [MapNode.NodeType.BATTLE, "普通", Color(0.28, 0.72, 0.30)],
		[MapNode.NodeType.ELITE, "精英", Color(0.92, 0.48, 0.14)], [MapNode.NodeType.EVENT, "奇遇", Color(0.62, 0.36, 0.88)],
		[MapNode.NodeType.SHOP, "商店", Color(0.90, 0.74, 0.16)], [MapNode.NodeType.TREASURE, "宝箱", Color(0.68, 0.84, 0.94)],
		[MapNode.NodeType.REST, "休整", Color(0.24, 0.64, 0.88)], [MapNode.NodeType.BOSS, "BOSS", Color(0.86, 0.16, 0.18)],
	]
	for item in items:
		var t_val := int(item[0]); var active := (filter_node_type == t_val); var c: Color = item[2]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(74 if t_val == -1 else 72, 26)
		btn.text = str(item[1]); btn.flat = false; btn.add_theme_font_size_override("font_size", 12)
		if t_val != -1:
			btn.icon = MapPathRenderer.get_type_icon(t_val); btn.expand_icon = true
		var sb := VisualAssets.make_wood_panel_style(c.darkened(0.45) if active else Color(0.14, 0.11, 0.07, 0.92), Color(1.0, 0.90, 0.25) if active else c)
		sb.set_border_width_all(2 if active else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)
		btn.pressed.connect(func() -> void:
			filter_node_type = -1 if (t_val != -1 and filter_node_type == t_val) else t_val
			_build_legend_bar(); _render_map()
		)
		legend_bar.add_child(btn)
	legend_bar.add_child(_make_card_lbl("  绿实已走 · 金虚可选 · 灰暗偏离", Vector2.ZERO, Vector2(204, 26), 11, HORIZONTAL_ALIGNMENT_RIGHT, Color(0.84, 0.82, 0.72)))


func _get_inspected_node() -> MapNode: return hovered_node if hovered_node != null else pinned_node
func _refresh_map_and_inspector() -> void:
	var target := _get_inspected_node(); _downstream_of_inspected = _collect_reachable(target); _render_map()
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
var _cached_centers: Dictionary = {}


func _make_render_ctx() -> Dictionary:
	return {
		"current_node": RunData.get_current_map_node(),
		"inspected_node": _get_inspected_node(),
		"reachable": _reachable_from_current,
		"downstream": _downstream_of_inspected,
		"path_history": RunData.path_history,
		"filter_type": filter_node_type,
	}


func _render_map() -> void:
	for c in nodes_layer.get_children():
		c.queue_free()
	node_buttons.clear()
	if map_data.is_empty():
		return
	var cw := map_container.size.x if map_container.size.x > 0 else 820.0
	var ch := map_container.size.y if map_container.size.y > 0 else 486.0
	_cached_centers = MapPathRenderer.compute_node_centers(map_data, Vector2(cw, ch))
	var ctx := _make_render_ctx()
	var current_node: MapNode = ctx["current_node"] as MapNode
	MapPathRenderer.render_paths(path_lines_layer, map_data, _cached_centers, ctx)
	for layer in range(map_data.size()):
		for node in map_data[layer]:
			var n: MapNode = node
			var center: Vector2 = _cached_centers[n]
			if n == current_node:
				CurrentNodeMarker.add_to(nodes_layer, center, MapPathRenderer.get_node_size(n))
			var btn := MapPathRenderer.build_node_card(n, center, ctx)
			btn.pressed.connect(_on_node_clicked.bind(n))
			btn.mouse_entered.connect(_on_node_hover_changed.bind(n, true))
			btn.mouse_exited.connect(_on_node_hover_changed.bind(n, false))
			nodes_layer.add_child(btn)
			node_buttons[n] = btn


func _make_card_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, align: int, col: Color) -> Label:
	var l := Label.new(); l.position = pos; l.size = sz; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.text = txt
	l.add_theme_font_size_override("font_size", fsz); l.add_theme_color_override("font_color", col)
	return l


func _get_node_icon(node: MapNode) -> Texture2D:
	return MapPathRenderer.get_node_icon(node, true)


func _on_node_hover_changed(node: MapNode, entering: bool) -> void:
	hovered_node = node if entering else null
	var target := _get_inspected_node()
	_downstream_of_inspected = _collect_reachable(target)
	if not _cached_centers.is_empty():
		MapPathRenderer.render_paths(path_lines_layer, map_data, _cached_centers, _make_render_ctx())
	if target != null:
		inspector_panel.inspect_node(target, target == RunData.get_current_map_node(), _reachable_from_current.has(target))


func _on_node_clicked(node: MapNode) -> void:
	if node.is_available and pinned_node == node:
		_launch_node(node); return
	var cur := RunData.get_current_map_node()
	if node.is_available or node.is_visited or node == cur:
		pinned_node = node
	_refresh_map_and_inspector()


func _launch_node(node: MapNode) -> void:
	if node == null or not node.is_available: return
	Sfx.play("ui_click", 0.04); RunData.select_pending_node(node)
	match node.node_type:
		MapNode.NodeType.BOSS:
			BossNoteOverlay.open_for_boss(self, node, func() -> void: _open_battle_chooser(node))
		MapNode.NodeType.BATTLE, MapNode.NodeType.ELITE:
			if str(node.wave_mod.get("id", "")) == "conveyor": get_tree().change_scene_to_file("res://scenes/game.tscn")
			else: _open_battle_chooser(node)
		MapNode.NodeType.SHOP:
			RunData.complete_pending_node(); RunData.last_wave_settlement = {}
			RunData.shop_discount_mult = 1.0; RunData.shop_offer_count = 5; RunData.free_rerolls = maxi(1, RunData.free_rerolls) if AscensionConfig.has_free_shop_reroll(RunData) else 0; RunData.shop_heal_used = false
			get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
		MapNode.NodeType.EVENT:
			RunMetaHelper.mark_event_seen(RunData, node.event_id)
			_event_overlay.open_event(MapEventService.get_event_for_run(node.event_id, RunData))
		MapNode.NodeType.TREASURE: _event_overlay.open_event(MapEventService.get_treasure_event(RunData))
		MapNode.NodeType.REST: _event_overlay.open_event(MapEventService.get_rest_event(RunData))

func _open_battle_chooser(node: MapNode) -> void:
	if _seed_chooser != null and is_instance_valid(_seed_chooser): return
	_seed_chooser = SeedChooserOverlay.open_for_node(self, node, func(lo: Array[String]) -> void:
		RunData.set_battle_loadout(lo); get_tree().change_scene_to_file("res://scenes/game.tscn")
	)


func _on_event_resolved() -> void: RunData.complete_pending_node(); _reload_map_and_ui()
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
func _on_back_pressed() -> void:
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn"); get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
