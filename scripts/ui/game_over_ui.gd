extends Control
class_name GameOverUI

## 游戏终局总结界面（调用 GameOverRenderer 展示分层胜利凯旋/战败复盘面板，完全兼容暂停状态）

var victory: bool = false

@onready var background: TextureRect = $Background
@onready var dim_overlay: ColorRect = $DimOverlay
@onready var banner_icon: TextureRect = $BannerIcon
@onready var title_label: Label = $TitleLabel
@onready var stats_panel: Panel = $StatsPanel
@onready var stats_label: Label = $StatsPanel/StatsLabel
@onready var restart_button: Button = $RestartButton
@onready var main_menu_button: Button = $MainMenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	dim_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	if RunData.last_run_victory:
		victory = true
		RunData.last_run_victory = false
	stats_panel.visible = false
	stats_label.visible = false
	_layout_header_and_buttons()
	VisualAssets.apply_cta_button_style(restart_button)
	VisualAssets.apply_stone_button_style(main_menu_button)
	VisualAssets.add_hover_pop(restart_button, 1.05)
	VisualAssets.add_hover_pop(main_menu_button, 1.05)

	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	_display_results()


func _layout_header_and_buttons() -> void:
	banner_icon.position = Vector2(236, 16); banner_icon.size = Vector2(88, 88)
	title_label.position = Vector2(336, 22); title_label.size = Vector2(720, 76)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_label.add_theme_font_size_override("font_size", 42)
	restart_button.position = Vector2(390, 640); restart_button.size = Vector2(230, 58)
	main_menu_button.position = Vector2(660, 640); main_menu_button.size = Vector2(230, 58)


func _display_results() -> void:
	if victory:
		background.texture = VisualAssets.get_texture("res://assets/backgrounds/lawn_day.jpg")
		dim_overlay.color = Color(0.05, 0.04, 0.01, 0.56)
		banner_icon.texture = VisualAssets.get_texture("res://assets/ui/icon_trophy.png")
		title_label.text = "★ 胜利！三幕家园远征凯旋！★"
		title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.30))
	else:
		background.texture = VisualAssets.get_texture("res://assets/backgrounds/lawn_night.jpg")
		dim_overlay.color = Color(0.06, 0.02, 0.02, 0.72)
		banner_icon.texture = VisualAssets.get_texture("res://assets/ui/grave.png")
		title_label.text = "防线失守 · 僵尸吃掉了你的脑子！"
		title_label.add_theme_color_override("font_color", Color(0.62, 0.98, 0.36))

	var float_tw := create_tween().set_loops()
	float_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS); float_tw.set_ignore_time_scale(true)
	float_tw.tween_property(banner_icon, "position:y", 22.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tw.tween_property(banner_icon, "position:y", 14.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	GameOverRenderer.build_summary(self, victory, RunData)
	Sfx.jingle("final_victory" if victory else "defeat")


func _dismiss_overlay() -> void:
	var p := get_parent()
	if p is CanvasLayer and p.name == "GameOverLayer":
		p.queue_free()
	else:
		queue_free()


func _on_restart_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/hero_select.tscn")
	_dismiss_overlay()


func _on_main_menu_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	_dismiss_overlay()
