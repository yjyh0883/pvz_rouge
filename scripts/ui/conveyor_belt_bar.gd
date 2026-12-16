extends Control
class_name ConveyorBeltBar

## 原版 PvZ 传送带顶栏（免费 0☀ 推送高阶植物、6帧履带滚动动画、点击或数字键部署）

const BELT_BACKDROP := "res://assets/ui/conveyor/belt_backdrop.png"
const BELT_FRAME_FMT := "res://assets/ui/conveyor/belt_frame_%d.png"
const MAX_BELT_CARDS := 8
const SPAWN_INTERVAL := 4.4
const CLASSIC_POOL := ["peashooter", "repeater", "snow_pea", "threepeater", "wallnut", "tall_nut", "cherry_bomb", "jalapeno", "potato_mine", "spikeweed", "fume_shroom", "starfruit", "chomper", "torchwood", "pumpkin", "squash", "melon_pult"]

var cards: Array[Dictionary] = []
var selected_index: int = -1
var _spawn_timer: float = SPAWN_INTERVAL
var _anim_idx: int = 0
var _anim_timer: float = 0.0
var _belt_tex: TextureRect = null
var _badge_lbl: Label = null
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
	_belt_tex.position = Vector2(8, 62); _belt_tex.size = Vector2(532, 16)
	_belt_tex.texture = VisualAssets.get_texture(BELT_FRAME_FMT % 0)
	_belt_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _belt_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_belt_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_belt_tex)

	_cards_host = Control.new()
	_cards_host.position = Vector2(8, 6); _cards_host.size = Vector2(532, 62)
	_cards_host.clip_contents = true; add_child(_cards_host)

	_badge_lbl = Label.new()
	_badge_lbl.position = Vector2(12, 62); _badge_lbl.size = Vector2(524, 18)
	_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_lbl.text = "传送带奇袭 · 0☀ 免费高阶补给"
	_badge_lbl.add_theme_font_size_override("font_size", 11)
	_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.45))
	_badge_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.04))
	_badge_lbl.add_theme_constant_override("outline_size", 3)
	_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_badge_lbl)


func activate_for_battle() -> void:
	deactivate()
	visible = true
	_spawn_timer = SPAWN_INTERVAL * 0.75
	for _i in range(3):
		spawn_random_card()


func deactivate() -> void:
	visible = false
	selected_index = -1
	for c in cards:
		var btn := c.get("btn") as Control
		if btn != null and is_instance_valid(btn): btn.queue_free()
	cards.clear()


func spawn_random_card(forced_pid: String = "") -> Dictionary:
	if cards.size() >= MAX_BELT_CARDS:
		return {}
	var pid := forced_pid if forced_pid != "" else _pick_conveyor_plant_id()
	var star := _resolve_conveyor_star(pid)
	var btn := Button.new()
	btn.size = Vector2(56, 58); btn.position = Vector2(526.0, 2.0)
	btn.flat = false
	var pd := DataRegistry.get_plant(pid)
	btn.tooltip_text = "%s (%d★ · 免费部署)" % [pd.plant_name if pd else pid, star]
	var ico := TextureRect.new(); ico.position = Vector2(6, 4); ico.size = Vector2(44, 38)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid)
	btn.add_child(ico)
	var sl := Label.new(); sl.position = Vector2(2, 41); sl.size = Vector2(52, 15)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sl.text = "%d★ 免费" % star; sl.add_theme_font_size_override("font_size", 10)
	sl.add_theme_color_override("font_color", StatPipeline.get_star_color(star)); btn.add_child(sl)
	var entry := {"plant_id": pid, "star": star, "exp": 0, "x": 526.0, "btn": btn}
	btn.pressed.connect(func() -> void:
		var idx := cards.find(entry)
		if idx >= 0: select_index(idx)
	)
	if _cards_host != null: _cards_host.add_child(btn)
	cards.append(entry)
	_refresh_styles()
	return entry


func _pick_conveyor_plant_id() -> String:
	var pool: Array[String] = []
	for s in RunData.deck:
		var pid := str((s as Dictionary).get("plant_id", ""))
		if pid != "" and not (pid in ["sunflower", "sun_shroom", "marigold", "imitater"]) and ResourceLoader.exists("res://scenes/plants/%s.tscn" % pid):
			pool.append(pid)
	for cid in CLASSIC_POOL:
		if ResourceLoader.exists("res://scenes/plants/%s.tscn" % cid):
			pool.append(cid)
	return pool[randi() % pool.size()] if not pool.is_empty() else "peashooter"


func _resolve_conveyor_star(pid: String) -> int:
	var base := 1
	for s in RunData.deck:
		if str((s as Dictionary).get("plant_id", "")) == pid:
			base = maxi(base, int((s as Dictionary).get("star", 1)))
	return mini(PlantGrowthService.MAX_TIER, base + (1 if randf() < 0.65 else 0))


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
		var bd := Color(1.0, 0.92, 0.28) if sel else Color(0.62, 0.50, 0.30, 0.9)
		var bg := Color(0.30, 0.26, 0.12, 0.98) if sel else Color(0.16, 0.14, 0.10, 0.92)
		var sb := VisualAssets.make_wood_panel_style(bg, bd)
		sb.set_border_width_all(3 if sel else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)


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
