extends Control
class_name HeroSelectUI

## 开局主题与流派选择界面

var selected_theme_id: String = "day_frontyard"
var selected_hero_id: String = "gardener"
var theme_buttons: Dictionary = {}
var hero_buttons: Dictionary = {}

@onready var header_panel: Panel = $HeaderPanel
@onready var themes_container: HBoxContainer = $ThemesContainer
@onready var heroes_container: HBoxContainer = $HeroesContainer
@onready var back_button: Button = $BackButton
@onready var summary_panel: Panel = $SummaryPanel
@onready var summary_label: Label = $SummaryPanel/SummaryLabel
@onready var start_run_button: Button = $StartRunButton


func _ready() -> void:
	header_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.20, 0.13, 0.06, 0.92), Color(0.72, 0.52, 0.20, 1.0)))
	summary_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.90), Color(0.54, 0.38, 0.16, 1.0)))
	VisualAssets.apply_stone_button_style(back_button)
	VisualAssets.apply_cta_button_style(start_run_button)
	VisualAssets.add_hover_pop(back_button, 1.05)
	VisualAssets.add_hover_pop(start_run_button, 1.05)

	back_button.pressed.connect(_on_back_pressed)
	start_run_button.pressed.connect(_on_start_pressed)

	_build_theme_cards()
	_build_hero_cards()
	_refresh_selection()


func _build_theme_cards() -> void:
	for child in themes_container.get_children():
		child.queue_free()
	theme_buttons.clear()

	for th in DataRegistry.get_all_themes():
		var btn := _make_selectable_card(Vector2(356, 132))
		var bg := TextureRect.new()
		bg.position = Vector2(10, 10)
		bg.size = Vector2(124, 112)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.texture = VisualAssets.get_texture(th.background_path)
		bg.modulate = th.ambient_tint
		btn.add_child(bg)

		var title := Label.new()
		title.position = Vector2(146, 10)
		title.size = Vector2(198, 30)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.text = th.display_name
		title.add_theme_font_size_override("font_size", 21)
		title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.38))
		btn.add_child(title)

		var rule := Label.new()
		rule.position = Vector2(146, 40)
		rule.size = Vector2(198, 56)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rule.text = th.rule_summary
		rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rule.add_theme_font_size_override("font_size", 14)
		btn.add_child(rule)

		var best := SaveService.get_theme_best_wave(th.theme_id)
		var rec := Label.new()
		rec.position = Vector2(146, 98)
		rec.size = Vector2(198, 24)
		rec.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rec.text = "最佳记录: 第 %d / %d 波" % [best, RunData.max_waves] if best > 0 else "首次挑战"
		rec.add_theme_font_size_override("font_size", 13)
		rec.add_theme_color_override("font_color", Color(0.65, 0.96, 0.65))
		btn.add_child(rec)

		btn.pressed.connect(func() -> void:
			selected_theme_id = th.theme_id
			_refresh_selection()
		)
		themes_container.add_child(btn)
		theme_buttons[th.theme_id] = btn


func _build_hero_cards() -> void:
	for child in heroes_container.get_children():
		child.queue_free()
	hero_buttons.clear()

	var heroes := DataRegistry.get_all_heroes()
	var count := maxi(1, heroes.size())
	var sep := 10 if count >= 5 else 18
	heroes_container.add_theme_constant_override("separation", sep)
	var card_w := clampi(int((1184 - (count - 1) * sep) / count), 172, 276)
	var compact := count >= 5
	var icon_box := 74 if compact else 100
	var icon_x := int((card_w - icon_box) / 2)

	for hero in heroes:
		var btn := _make_selectable_card(Vector2(card_w, 280))
		var win_bg := ColorRect.new()
		win_bg.position = Vector2(icon_x, 12)
		win_bg.size = Vector2(icon_box, icon_box - 6)
		win_bg.color = Color(0.28, 0.52, 0.22, 0.95)
		win_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(win_bg)

		var icon := TextureRect.new()
		icon.position = Vector2(icon_x + 6, 16)
		icon.size = Vector2(icon_box - 12, icon_box - 14)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = VisualAssets.get_plant_portrait(hero.icon_plant_id)
		btn.add_child(icon)

		var title := Label.new()
		title.position = Vector2(8, 88 if compact else 110)
		title.size = Vector2(card_w - 16, 30)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.text = hero.hero_name + (" ★" if SaveService.is_hero_cleared(hero.hero_id) else "")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 18 if compact else 22)
		title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.40))
		btn.add_child(title)

		var cards_txt := ""
		for i in range(hero.initial_cards.size()):
			var pd := DataRegistry.get_plant(str(hero.initial_cards[i].get("plant_id", "")))
			if pd:
				cards_txt += ("%s%s" % ["/" if cards_txt != "" else "初始: ", pd.plant_name])
		var cards_lbl := Label.new()
		cards_lbl.position = Vector2(8, 120 if compact else 144)
		cards_lbl.size = Vector2(card_w - 16, 38 if compact else 28)
		cards_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cards_lbl.text = cards_txt
		cards_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cards_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cards_lbl.add_theme_font_size_override("font_size", 12 if compact else 14)
		cards_lbl.add_theme_color_override("font_color", Color(0.68, 0.98, 0.65))
		btn.add_child(cards_lbl)

		var desc := Label.new()
		desc.position = Vector2(10, 162 if compact else 178)
		desc.size = Vector2(card_w - 20, 108 if compact else 90)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc.text = hero.description
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 13 if compact else 15)
		btn.add_child(desc)

		btn.pressed.connect(func() -> void:
			selected_hero_id = hero.hero_id
			_refresh_selection()
		)
		heroes_container.add_child(btn)
		hero_buttons[hero.hero_id] = btn


func _make_selectable_card(card_size: Vector2) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = card_size
	btn.size = card_size
	btn.flat = true
	var normal_sb := VisualAssets.make_wood_panel_style(Color(0.20, 0.13, 0.07, 0.92), Color(0.52, 0.36, 0.16, 1.0))
	var hover_sb := VisualAssets.make_wood_panel_style(Color(0.26, 0.17, 0.09, 0.96), Color(0.95, 0.82, 0.30, 1.0))
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	VisualAssets.add_hover_pop(btn, 1.03)
	return btn


func _refresh_selection() -> void:
	for tid in theme_buttons:
		var is_sel: bool = (tid == selected_theme_id)
		var b: Button = theme_buttons[tid]
		b.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(
			Color(0.26, 0.22, 0.10, 0.98) if is_sel else Color(0.18, 0.12, 0.07, 0.90),
			Color(1.0, 0.88, 0.20, 1.0) if is_sel else Color(0.48, 0.34, 0.15, 0.85)
		))
	for hid in hero_buttons:
		var is_sel: bool = (hid == selected_hero_id)
		var b: Button = hero_buttons[hid]
		b.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(
			Color(0.26, 0.22, 0.10, 0.98) if is_sel else Color(0.18, 0.12, 0.07, 0.90),
			Color(1.0, 0.88, 0.20, 1.0) if is_sel else Color(0.48, 0.34, 0.15, 0.85)
		))

	var th := DataRegistry.get_theme(selected_theme_id)
	var hr := DataRegistry.get_hero(selected_hero_id)
	var t_name := th.display_name if th else selected_theme_id
	var h_name := hr.hero_name if hr else selected_hero_id
	summary_label.text = "出战配置: 【%s】 × 【%s】   (共 %d 波挑战)" % [t_name, h_name, RunData.max_waves]


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_start_pressed() -> void:
	RunData.start_brotato_run(selected_hero_id, selected_theme_id)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
