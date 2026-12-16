extends Control
class_name HeroSelectUI

## 初始选择界面：左侧 10 套大脑倾向 + 右侧统一金币与稀有度分层戴夫开局补给台

var selected_theme_id: String = "day_frontyard"
var selected_brain_id: String = "ocd"
var selected_plants: Array[String] = ["sunflower", "snow_pea", "ice_shroom"]
var selected_difficulty_id: String = "normal"
var selected_rarity_filter: String = "all"
var brain_cards: Dictionary = {}
var diff_buttons: Dictionary = {}

var _detail_panel: Panel = null
var _slots_panel: Panel = null
var _pool_panel: Panel = null
var _rarity_bar: HBoxContainer = null
var _pool_grid: GridContainer = null

@onready var header_panel: Panel = $HeaderPanel
@onready var difficulty_panel: Panel = $DifficultyPanel
@onready var diff_buttons_box: HBoxContainer = $DifficultyPanel/DiffButtons
@onready var diff_desc_label: Label = $DifficultyPanel/DiffDesc
@onready var heroes_container: GridContainer = $HeroesContainer
@onready var back_button: Button = $BackButton
@onready var summary_panel: Panel = $SummaryPanel
@onready var summary_label: Label = $SummaryPanel/SummaryLabel
@onready var start_run_button: Button = $StartRunButton


func _ready() -> void:
	var base_world := WorldDLCRegistry.get_base_world()
	if base_world != null and base_world.theme_id != "":
		selected_theme_id = base_world.theme_id

	header_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.20, 0.13, 0.06, 0.92), Color(0.72, 0.52, 0.20, 1.0)))
	difficulty_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.92), Color(0.58, 0.42, 0.18, 0.95)))
	summary_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.90), Color(0.54, 0.38, 0.16, 1.0)))
	VisualAssets.apply_stone_button_style(back_button)
	VisualAssets.apply_cta_button_style(start_run_button)
	VisualAssets.add_hover_pop(back_button, 1.05)
	VisualAssets.add_hover_pop(start_run_button, 1.05)

	back_button.pressed.connect(_on_back_pressed)
	start_run_button.pressed.connect(_on_start_pressed)
	_add_almanac_button()

	_ensure_right_panels()
	_build_difficulty_buttons()
	_build_brain_cards()
	_apply_recommended_for_brain(selected_brain_id)
	_refresh_selection()
	Sfx.bgm("menu")


func _ensure_right_panels() -> void:
	_detail_panel = Panel.new(); _detail_panel.position = Vector2(662, 128); _detail_panel.size = Vector2(590, 144)
	_detail_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.94), Color(0.68, 0.48, 0.20, 1.0)))
	add_child(_detail_panel)

	_slots_panel = Panel.new(); _slots_panel.position = Vector2(662, 278); _slots_panel.size = Vector2(590, 116)
	_slots_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.94), Color(0.58, 0.42, 0.18, 0.95)))
	add_child(_slots_panel)

	_pool_panel = Panel.new(); _pool_panel.position = Vector2(662, 400); _pool_panel.size = Vector2(590, 204)
	_pool_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.10, 0.06, 0.94), Color(0.54, 0.38, 0.16, 0.95)))
	add_child(_pool_panel)

	_rarity_bar = HBoxContainer.new()
	_rarity_bar.position = Vector2(10, 7); _rarity_bar.size = Vector2(570, 26)
	_rarity_bar.add_theme_constant_override("separation", 5)
	_pool_panel.add_child(_rarity_bar)

	var pool_scroll := ScrollContainer.new()
	pool_scroll.position = Vector2(10, 38); pool_scroll.size = Vector2(570, 158)
	pool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pool_panel.add_child(pool_scroll)

	_pool_grid = GridContainer.new()
	_pool_grid.columns = 5
	_pool_grid.add_theme_constant_override("h_separation", 7)
	_pool_grid.add_theme_constant_override("v_separation", 6)
	pool_scroll.add_child(_pool_grid)


func _add_almanac_button() -> void:
	back_button.size.x = 128.0
	summary_panel.position.x = 268.0
	summary_panel.size.x = 718.0
	var btn := Button.new()
	btn.position = Vector2(164.0, 620.0); btn.size = Vector2(94.0, 64.0)
	btn.text = "📖 图鉴"; btn.add_theme_font_size_override("font_size", 17)
	VisualAssets.apply_stone_button_style(btn); VisualAssets.add_hover_pop(btn, 1.05)
	btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); add_child(PlantAlmanacOverlay.new()))
	add_child(btn)


func _build_difficulty_buttons() -> void:
	for c in diff_buttons_box.get_children():
		c.queue_free()
	diff_buttons.clear()
	for tier in DifficultyConfig.get_all_tiers():
		var did := str(tier["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(98, 34); btn.flat = false
		btn.text = str(tier["name"]); btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(func() -> void:
			selected_difficulty_id = did
			Sfx.play("ui_click", 0.04)
			_sanitize_selected_plants()
			_refresh_selection()
		)
		diff_buttons_box.add_child(btn)
		diff_buttons[did] = btn


func _build_brain_cards() -> void:
	for child in heroes_container.get_children():
		child.queue_free()
	brain_cards.clear()
	for trait_d in BrainTraitCatalog.get_all_traits():
		var bid := str(trait_d["id"])
		var entry := BrainDraftRenderer.build_brain_card(trait_d, _on_pick_brain)
		heroes_container.add_child(entry["btn"] as Control)
		brain_cards[bid] = entry


func _on_pick_brain(bid: String) -> void:
	selected_brain_id = bid
	Sfx.play("ui_click", 0.04)
	_sanitize_selected_plants()
	_refresh_selection()


func _on_pick_rarity_filter(fid: String) -> void:
	selected_rarity_filter = fid
	Sfx.play("ui_click", 0.04)
	_refresh_selection()


func _sanitize_selected_plants() -> void:
	selected_plants = StarterShopService.sanitize_picks(selected_brain_id, selected_difficulty_id, selected_plants, DataRegistry)


func _apply_recommended_for_brain(bid: String) -> void:
	var t := BrainTraitCatalog.get_trait(bid)
	var rec: Array = t.get("recommended", ["sunflower", "peashooter", "wallnut"]) as Array
	selected_plants = StarterShopService.sanitize_picks(bid, selected_difficulty_id, rec, DataRegistry)


func _on_use_recommended() -> void:
	Sfx.play("ui_click", 0.04)
	_apply_recommended_for_brain(selected_brain_id)
	_refresh_selection()


func _on_randomize_all() -> void:
	Sfx.play("ui_click", 0.04)
	var traits := BrainTraitCatalog.get_all_traits()
	selected_brain_id = str(traits[randi() % traits.size()]["id"])
	selected_plants = StarterShopService.pick_random_starter(selected_brain_id, selected_difficulty_id, DataRegistry)
	if not bool(StarterShopService.evaluate_starter_readiness(selected_brain_id, selected_plants, selected_difficulty_id, DataRegistry)["can_start"]):
		_apply_recommended_for_brain(selected_brain_id)
	_refresh_selection()


func _on_add_plant(pid: String) -> void:
	var pd := DataRegistry.get_plant(pid)
	var res := StarterShopService.can_buy_starter_plant(selected_brain_id, selected_difficulty_id, selected_plants, pid, pd, DataRegistry)
	if not bool(res["ok"]):
		Sfx.play("ui_error", 0.04)
		return
	Sfx.play("shop_buy", 0.04)
	selected_plants.append(pid)
	_refresh_selection()


func _on_remove_plant(idx: int) -> void:
	if idx >= 0 and idx < selected_plants.size():
		Sfx.play("ui_click", 0.04)
		var res := StarterShopService.remove_starter_plant(selected_plants, idx, DataRegistry)
		var new_picks: Array[String] = []
		for pv in (res["picks"] as Array):
			new_picks.append(str(pv))
		selected_plants = new_picks
		_refresh_selection()


func _refresh_selection() -> void:
	for bid in brain_cards:
		var is_sel: bool = (bid == selected_brain_id)
		var entry: Dictionary = brain_cards[bid]
		var b: Button = entry["btn"]
		var badge: Panel = entry["badge"]
		var acc: Color = entry["accent"] as Color
		badge.visible = is_sel
		var n_sb := VisualAssets.make_wood_panel_style(
			Color(0.28, 0.21, 0.10, 0.98) if is_sel else Color(0.15, 0.10, 0.06, 0.94),
			acc if is_sel else Color(0.50, 0.36, 0.16, 0.88)
		)
		var h_sb := VisualAssets.make_wood_panel_style(Color(0.24, 0.17, 0.09, 0.98), Color(0.98, 0.84, 0.30, 1.0))
		if is_sel:
			n_sb.set_border_width_all(3)
		b.add_theme_stylebox_override("normal", n_sb)
		b.add_theme_stylebox_override("hover", h_sb)
		b.add_theme_stylebox_override("pressed", h_sb)
		b.add_theme_stylebox_override("focus", h_sb)

	for tier in DifficultyConfig.get_all_tiers():
		var did := str(tier["id"])
		var b: Button = diff_buttons.get(did, null)
		if b != null:
			var sel := (did == selected_difficulty_id)
			var col: Color = tier["color"]
			var d_sb := VisualAssets.make_wood_panel_style(col.darkened(0.45) if sel else Color(0.15, 0.12, 0.08, 0.92), Color(1.0, 0.90, 0.25) if sel else col)
			d_sb.set_border_width_all(3 if sel else 1)
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, d_sb)
	var cur_t := DifficultyConfig.get_tier(selected_difficulty_id)
	diff_desc_label.text = str(cur_t["desc"])
	diff_desc_label.add_theme_color_override("font_color", cur_t["color"])

	BrainDraftRenderer.render_right_detail(_detail_panel, selected_brain_id, _on_use_recommended, _on_randomize_all)
	BrainDraftRenderer.render_selected_slots(_slots_panel, selected_brain_id, selected_plants, selected_difficulty_id, _on_remove_plant)
	BrainDraftRenderer.render_rarity_filter(_rarity_bar, selected_rarity_filter, _on_pick_rarity_filter)
	BrainDraftRenderer.render_plant_pool(_pool_grid, selected_brain_id, selected_difficulty_id, selected_plants, selected_rarity_filter, _on_add_plant)

	var t := BrainTraitCatalog.get_trait(selected_brain_id)
	var p_names: Array[String] = []
	for pid in selected_plants:
		var pd := DataRegistry.get_plant(pid)
		p_names.append(pd.plant_name if pd else pid)
	var readiness := StarterShopService.evaluate_starter_readiness(selected_brain_id, selected_plants, selected_difficulty_id, DataRegistry)
	var rem_g := int(readiness["remaining_gold"])
	summary_label.text = "%s · %s | %s | 结转 💰%dG" % [str(t.get("name", "")), str(cur_t["name"]), " + ".join(p_names) if not p_names.is_empty() else "未选", rem_g]

	var ready_go := bool(readiness["can_start"])
	start_run_button.disabled = not ready_go
	start_run_button.text = "开始出战" if ready_go else "待补齐防线"


func _on_back_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_start_pressed() -> void:
	var readiness := StarterShopService.evaluate_starter_readiness(selected_brain_id, selected_plants, selected_difficulty_id, DataRegistry)
	if not bool(readiness["can_start"]):
		Sfx.play("ui_error", 0.04)
		return
	Sfx.play("ui_click", 0.04)
	RunData.start_brain_run(selected_brain_id, selected_plants, selected_theme_id, selected_difficulty_id)
	RunData.ensure_map_initialized()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")
