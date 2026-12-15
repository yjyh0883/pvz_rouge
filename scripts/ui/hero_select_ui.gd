extends Control
class_name HeroSelectUI

## 初始流派选择界面（3×2 高对比度大卡片展示；世界主题已预留 DLC 扩展接口）

var selected_theme_id: String = "day_frontyard"
var selected_hero_id: String = "gardener"
var selected_difficulty_id: String = "normal"
var hero_cards: Dictionary = {}
var diff_buttons: Dictionary = {}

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

	_build_difficulty_buttons()
	_build_hero_cards()
	_refresh_selection()
	Sfx.bgm("menu")


func _build_difficulty_buttons() -> void:
	for c in diff_buttons_box.get_children():
		c.queue_free()
	diff_buttons.clear()
	for tier in DifficultyConfig.get_all_tiers():
		var did := str(tier["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(98, 36); btn.flat = false
		btn.text = str(tier["name"]); btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(func() -> void:
			selected_difficulty_id = did
			Sfx.play("ui_click", 0.04)
			_refresh_selection()
		)
		diff_buttons_box.add_child(btn)
		diff_buttons[did] = btn


func _build_hero_cards() -> void:
	for child in heroes_container.get_children():
		child.queue_free()
	hero_cards.clear()

	for hero in DataRegistry.get_all_heroes():
		var card_size := Vector2(374, 218)
		var btn := _make_selectable_card(card_size)

		var win_bg := Panel.new()
		win_bg.position = Vector2(18, 22)
		win_bg.size = Vector2(106, 106)
		win_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.22, 0.46, 0.18, 0.98), Color(0.56, 0.85, 0.38, 0.95)))
		btn.add_child(win_bg)

		var icon := TextureRect.new()
		icon.position = Vector2(24, 28)
		icon.size = Vector2(94, 94)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = VisualAssets.get_plant_portrait(hero.icon_plant_id)
		btn.add_child(icon)

		var badge := Panel.new()
		badge.position = Vector2(18, 142)
		badge.size = Vector2(106, 28)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.visible = false
		badge.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.56, 0.14, 0.98), Color(0.98, 0.88, 0.24, 1.0)))
		var badge_lbl := Label.new()
		badge_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.text = "✓ 已选中"
		badge_lbl.add_theme_font_size_override("font_size", 14)
		badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
		badge_lbl.add_theme_constant_override("outline_size", 2)
		badge.add_child(badge_lbl)
		btn.add_child(badge)

		var title := Label.new()
		title.position = Vector2(138, 16)
		title.size = Vector2(220, 32)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.text = hero.hero_name + (" ★" if SaveService.is_hero_cleared(hero.hero_id) else "")
		title.add_theme_font_size_override("font_size", 22)
		title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
		btn.add_child(title)

		var cards_txt := ""
		for i in range(hero.initial_cards.size()):
			var c_info: Dictionary = hero.initial_cards[i]
			var pd := DataRegistry.get_plant(str(c_info.get("plant_id", "")))
			var t_lv := int(c_info.get("star", 1))
			if pd:
				var p_lbl := ("%d阶%s" % [t_lv, pd.plant_name]) if t_lv >= 2 else pd.plant_name
				cards_txt += ("%s%s" % [" / " if cards_txt != "" else "初始: ", p_lbl])
		var cards_pill := Panel.new()
		cards_pill.position = Vector2(138, 54)
		cards_pill.size = Vector2(220, 36)
		cards_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cards_pill.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.10, 0.22, 0.12, 0.92), Color(0.42, 0.78, 0.42, 0.85)))
		var cards_lbl := Label.new()
		cards_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cards_lbl.offset_left = 6; cards_lbl.offset_right = -6
		cards_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cards_lbl.text = cards_txt
		cards_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cards_lbl.add_theme_font_size_override("font_size", 12)
		cards_lbl.add_theme_color_override("font_color", Color(0.72, 1.0, 0.68))
		cards_pill.add_child(cards_lbl)
		btn.add_child(cards_pill)

		var desc := Label.new()
		desc.position = Vector2(138, 98)
		desc.size = Vector2(220, 108)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc.text = hero.description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 14)
		desc.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
		btn.add_child(desc)

		btn.pressed.connect(func() -> void:
			selected_hero_id = hero.hero_id
			Sfx.play("ui_click", 0.04)
			_refresh_selection()
		)
		heroes_container.add_child(btn)
		hero_cards[hero.hero_id] = {"btn": btn, "badge": badge}


func _make_selectable_card(card_size: Vector2) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = card_size
	btn.size = card_size
	btn.flat = false
	var normal_sb := VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.94), Color(0.54, 0.38, 0.18, 0.92))
	var hover_sb := VisualAssets.make_wood_panel_style(Color(0.24, 0.17, 0.09, 0.98), Color(0.98, 0.84, 0.30, 1.0))
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	VisualAssets.add_hover_pop(btn, 1.03)
	return btn


func _refresh_selection() -> void:
	for hid in hero_cards:
		var is_sel: bool = (hid == selected_hero_id)
		var entry: Dictionary = hero_cards[hid]
		var b: Button = entry["btn"]
		var badge: Panel = entry["badge"]
		badge.visible = is_sel
		var sb := VisualAssets.make_wood_panel_style(
			Color(0.30, 0.22, 0.10, 0.98) if is_sel else Color(0.16, 0.11, 0.06, 0.94),
			Color(1.0, 0.88, 0.22, 1.0) if is_sel else Color(0.54, 0.38, 0.18, 0.92)
		)
		if is_sel:
			sb.set_border_width_all(4)
		b.add_theme_stylebox_override("normal", sb)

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

	var hr := DataRegistry.get_hero(selected_hero_id)
	var h_name := hr.hero_name if hr else selected_hero_id
	summary_label.text = "【%s · %s】 | %s" % [h_name, str(cur_t["name"]), BuildArchetypeService.get_hero_archetype_summary(selected_hero_id)]


func _on_back_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_start_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	RunData.start_brotato_run(selected_hero_id, selected_theme_id, selected_difficulty_id)
	RunData.ensure_map_initialized()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")
