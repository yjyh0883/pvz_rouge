extends Control
class_name LevelSelectUI

## 《杀戮尖塔》式分支与汇合路线选择界面（含图例点击高亮筛选、跨关生命与余阳指示）

const NODE_SIZE := Vector2(82, 84)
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
var _spire_bar: Panel = null; var _brain_bar: Panel = null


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
	title_label.text = str(act_cfg["name"])
	title_label.add_theme_color_override("font_color", act_col)
	map_frame.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.13, 0.10, 0.06, 0.88), act_col.darkened(0.18)))
	if _spire_bar and is_instance_valid(_spire_bar): _spire_bar.queue_free()
	if _brain_bar and is_instance_valid(_brain_bar): _brain_bar.queue_free()
	map_container.offset_top = 88.0
	_spire_bar = TowerProgressBar.build_spire_progress(map_frame, {"compact": true, "position": Vector2(10, 8), "size": Vector2(816, 38), "current_act": RunData.current_act, "current_layer": RunData.get_current_layer(), "cleared_acts": RunData.cleared_acts, "global_floor": RunData.get_global_floor(), "total_floors": RunData.get_total_floors()})
	_brain_bar = MapBrainBanner.build_brain_banner(map_frame, {"position": Vector2(10, 50), "size": Vector2(816, 34), "brain_id": RunData.selected_brain_id, "hero_id": RunData.selected_hero_id, "brain_state": RunData.brain_state, "data_registry": DataRegistry})
	var h_name := BrainTraitCatalog.resolve_display_name(RunData.selected_brain_id, RunData.selected_hero_id, DataRegistry)
	var d_name := DifficultyConfig.get_tier_name(RunData.difficulty_id)
	var carry_txt := " · 余阳+%d" % RunData.carryover_sun if RunData.carryover_sun > 0 else ""
	layer_label.text = "【%s·%s】· ♥%d/%d · 车%d/5%s · 卡槽%d/12 · 💰%dG · 脑Lv.%d" % [
		h_name, d_name, RunData.run_lives, RunData.MAX_RUN_LIVES, 5 - RunData.damaged_mower_rows.size(), carry_txt,
		RunData.card_slots, RunData.gold, RunData.player_level
	]
	_build_legend_bar()
	_refresh_map_and_inspector()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")


func _build_legend_bar() -> void:
	for c in legend_bar.get_children():
		c.queue_free()
	var items := [
		[-1, "全部路线", Color(0.86, 0.80, 0.56)], [MapNode.NodeType.BATTLE, "普通", Color(0.28, 0.72, 0.30)],
		[MapNode.NodeType.ELITE, "精英", Color(0.92, 0.48, 0.14)], [MapNode.NodeType.EVENT, "奇遇", Color(0.62, 0.36, 0.88)],
		[MapNode.NodeType.SHOP, "补给", Color(0.90, 0.74, 0.16)], [MapNode.NodeType.TREASURE, "宝箱", Color(0.68, 0.84, 0.94)],
		[MapNode.NodeType.REST, "休整", Color(0.24, 0.64, 0.88)], [MapNode.NodeType.BOSS, "BOSS", Color(0.86, 0.16, 0.18)],
	]
	for item in items:
		var t_val := int(item[0]); var active := (filter_node_type == t_val); var c: Color = item[2]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(78 if t_val == -1 else 62, 26)
		btn.text = str(item[1]); btn.flat = false; btn.add_theme_font_size_override("font_size", 12)
		var sb := VisualAssets.make_wood_panel_style(c.darkened(0.45) if active else Color(0.14, 0.11, 0.07, 0.92), Color(1.0, 0.90, 0.25) if active else c)
		sb.set_border_width_all(2 if active else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)
		btn.pressed.connect(func() -> void:
			filter_node_type = -1 if (t_val != -1 and filter_node_type == t_val) else t_val
			_build_legend_bar(); _render_map()
		)
		legend_bar.add_child(btn)
	legend_bar.add_child(_make_card_lbl("  点击图例高亮节点 · 淡绿已走 亮绿当前 金可选", Vector2.ZERO, Vector2(236, 26), 11, HORIZONTAL_ALIGNMENT_RIGHT, Color(0.84, 0.82, 0.72)))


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
func _is_traversed_edge(a: MapNode, b: MapNode) -> bool:
	for i in range(RunData.path_history.size() - 1):
		if RunData.path_history[i] == a and RunData.path_history[i + 1] == b: return true
	return false


func _render_map() -> void:
	for layer_node in [path_lines_layer, nodes_layer]:
		for c in layer_node.get_children(): c.queue_free()
	node_buttons.clear()
	if map_data.is_empty(): return

	var total_layers := map_data.size()
	var cw := map_container.size.x if map_container.size.x > 0 else 820.0
	var ch := map_container.size.y if map_container.size.y > 0 else 562.0
	var step_x := (cw - 108.0) / float(maxi(1, total_layers - 1))
	var lane_step := (ch - 108.0) / float(maxi(1, MapGenerator.NUM_LANES - 1))

	var centers: Dictionary = {}
	for layer in range(total_layers):
		for node in map_data[layer]:
			var n: MapNode = node
			var cy := ch * 0.5 if (layer == 0 or layer == total_layers - 1) else (54.0 + float(n.row) * lane_step)
			centers[n] = Vector2(54.0 + float(layer) * step_x, cy)

	var current_node := RunData.get_current_map_node()
	for layer in range(total_layers - 1):
		for node in map_data[layer]:
			var src: MapNode = node
			for nxt in src.connected_nodes:
				if not centers.has(nxt): continue
				var dst: MapNode = nxt; var line := _make_bezier_edge(centers[src], centers[dst])
				if _is_traversed_edge(src, dst): line.default_color = Color(0.40, 0.66, 0.42, 0.62); line.width = 3.0
				elif src == current_node and dst.is_available: line.default_color = Color(1.0, 0.88, 0.24, 0.96); line.width = 4.2
				elif _downstream_of_inspected.has(src) and _downstream_of_inspected.has(dst): line.default_color = Color(0.36, 0.90, 1.0, 0.85); line.width = 3.2
				elif _reachable_from_current.has(src) and _reachable_from_current.has(dst): line.default_color = Color(0.88, 0.80, 0.62, 0.42); line.width = 2.2
				else: line.default_color = Color(0.50, 0.46, 0.40, 0.20); line.width = 1.6
				path_lines_layer.add_child(line)

	for layer in range(total_layers):
		for node in map_data[layer]:
			if node == current_node:
				CurrentNodeMarker.add_to(nodes_layer, centers[node], NODE_SIZE)
			var btn := _create_node_card(node, centers[node], node == current_node)
			nodes_layer.add_child(btn); node_buttons[node] = btn


func _make_bezier_edge(p0: Vector2, p1: Vector2) -> Line2D:
	var line := Line2D.new()
	var s := p0 + Vector2(NODE_SIZE.x * 0.46, 0.0)
	var e := p1 - Vector2(NODE_SIZE.x * 0.46, 0.0)
	var mid_x := (s.x + e.x) * 0.5
	var c1 := Vector2(mid_x, s.y); var c2 := Vector2(mid_x, e.y)
	for i in range(11):
		var t := float(i) / 10.0; var u := 1.0 - t
		line.add_point((u * u * u) * s + 3.0 * (u * u * t) * c1 + 3.0 * (u * t * t) * c2 + (t * t * t) * e)
	return line


func _create_node_card(node: MapNode, center: Vector2, is_current: bool) -> Button:
	var btn := Button.new()
	btn.size = NODE_SIZE; btn.custom_minimum_size = NODE_SIZE; btn.position = center - NODE_SIZE * 0.5; btn.flat = false
	var is_inspected := (node == _get_inspected_node()); var is_future := _reachable_from_current.has(node)
	var filter_hit := (filter_node_type == -1 or int(node.node_type) == filter_node_type)
	var bg := Color(0.18, 0.28, 0.14, 0.96) if is_current else (Color(0.24, 0.18, 0.08, 0.98) if node.is_available else (Color(0.14, 0.16, 0.13, 0.88) if node.is_visited else (Color(0.16, 0.12, 0.07, 0.92) if is_future else Color(0.11, 0.10, 0.09, 0.72))))
	var border := Color(1.0, 0.96, 0.40, 1.0) if (filter_node_type != -1 and filter_hit) else (Color(0.55, 1.0, 0.62, 1.0) if is_current else (Color(1.0, 0.88, 0.22, 1.0) if (node.is_available or is_inspected) else (node.get_type_color() if is_future else Color(0.38, 0.34, 0.28, 0.65))))
	var sb := VisualAssets.make_wood_panel_style(bg, border)
	sb.set_border_width_all(4 if (filter_node_type != -1 and filter_hit) else (5 if is_current else (3 if (node.is_available or is_inspected) else 2)))
	for st in ["normal", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, sb)
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(bg.lightened(0.10), Color(1.0, 0.94, 0.38, 1.0)))

	var icon := TextureRect.new()
	icon.position = Vector2(18, 14); icon.size = Vector2(46, 44); icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _get_node_icon(node)
	if node.is_combat_node() and node.zombie_preview.size() > 0:
		icon.modulate = ZombieTraits.get_base_tint(str(node.zombie_preview[0]["id"]), false, false)
	btn.add_child(icon)
	if node.is_combat_node():
		btn.add_child(_make_card_lbl(node.get_short_env_tag(), Vector2(3, 2), Vector2(44, 16), 10, HORIZONTAL_ALIGNMENT_LEFT, Color(0.75, 0.92, 1.0) if node.time_of_day == "night" else Color(1.0, 0.90, 0.55)))

	var badge := Panel.new(); badge.position = Vector2(5, 60); badge.size = Vector2(72, 20); badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_sb := StyleBoxFlat.new(); b_sb.bg_color = node.get_type_color().darkened(0.24); b_sb.set_corner_radius_all(4)
	badge.add_theme_stylebox_override("panel", b_sb)
	badge.add_child(_make_card_lbl(node.get_type_name(), Vector2.ZERO, badge.size, 11, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.98, 0.92)))
	btn.add_child(badge)

	if is_current or node.is_visited or node.is_available:
		var tag_t := "当前" if is_current else ("✓" if node.is_visited else "★")
		var tag_c := Color(0.45, 1.0, 0.45) if (is_current or node.is_visited) else Color(1.0, 0.90, 0.25)
		btn.add_child(_make_card_lbl(tag_t, Vector2(46, 2), Vector2(32, 16), 11 if is_current else 13, HORIZONTAL_ALIGNMENT_RIGHT, tag_c))
	if not filter_hit:
		btn.modulate = Color(0.42, 0.42, 0.42, 0.36)
	elif not is_future and not node.is_visited and not is_current:
		btn.modulate = Color(0.60, 0.58, 0.56, 0.72)
	btn.pressed.connect(_on_node_clicked.bind(node))
	btn.mouse_entered.connect(_on_node_hover_changed.bind(node, true))
	btn.mouse_exited.connect(_on_node_hover_changed.bind(node, false))
	return btn


func _make_card_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, align: int, col: Color) -> Label:
	var l := Label.new(); l.position = pos; l.size = sz; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.text = txt
	l.add_theme_font_size_override("font_size", fsz); l.add_theme_color_override("font_color", col)
	return l


func _get_node_icon(node: MapNode) -> Texture2D:
	if node.is_combat_node() and node.zombie_preview.size() > 0:
		return VisualAssets.get_zombie_portrait(str(node.zombie_preview[0]["id"]))
	match node.node_type:
		MapNode.NodeType.START: return VisualAssets.get_texture("res://assets/effects/sun/frame_00.png")
		MapNode.NodeType.EVENT:
			if node.event_id == "dave_slot_machine": return VisualAssets.get_texture("res://assets/ui/events/slot_machine_overlay.png")
			if node.event_id == "vase_breaker": return VisualAssets.get_texture("res://assets/ui/events/vase_mystery.png")
			return VisualAssets.get_texture("res://assets/ui/map_nodes/node_event_note.png")
		MapNode.NodeType.SHOP: return VisualAssets.get_texture("res://assets/ui/store/dave_car_node.png")
		MapNode.NodeType.TREASURE: return VisualAssets.get_texture("res://assets/ui/map_nodes/node_treasure_present.png")
		MapNode.NodeType.REST: return VisualAssets.get_texture("res://assets/ui/map_nodes/node_rest_garden.png")
		MapNode.NodeType.BOSS: return VisualAssets.get_texture("res://assets/ui/map_nodes/node_boss_trophy.png")
		_: return VisualAssets.get_zombie_portrait("basic")


func _on_node_hover_changed(node: MapNode, entering: bool) -> void:
	hovered_node = node if entering else null
	var target := _get_inspected_node()
	_downstream_of_inspected = _collect_reachable(target)
	if target != null:
		inspector_panel.inspect_node(target, target == RunData.get_current_map_node(), _reachable_from_current.has(target))


func _on_node_clicked(node: MapNode) -> void:
	if node.is_available and pinned_node == node:
		_launch_node(node); return
	pinned_node = node
	_refresh_map_and_inspector()


func _launch_node(node: MapNode) -> void:
	if node == null or not node.is_available:
		return
	Sfx.play("ui_click", 0.04); RunData.select_pending_node(node)
	match node.node_type:
		MapNode.NodeType.BATTLE, MapNode.NodeType.ELITE, MapNode.NodeType.BOSS:
			if _seed_chooser != null and is_instance_valid(_seed_chooser): return
			_seed_chooser = SeedChooserOverlay.open_for_node(self, node, func(lo: Array[String]) -> void:
				RunData.set_battle_loadout(lo)
				get_tree().change_scene_to_file("res://scenes/game.tscn")
			)
		MapNode.NodeType.SHOP:
			RunData.complete_pending_node(); RunData.last_wave_settlement = {}
			RunData.shop_discount_mult = 0.80; RunData.shop_offer_count = 5; RunData.free_rerolls = 1; RunData.shop_heal_used = false
			get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
		MapNode.NodeType.EVENT:
			_event_overlay.open_event(MapEventService.get_event(node.event_id))
		MapNode.NodeType.TREASURE:
			_event_overlay.open_event(MapEventService.get_treasure_event())
		MapNode.NodeType.REST:
			_event_overlay.open_event(MapEventService.get_rest_event(RunData))


func _on_event_resolved() -> void: RunData.complete_pending_node(); _reload_map_and_ui()
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
func _on_back_pressed() -> void:
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn"); get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
