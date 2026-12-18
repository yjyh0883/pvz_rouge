extends Control
class_name MainMenu

## 主菜单（支持无痛恢复上次在路线图/整备站保存的远征进度）

@onready var logo_rect: TextureRect = $LogoRect
@onready var title_label: Label = $TitleLabel
@onready var menu_panel: TextureRect = $MenuPanel
@onready var continue_button: Button = $MenuPanel/ContinueButton
@onready var start_button: Button = $MenuPanel/StartButton
@onready var almanac_button: Button = $MenuPanel/AlmanacButton
@onready var keybind_button: Button = $MenuPanel/KeybindButton
@onready var quit_button: Button = $MenuPanel/QuitButton
@onready var sun_decor: AnimatedSprite2D = $DecorLayer/SunDecor


func _ready() -> void:
	continue_button.pressed.connect(_on_continue_pressed)
	start_button.pressed.connect(_on_start_pressed)
	almanac_button.pressed.connect(_on_almanac_pressed)
	keybind_button.pressed.connect(_on_keybind_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	title_label.text = "植物大战僵尸 · 肉鸽模式"

	_setup_styles()
	_refresh_save_state()
	_setup_meta_buttons()
	RunTelemetryMenuHelper.add_log_button(self)
	_setup_decor_animations()
	_play_intro_animation()
	Sfx.bgm("menu")


func _setup_styles() -> void:
	FontStyles.apply_title(title_label)
	VisualAssets.apply_stone_button_style(almanac_button)
	VisualAssets.apply_stone_button_style(keybind_button)
	VisualAssets.apply_stone_button_style(quit_button)
	VisualAssets.add_hover_pop(almanac_button, 1.05)
	VisualAssets.add_hover_pop(keybind_button, 1.05)
	VisualAssets.add_hover_pop(quit_button, 1.05)


func _apply_button_rect(btn: Button, top: float, bottom: float, font_size: int, ct: float, cb: float) -> void:
	btn.offset_left = 108.0
	btn.offset_right = 296.0
	btn.offset_top = top
	btn.offset_bottom = bottom
	btn.add_theme_font_size_override("font_size", font_size)
	for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		if btn.has_theme_stylebox_override(st_name):
			var sb := btn.get_theme_stylebox(st_name)
			if sb != null:
				sb.content_margin_top = ct
				sb.content_margin_bottom = cb


func _refresh_save_state() -> void:
	var has_save := RunSaveService.has_saved_run()
	continue_button.visible = has_save
	if has_save:
		VisualAssets.apply_cta_button_style(continue_button)
		VisualAssets.apply_stone_button_style(start_button)
		VisualAssets.add_hover_pop(continue_button, 1.05)
		VisualAssets.add_hover_pop(start_button, 1.05)
		start_button.text = "新的冒险"
		_apply_button_rect(continue_button, 114.0, 150.0, 18, 4.0, 6.0)
		_apply_button_rect(start_button, 156.0, 191.0, 17, 4.0, 6.0)
		_apply_button_rect(almanac_button, 197.0, 232.0, 17, 4.0, 6.0)
		_apply_button_rect(keybind_button, 238.0, 273.0, 17, 4.0, 6.0)
		_apply_button_rect(quit_button, 279.0, 314.0, 17, 4.0, 6.0)
		var sm := RunSaveService.get_saved_summary()
		var h_name := BrainTraitCatalog.resolve_display_name(str(sm.get("brain_id", "")), str(sm.get("hero_id", "gardener")), DataRegistry)
		var d_name := DifficultyConfig.get_tier_name(str(sm.get("difficulty_id", "normal")))
		var place := "整备站" if "shop_ui" in str(sm.get("resume_scene", "")) else "路线图"
		continue_button.tooltip_text = "存档可恢复：【%s · %s】第%d幕 · %d/%d层 · ♥%d/5（%s）" % [
			h_name, d_name, int(sm.get("current_act", 1)), int(sm.get("global_floor", 0)), int(sm.get("total_floors", 21)), int(sm.get("run_lives", 5)), place
		]
	else:
		VisualAssets.apply_cta_button_style(start_button)
		VisualAssets.add_hover_pop(start_button, 1.05)
		start_button.text = "开始冒险"
		_apply_button_rect(start_button, 122.0, 166.0, 21, 6.0, 8.0)
		_apply_button_rect(almanac_button, 176.0, 216.0, 18, 6.0, 8.0)
		_apply_button_rect(keybind_button, 226.0, 266.0, 18, 6.0, 8.0)
		_apply_button_rect(quit_button, 276.0, 316.0, 18, 6.0, 8.0)
		continue_button.tooltip_text = ""


func _setup_decor_animations() -> void:
	sun_decor.sprite_frames = VisualAssets.get_sun_frames(); sun_decor.play("idle")
	var sun_tw := create_tween().set_loops()
	sun_tw.tween_property(sun_decor, "position:y", 158.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sun_tw.tween_property(sun_decor, "position:y", 136.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _play_intro_animation() -> void:
	logo_rect.modulate.a = 0.0; title_label.modulate.a = 0.0; menu_panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(logo_rect, "modulate:a", 1.0, 0.35)
	tw.tween_property(title_label, "modulate:a", 1.0, 0.45)
	tw.tween_property(menu_panel, "modulate:a", 1.0, 0.45)
	var float_tw := create_tween().set_loops()
	float_tw.tween_property(title_label, "position:y", 123.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tw.tween_property(title_label, "position:y", 116.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _setup_meta_buttons() -> void:
	if TravelSaveService.has_saved_travel():
		var sm_t := TravelSaveService.get_saved_summary()
		var tr_btn := Button.new(); tr_btn.name = "ContinueTravelButton"
		tr_btn.position = Vector2(880.0, 316.0); tr_btn.size = Vector2(204.0, 56.0)
		tr_btn.text = "🧭 继续旅行 R%d" % int(sm_t.get("round", 1))
		tr_btn.add_theme_font_size_override("font_size", 17)
		VisualAssets.apply_cta_button_style(tr_btn); VisualAssets.add_hover_pop(tr_btn, 1.05)
		tr_btn.pressed.connect(func() -> void:
			Sfx.play("ui_click", 0.04)
			if TravelSaveService.load_into_run_data(RunData): get_tree().change_scene_to_file("res://scenes/ui/travel_hub.tscn")
		)
		add_child(tr_btn)
	var ch_btn := Button.new()
	ch_btn.name = "ChallengeButton"
	ch_btn.position = Vector2(880.0, 386.0); ch_btn.size = Vector2(204.0, 56.0)
	ch_btn.text = "🏆 每日 / 挑战"; ch_btn.add_theme_font_size_override("font_size", 18)
	VisualAssets.apply_cta_button_style(ch_btn); VisualAssets.add_hover_pop(ch_btn, 1.05)
	ch_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ChallengeHubOverlay.open(self))
	add_child(ch_btn)

	var ach_btn := Button.new()
	ach_btn.name = "AchievementsButton"
	ach_btn.position = Vector2(880.0, 456.0); ach_btn.size = Vector2(204.0, 56.0)
	ach_btn.text = "📋 成就 / 印章"; ach_btn.add_theme_font_size_override("font_size", 18)
	VisualAssets.apply_stone_button_style(ach_btn); VisualAssets.add_hover_pop(ach_btn, 1.05)
	ach_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); AchievementsOverlay.open(self))
	add_child(ach_btn)


func _on_continue_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	var target := RunSaveService.load_into_run_data(RunData)
	get_tree().change_scene_to_file(target if target != "" else "res://scenes/level_select.tscn")


func _on_start_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/hero_select.tscn")


func _on_almanac_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	add_child(PlantAlmanacOverlay.new())


func _on_keybind_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	add_child(KeybindSettingsOverlay.new())


func _on_quit_pressed() -> void:
	get_tree().quit()
