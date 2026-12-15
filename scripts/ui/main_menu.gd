extends Control
class_name MainMenu

## 主菜单（支持无痛恢复上次在路线图/整备站保存的远征进度）

@onready var logo_rect: TextureRect = $LogoRect
@onready var title_label: Label = $TitleLabel
@onready var subtitle_badge: Panel = $SubtitleBadge
@onready var subtitle_label: Label = $SubtitleBadge/SubtitleLabel
@onready var menu_panel: TextureRect = $MenuPanel
@onready var continue_button: Button = $MenuPanel/ContinueButton
@onready var start_button: Button = $MenuPanel/StartButton
@onready var almanac_button: Button = $MenuPanel/AlmanacButton
@onready var keybind_button: Button = $MenuPanel/KeybindButton
@onready var quit_button: Button = $MenuPanel/QuitButton
@onready var peashooter_decor: AnimatedSprite2D = $DecorLayer/PeashooterDecor
@onready var sunflower_decor: AnimatedSprite2D = $DecorLayer/SunflowerDecor
@onready var basic_zombie_decor: AnimatedSprite2D = $DecorLayer/BasicZombieDecor
@onready var cone_zombie_decor: AnimatedSprite2D = $DecorLayer/ConeZombieDecor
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
	_setup_decor_animations()
	_play_intro_animation()
	Sfx.bgm("menu")


func _setup_styles() -> void:
	subtitle_badge.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style())
	VisualAssets.apply_stone_button_style(almanac_button)
	VisualAssets.apply_stone_button_style(keybind_button)
	VisualAssets.apply_stone_button_style(quit_button)
	VisualAssets.add_hover_pop(almanac_button, 1.05)
	VisualAssets.add_hover_pop(keybind_button, 1.05)
	VisualAssets.add_hover_pop(quit_button, 1.05)


func _refresh_save_state() -> void:
	var has_save := RunSaveService.has_saved_run()
	continue_button.visible = has_save
	if has_save:
		VisualAssets.apply_cta_button_style(continue_button)
		VisualAssets.apply_stone_button_style(start_button)
		VisualAssets.add_hover_pop(continue_button, 1.06)
		VisualAssets.add_hover_pop(start_button, 1.05)
		start_button.text = "新的冒险"
		continue_button.offset_top = 104.0; continue_button.offset_bottom = 148.0
		start_button.offset_top = 154.0; start_button.offset_bottom = 196.0
		almanac_button.offset_top = 202.0; almanac_button.offset_bottom = 244.0
		keybind_button.offset_top = 250.0; keybind_button.offset_bottom = 292.0
		quit_button.offset_top = 298.0; quit_button.offset_bottom = 340.0
		var sm := RunSaveService.get_saved_summary()
		var h_name := BrainTraitCatalog.resolve_display_name(str(sm.get("brain_id", "")), str(sm.get("hero_id", "gardener")), DataRegistry)
		var d_name := DifficultyConfig.get_tier_name(str(sm.get("difficulty_id", "normal")))
		var place := "整备站" if "shop_ui" in str(sm.get("resume_scene", "")) else "路线图"
		subtitle_label.text = "存档可恢复：【%s · %s】第%d幕 · %d/%d层 · ♥%d/5（%s）" % [
			h_name, d_name, int(sm.get("current_act", 1)), int(sm.get("global_floor", 0)), int(sm.get("total_floors", 21)), int(sm.get("run_lives", 5)), place
		]
		subtitle_label.add_theme_font_size_override("font_size", 16)
	else:
		VisualAssets.apply_cta_button_style(start_button)
		VisualAssets.add_hover_pop(start_button, 1.06)
		start_button.text = "开始冒险"
		start_button.offset_top = 116.0; start_button.offset_bottom = 168.0
		almanac_button.offset_top = 178.0; almanac_button.offset_bottom = 224.0
		keybind_button.offset_top = 234.0; keybind_button.offset_bottom = 280.0
		quit_button.offset_top = 290.0; quit_button.offset_bottom = 336.0
		subtitle_label.text = "选择路线 · 强化植物 · 对抗僵尸狂潮！"
		subtitle_label.add_theme_font_size_override("font_size", 20)


func _setup_decor_animations() -> void:
	peashooter_decor.sprite_frames = VisualAssets.get_plant_frames("peashooter"); peashooter_decor.play("idle")
	sunflower_decor.sprite_frames = VisualAssets.get_plant_frames("sunflower"); sunflower_decor.play("idle")
	basic_zombie_decor.sprite_frames = VisualAssets.get_zombie_frames("basic"); basic_zombie_decor.speed_scale = 0.65; basic_zombie_decor.play("walk")
	cone_zombie_decor.sprite_frames = VisualAssets.get_zombie_frames("cone"); cone_zombie_decor.speed_scale = 0.55; cone_zombie_decor.play("walk")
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
