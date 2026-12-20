extends Control
class_name ConveyorBeltBar

## 原版 PvZ 传送带顶栏（推送植物卡片、6帧履带滚动动画、点击或数字键部署）

const BELT_BACKDROP := "res://assets/ui/conveyor/belt_backdrop.png"
const BELT_FRAME_FMT := "res://assets/ui/conveyor/belt_frame_%d.png"
const PACKET_GREEN := "res://assets/ui/conveyor/packet_green.png"
const PACKET_PURPLE := "res://assets/ui/conveyor/packet_purple.png"
const MAX_BELT_CARDS := 8
const SPAWN_INTERVAL := 5.2

var cards: Array[Dictionary] = []
var selected_index: int = -1
var _recent_pids: Array[String] = []
var _spawn_timer: float = SPAWN_INTERVAL
var _anim_idx: int = 0
var _anim_timer: float = 0.0
var _belt_tex: TextureRect = null
var _cards_host: Control = null


func _init() -> void:
	name = "ConveyorBeltBar"
	position = Vector2(10.0, 6.0)
	size = Vector2(548.0, 84.0)
	visible = false


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var back := TextureRect.new()
	back.position = Vector2.ZERO; back.size = Vector2(548, 84)
	back.texture = VisualAssets.get_texture(BELT_BACKDROP)
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; back.stretch_mode = TextureRect.STRETCH_SCALE
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(back)

	_belt_tex = TextureRect.new()
	_belt_tex.position = Vector2(8, 66); _belt_tex.size = Vector2(532, 14)
	_belt_tex.texture = VisualAssets.get_texture(BELT_FRAME_FMT % 0)
	_belt_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _belt_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_belt_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_belt_tex)

	_cards_host = Control.new()
	_cards_host.position = Vector2(8, 4); _cards_host.size = Vector2(532, 62)
	_cards_host.clip_contents = true; add_child(_cards_host)


func activate_for_battle() -> void:
	deactivate()
	visible = true
	_spawn_timer = SPAWN_INTERVAL * 0.75
	var has_water := _grid_has_water()
	for i in range(3):
		var opener_id := ConveyorPoolHelper.pick_opening_plant_id(RunData, i, _recent_pids, has_water)
		spawn_random_card(opener_id)


func deactivate() -> void:
	visible = false
	selected_index = -1
	_recent_pids.clear()
	for c in cards:
		var btn := c.get("btn") as Control
		if btn != null and is_instance_valid(btn): btn.queue_free()
	cards.clear()


func spawn_random_card(forced_pid: String = "") -> Dictionary:
	if cards.size() >= MAX_BELT_CARDS:
		return {}
	var pid := forced_pid if forced_pid != "" else ConveyorPoolHelper.pick_plant_id(RunData, _recent_pids, _grid_has_water())
	var star := ConveyorPoolHelper.resolve_star(RunData, pid, cards)
	_recent_pids.append(pid)
	if _recent_pids.size() > 6:
		_recent_pids.remove_at(0)
	var btn := Button.new()
	btn.size = Vector2(54, 60); btn.position = Vector2(526.0, 2.0)
	btn.flat = true; btn.focus_mode = Control.FOCUS_NONE
	var esb := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, esb)
	var pd := DataRegistry.get_plant(pid)
	var pname := pd.plant_name if pd else pid
	btn.tooltip_text = ("%s (%d阶)" % [pname, star]) if star >= 2 else pname
	var frame := TextureRect.new(); frame.name = "PacketFrame"
	frame.position = Vector2.ZERO; frame.size = Vector2(54, 60)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = VisualAssets.get_texture(PACKET_PURPLE if (pd != null and CellSlotHelper.is_upgrade_card(pd)) else PACKET_GREEN)
	btn.add_child(frame)
	var ico := TextureRect.new(); ico.name = "PlantIcon"
	ico.position = Vector2(6, 11); ico.size = Vector2(42, 41)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid)
	btn.add_child(ico)
	var sel_ring := Panel.new(); sel_ring.name = "SelectRing"
	sel_ring.position = Vector2.ZERO; sel_ring.size = Vector2(54, 60)
	sel_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; sel_ring.visible = false
	var rsb := StyleBoxFlat.new(); rsb.bg_color = Color(1.0, 0.96, 0.55, 0.08)
	rsb.border_color = Color(1.0, 0.91, 0.22, 1.0); rsb.set_border_width_all(3); rsb.set_corner_radius_all(4)
	sel_ring.add_theme_stylebox_override("panel", rsb); btn.add_child(sel_ring)
	if star >= 2:
		var sl := Label.new(); sl.position = Vector2(2, 42); sl.size = Vector2(47, 13)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl.text = "%d阶" % star; sl.add_theme_font_size_override("font_size", 9)
		sl.add_theme_constant_override("outline_size", 3); sl.add_theme_constant_override("shadow_offset_x", 0); sl.add_theme_constant_override("shadow_offset_y", 0)
		sl.add_theme_color_override("font_color", StatPipeline.get_star_color(star)); btn.add_child(sl)
	var entry := {"plant_id": pid, "star": star, "exp": 0, "x": 526.0, "btn": btn}
	btn.mouse_entered.connect(func() -> void:
		if cards.find(entry) != selected_index: btn.modulate = Color(1.08, 1.08, 1.03)
	)
	btn.mouse_exited.connect(func() -> void:
		if cards.find(entry) != selected_index: btn.modulate = Color.WHITE
	)
	btn.pressed.connect(func() -> void:
		var idx := cards.find(entry)
		if idx >= 0: select_index(idx)
	)
	if _cards_host != null: _cards_host.add_child(btn)
	cards.append(entry)
	_refresh_styles()
	return entry


func _grid_has_water() -> bool:
	var hud := get_parent()
	var gm: Node = hud.get("game_manager") as Node if hud != null else null
	var grid: Node = gm.get("grid_manager") as Node if gm != null else null
	if grid == null or not (grid.get("cells") is Array):
		return false
	for cv in (grid.get("cells") as Array):
		if cv is Cell and (cv as Cell).terrain_type == TerrainRule.TerrainType.WATER:
			return true
	return false


func select_index(idx: int) -> void:
	if idx < 0 or idx >= cards.size(): return
	var hud := get_parent()
	if hud != null and hud.has_method("set_shovel_active"): hud.call("set_shovel_active", false)
	var gm: Node = hud.get("game_manager") as Node if hud != null else null
	if gm != null:
		gm.set("is_shovel_mode", false)
		var tc: Node = gm.get("tactical_controller") as Node
		var zc: Node = gm.get("zen_tool_controller") as Node
		if tc != null: tc.call("cancel_modes")
		if zc != null: zc.call("cancel_tool")
	selected_index = -1 if selected_index == idx else idx
	Sfx.play("seed_lift", 0.04)
	_refresh_styles()


func clear_selection() -> void:
	selected_index = -1
	_refresh_styles()


func get_selected_entry() -> Dictionary:
	return cards[selected_index] if (selected_index >= 0 and selected_index < cards.size()) else {}


func try_place_selected(gm: GameManager, grid_pos: Vector2i) -> bool:
	if gm == null or selected_index < 0 or selected_index >= cards.size(): return false
	var entry: Dictionary = cards[selected_index]
	var pid := str(entry["plant_id"]); var star := int(entry["star"])
	var pd := DataRegistry.get_plant(pid); var cell := gm.grid_manager.get_cell(grid_pos.y, grid_pos.x)
	if pd == null or cell == null: return false
	if not cell.can_place_plant(pd):
		if gm.hud: gm.hud.show_toast(CellSlotHelper.get_placement_reject_reason(cell, pd), Color(1.0, 0.42, 0.36))
		return false
	var eco := gm.environment_controller.can_place_plant_eco(grid_pos.y, grid_pos.x, pd) if gm.environment_controller else {"ok": true}
	if not bool(eco.get("ok", true)):
		if gm.hud: gm.hud.show_toast(str(eco.get("reason", "土壤积水过深！")), Color(1.0, 0.42, 0.36))
		return false
	var cap := BrainTraitService.can_place_more_plants(gm, pd)
	if not bool(cap["ok"]):
		if gm.hud: gm.hud.show_toast(str(cap["reason"]), Color(1.0, 0.42, 0.36))
		return false
	var p_path := "res://scenes/plants/%s.tscn" % pid
	var ps := load(p_path) as PackedScene
	if ps == null: return false
	var was_occ := cell.is_occupied
	var plant := ps.instantiate() as PlantBase
	plant.set_meta("from_conveyor", true)
	plant.setup(pd, star, cell.terrain_type, 0)
	if not gm.grid_manager.place_plant(plant, grid_pos.y, grid_pos.x):
		plant.queue_free(); return false
	gm.add_child(plant); RunData.total_plants_placed += 1
	if plant.has_method("on_carrier_placed"): plant.call("on_carrier_placed", gm, was_occ)
	cell.on_plant_freshly_placed(gm)
	if gm.brain_runtime: gm.brain_runtime.on_plant_placed(plant, grid_pos, 0)
	var wpos := gm.grid_manager.grid_to_world(grid_pos.y, grid_pos.x)
	FeedbackFX.spawn_ring_burst(gm, wpos, Color(0.55, 1.0, 0.45, 0.90), 46.0, 0.25)
	FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0, -24), "传送带部署!", Color(0.65, 1.0, 0.65), 14)
	var btn := entry.get("btn") as Control
	if btn != null and is_instance_valid(btn): btn.queue_free()
	cards.remove_at(selected_index)
	selected_index = -1
	_refresh_styles()
	return true


func _refresh_styles() -> void:
	for i in range(cards.size()):
		var b := cards[i].get("btn") as Button
		if b == null: continue
		var sel := (i == selected_index)
		b.position.y = 0.0 if sel else 2.0
		b.modulate = Color(1.12, 1.12, 1.02) if sel else Color.WHITE
		var sr := b.get_node_or_null("SelectRing") as Control
		if sr != null: sr.visible = sel


func _process(delta: float) -> void:
	if not visible: return
	_anim_timer += delta
	if _anim_timer >= 0.09:
		_anim_timer = 0.0; _anim_idx = (_anim_idx + 1) % 6
		if _belt_tex: _belt_tex.texture = VisualAssets.get_texture(BELT_FRAME_FMT % _anim_idx)
	for i in range(cards.size()):
		var target_x := 10.0 + float(i) * 63.0
		var cur_x := float(cards[i]["x"])
		cur_x = move_toward(cur_x, target_x, 190.0 * delta)
		cards[i]["x"] = cur_x
		var b := cards[i].get("btn") as Control
		if b != null: b.position.x = cur_x
	if cards.size() < MAX_BELT_CARDS:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = SPAWN_INTERVAL
			spawn_random_card()
